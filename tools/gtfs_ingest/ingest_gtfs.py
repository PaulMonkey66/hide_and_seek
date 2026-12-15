"""TransLink GTFS Static ingestion and directional hub clustering pipeline.

Downloads (or reads a local) GTFS Static ZIP bundle, classifies routes into
gameplay tiers (rail_ferry, rapidbus, wce, ftn_bus), attaches bus bays to
parent stations, clusters opposite-direction bus stops within 60m into single
logical station hubs, simplifies core route polylines, and optionally uploads
regions/<regionId>/gtfs_normalized.json to Firebase Cloud Storage.
"""

from __future__ import annotations

import argparse
import csv
import datetime as dt
import io
import json
import math
import re
import zipfile
from collections import defaultdict
from pathlib import Path
from typing import Any

import requests

TIER_PRIORITY = ("rail_ferry", "rapidbus", "wce", "ftn_bus")

DEFAULT_ROUTE_COLORS = {
    "EXPO LINE": "#0033A0",
    "MILLENNIUM LINE": "#FFCD00",
    "CANADA LINE": "#007C9F",
    "SEABUS": "#746661",
    "WCE": "#87189D",
    "WEST COAST EXPRESS": "#87189D",
}

_DIRECTION_PREFIX_RE = re.compile(
    r"^(?:eastbound|westbound|northbound|southbound|eb|wb|nb|sb)\s+",
    re.IGNORECASE,
)
_BAY_PLATFORM_SUFFIX_RE = re.compile(
    r"\s*(?:@\s*(?:bay|platform)\s*[^@]*|@\s*unloading\s+only.*|-\s*unloading\s+only.*|\bunloading\s+only\b.*)$",
    re.IGNORECASE,
)
_STATION_SUFFIX_RE = re.compile(r"\s+station$", re.IGNORECASE)
_NON_ALNUM_RE = re.compile(r"[^a-z0-9\s]+")
_MULTI_SPACE_RE = re.compile(r"\s+")


def haversine_meters(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    """Compute great-circle distance in meters between two WGS84 coordinates."""
    r_earth = 6371000.0
    phi1 = math.radians(lat1)
    phi2 = math.radians(lat2)
    d_phi = math.radians(lat2 - lat1)
    d_lambda = math.radians(lon2 - lon1)
    a = (
        math.sin(d_phi / 2.0) ** 2
        + math.cos(phi1) * math.cos(phi2) * math.sin(d_lambda / 2.0) ** 2
    )
    c = 2.0 * math.atan2(math.sqrt(a), math.sqrt(1.0 - a))
    return r_earth * c


def _perpendicular_distance_deg(
    pt: tuple[float, float],
    start: tuple[float, float],
    end: tuple[float, float],
) -> float:
    dx = end[0] - start[0]
    dy = end[1] - start[1]
    if dx == 0.0 and dy == 0.0:
        return math.hypot(pt[0] - start[0], pt[1] - start[1])
    num = abs(dy * pt[0] - dx * pt[1] + end[0] * start[1] - end[1] * start[0])
    den = math.hypot(dx, dy)
    return num / den


def simplify_polyline(
    points: list[tuple[float, float]],
    tolerance: float,
) -> list[tuple[float, float]]:
    """Iterative Ramer-Douglas-Peucker polyline simplification."""
    n = len(points)
    if n <= 2 or tolerance <= 0:
        return list(points)

    keep = [False] * n
    keep[0] = True
    keep[-1] = True
    stack: list[tuple[int, int]] = [(0, n - 1)]

    while stack:
        start_idx, end_idx = stack.pop()
        if end_idx - start_idx <= 1:
            continue
        start_pt = points[start_idx]
        end_pt = points[end_idx]
        max_dist = -1.0
        split_idx = -1
        for i in range(start_idx + 1, end_idx):
            dist = _perpendicular_distance_deg(points[i], start_pt, end_pt)
            if dist > max_dist:
                max_dist = dist
                split_idx = i
        if max_dist > tolerance and split_idx != -1:
            keep[split_idx] = True
            stack.append((start_idx, split_idx))
            stack.append((split_idx, end_idx))

    return [pt for i, pt in enumerate(points) if keep[i]]


def normalize_route_short_name(route: dict[str, Any]) -> str:
    """Return human-readable short route label (normalizing '099' -> '99')."""
    short = (route.get("route_short_name") or "").strip()
    long_name = (route.get("route_long_name") or "").strip()
    if short:
        if short.isdigit():
            stripped = short.lstrip("0")
            return stripped if stripped else short
        return short
    return long_name or (route.get("route_id") or "").strip()


def classify_route_tier(route: dict[str, Any], config: dict[str, Any]) -> str | None:
    """Classify a GTFS route into a gameplay tier, or None if excluded."""
    route_type = str(route.get("route_type") or "").strip()
    raw_short = str(route.get("route_short_name") or "").strip().upper()
    norm_short = raw_short.lstrip("0") or raw_short

    excluded_types = {str(x).strip() for x in config.get("excludedRouteTypes", [])}
    excluded_shorts = {
        str(x).strip().upper() for x in config.get("excludedRouteShortNames", [])
    }
    if route_type in excluded_types or raw_short in excluded_shorts:
        return None

    rail_types = {str(x).strip() for x in config.get("railFerryRouteTypes", ["0", "1", "4"])}
    if route_type in rail_types:
        return "rail_ferry"

    wce_types = {str(x).strip() for x in config.get("wceRouteTypes", ["2"])}
    wce_shorts = {str(x).strip().upper() for x in config.get("wceShortNames", ["WCE"])}
    if route_type in wce_types or raw_short in wce_shorts:
        return "wce"

    rapid_shorts = {
        str(x).strip().upper().lstrip("0") or str(x).strip().upper()
        for x in config.get("rapidBusShortNames", [])
    }
    if raw_short in rapid_shorts or norm_short in rapid_shorts:
        return "rapidbus"

    return "ftn_bus"


def normalize_stop_base_name(stop_name: str) -> tuple[str, str]:
    """Strip directional prefixes & bay suffixes, returning (display_name, canonical_key)."""
    cleaned = (stop_name or "").strip()
    cleaned = _BAY_PLATFORM_SUFFIX_RE.sub("", cleaned).strip()
    while True:
        updated = _DIRECTION_PREFIX_RE.sub("", cleaned).strip()
        if updated == cleaned:
            break
        cleaned = updated
    cleaned = _MULTI_SPACE_RE.sub(" ", cleaned).strip(" -@")
    if not cleaned:
        cleaned = (stop_name or "").strip()
    lowered = cleaned.lower().replace("&", " and ")
    canonical = _NON_ALNUM_RE.sub(" ", lowered)
    canonical = _MULTI_SPACE_RE.sub(" ", canonical).strip()
    return cleaned, canonical


def station_match_key(name: str) -> str:
    """Canonical station matching key ignoring trailing 'Station'."""
    _, canonical = normalize_stop_base_name(name)
    return _STATION_SUFFIX_RE.sub("", canonical).strip()


def _is_exchange_stop_name(stop_name: str) -> bool:
    lowered = (stop_name or "").lower()
    return "@ bay" in lowered or "exchange" in lowered or "loop" in lowered or "station" in lowered


def _resolve_color_hex(route: dict[str, Any], tier: str) -> str:
    raw = (route.get("route_color") or "").strip().lstrip("#")
    if len(raw) == 6:
        return f"#{raw.upper()}"
    long_upper = (route.get("route_long_name") or "").strip().upper()
    short_upper = (route.get("route_short_name") or "").strip().upper()
    for key, val in DEFAULT_ROUTE_COLORS.items():
        if key in long_upper or key == short_upper:
            return val
    if tier == "rapidbus":
        return "#008522"
    if tier == "wce":
        return "#87189D"
    return "#253447"


def _sorted_tiers(tiers: set[str]) -> list[str]:
    return [t for t in TIER_PRIORITY if t in tiers]


def _make_hub_id(prefix: str, seed_text: str, index: int) -> str:
    slug = re.sub(r"[^a-z0-9]+", "_", seed_text.lower()).strip("_")[:48]
    return f"{prefix}_{slug}_{index}" if slug else f"{prefix}_{index}"


def _open_zip(zip_source: str | Path | bytes | io.BytesIO) -> zipfile.ZipFile:
    if isinstance(zip_source, (bytes, bytearray)):
        return zipfile.ZipFile(io.BytesIO(zip_source))
    if isinstance(zip_source, io.BytesIO):
        return zipfile.ZipFile(zip_source)
    return zipfile.ZipFile(Path(zip_source))


def _csv_rows(zf: zipfile.ZipFile, filename: str) -> csv.DictReader | None:
    if filename not in zf.namelist():
        return None
    raw = zf.open(filename, "r")
    wrapper = io.TextIOWrapper(raw, encoding="utf-8-sig", newline="")
    return csv.DictReader(wrapper)


def parse_gtfs_zip(
    zip_source: str | Path | bytes | io.BytesIO,
    config: dict[str, Any],
) -> dict[str, Any]:
    """Parse GTFS Static ZIP into normalized routes and clustered station hubs."""
    bus_radius = float(config.get("busClusterRadiusMeters", 60.0))
    exchange_radius = float(config.get("exchangeClusterRadiusMeters", 150.0))
    simplify_tol = float(config.get("shapeSimplifyToleranceDeg", 0.00025))
    shape_tiers = set(config.get("shapeTiers", ["rail_ferry", "rapidbus", "wce"]))
    bounds = config.get("bounds") or {}
    min_lat = float(bounds.get("minLat", -90.0))
    max_lat = float(bounds.get("maxLat", 90.0))
    min_lng = float(bounds.get("minLng", -180.0))
    max_lng = float(bounds.get("maxLng", 180.0))

    with _open_zip(zip_source) as zf:
        feed_info: dict[str, str] = {}
        feed_reader = _csv_rows(zf, "feed_info.txt")
        if feed_reader is not None:
            for row in feed_reader:
                feed_info = {
                    k: (v or "").strip()
                    for k, v in row.items()
                    if k and (v or "").strip()
                }
                break

        routes_by_id: dict[str, dict[str, Any]] = {}
        routes_reader = _csv_rows(zf, "routes.txt")
        if routes_reader is None:
            raise ValueError("GTFS archive missing routes.txt")
        for row in routes_reader:
            tier = classify_route_tier(row, config)
            if tier is None:
                continue
            route_id = (row.get("route_id") or "").strip()
            if not route_id:
                continue
            routes_by_id[route_id] = {
                "routeId": route_id,
                "shortName": normalize_route_short_name(row),
                "longName": (row.get("route_long_name") or "").strip(),
                "tier": tier,
                "colorHex": _resolve_color_hex(row, tier),
                "peakOnly": tier == "wce",
            }

        trip_to_route: dict[str, str] = {}
        route_headsign_shapes: dict[str, dict[str, set[str]]] = defaultdict(
            lambda: defaultdict(set)
        )
        trips_reader = _csv_rows(zf, "trips.txt")
        if trips_reader is None:
            raise ValueError("GTFS archive missing trips.txt")
        for row in trips_reader:
            route_id = (row.get("route_id") or "").strip()
            if route_id not in routes_by_id:
                continue
            trip_id = (row.get("trip_id") or "").strip()
            if not trip_id:
                continue
            trip_to_route[trip_id] = route_id
            if routes_by_id[route_id]["tier"] in shape_tiers:
                shape_id = (row.get("shape_id") or "").strip()
                if shape_id:
                    direction_id = (row.get("direction_id") or "0").strip()
                    headsign = (row.get("trip_headsign") or "").strip().lower()
                    branch_key = f"{direction_id}:{headsign}" if headsign else direction_id
                    route_headsign_shapes[route_id][branch_key].add(shape_id)

        stop_routes: dict[str, set[str]] = defaultdict(set)
        stop_times_reader = _csv_rows(zf, "stop_times.txt")
        if stop_times_reader is None:
            raise ValueError("GTFS archive missing stop_times.txt")
        for row in stop_times_reader:
            trip_id = (row.get("trip_id") or "").strip()
            route_id = trip_to_route.get(trip_id)
            if route_id is None:
                continue
            stop_id = (row.get("stop_id") or "").strip()
            if stop_id:
                stop_routes[stop_id].add(route_id)

        needed_shapes = {
            sid
            for branch_map in route_headsign_shapes.values()
            for sids in branch_map.values()
            for sid in sids
        }
        raw_shapes: dict[str, list[tuple[int, float, float]]] = defaultdict(list)
        shapes_reader = _csv_rows(zf, "shapes.txt")
        if shapes_reader is not None and needed_shapes:
            for row in shapes_reader:
                shape_id = (row.get("shape_id") or "").strip()
                if shape_id not in needed_shapes:
                    continue
                try:
                    lat = float(row["shape_pt_lat"])
                    lng = float(row["shape_pt_lon"])
                    seq = int(row["shape_pt_sequence"])
                except (KeyError, TypeError, ValueError):
                    continue
                raw_shapes[shape_id].append((seq, lat, lng))

        simplified_shapes: dict[str, list[list[float]]] = {}
        for shape_id, pts in raw_shapes.items():
            pts.sort(key=lambda item: item[0])
            coords = [(lat, lng) for _, lat, lng in pts]
            reduced = simplify_polyline(coords, simplify_tol)
            simplified_shapes[shape_id] = [
                [round(lat, 5), round(lng, 5)] for lat, lng in reduced
            ]

        stops_by_id: dict[str, dict[str, Any]] = {}
        parent_stops: dict[str, dict[str, Any]] = {}
        stops_reader = _csv_rows(zf, "stops.txt")
        if stops_reader is None:
            raise ValueError("GTFS archive missing stops.txt")
        for row in stops_reader:
            stop_id = (row.get("stop_id") or "").strip()
            if not stop_id:
                continue
            loc_type = (row.get("location_type") or "0").strip() or "0"
            if loc_type == "2":
                # Ignore station entrance nodes.
                continue
            try:
                lat = float(row["stop_lat"])
                lng = float(row["stop_lon"])
            except (KeyError, TypeError, ValueError):
                continue
            if not (min_lat <= lat <= max_lat and min_lng <= lng <= max_lng):
                continue
            stop_record = {
                "stopId": stop_id,
                "stopCode": (row.get("stop_code") or "").strip(),
                "stopName": (row.get("stop_name") or "").strip(),
                "lat": lat,
                "lng": lng,
                "locationType": loc_type,
                "parentStation": (row.get("parent_station") or "").strip(),
            }
            if loc_type == "1":
                parent_stops[stop_id] = stop_record
            else:
                stops_by_id[stop_id] = stop_record

    # Build route polylines output.
    output_routes: list[dict[str, Any]] = []
    for route_id, route_meta in sorted(
        routes_by_id.items(),
        key=lambda kv: (TIER_PRIORITY.index(kv[1]["tier"]), kv[1]["shortName"]),
    ):
        route_entry = dict(route_meta)
        if route_meta["tier"] in shape_tiers:
            selected_polylines: list[list[list[float]]] = []
            seen_endpoints: set[tuple[tuple[float, float], tuple[float, float]]] = set()
            branch_map = route_headsign_shapes.get(route_id, {})
            # Longest shape per distinct headsign/branch.
            branch_candidates: list[list[list[float]]] = []
            for sids in branch_map.values():
                best_poly: list[list[float]] | None = None
                for sid in sids:
                    poly = simplified_shapes.get(sid)
                    if poly and (best_poly is None or len(poly) > len(best_poly)):
                        best_poly = poly
                if best_poly and len(best_poly) >= 2:
                    branch_candidates.append(best_poly)
            branch_candidates.sort(key=len, reverse=True)
            for poly in branch_candidates:
                start = (round(poly[0][0], 3), round(poly[0][1], 3))
                end = (round(poly[-1][0], 3), round(poly[-1][1], 3))
                sig = (start, end)
                rev_sig = (end, start)
                if sig in seen_endpoints or rev_sig in seen_endpoints:
                    continue
                seen_endpoints.add(sig)
                selected_polylines.append(poly)
                if len(selected_polylines) >= 4:
                    break
            route_entry["polylines"] = selected_polylines
        else:
            route_entry["polylines"] = []
        output_routes.append(route_entry)

    # Phase A: Parent stations (location_type == '1').
    station_hubs: dict[str, dict[str, Any]] = {}
    for parent_id, p in parent_stops.items():
        station_hubs[parent_id] = {
            "hubId": f"stn_{parent_id}",
            "name": p["stopName"],
            "lat": p["lat"],
            "lng": p["lng"],
            "childStops": [],
            "routeIds": set(stop_routes.get(parent_id, set())),
        }

    unattached_stops: list[dict[str, Any]] = []
    for stop in stops_by_id.values():
        routes_for_stop = stop_routes.get(stop["stopId"], set())
        if not routes_for_stop:
            continue
        parent_id = stop["parentStation"]
        if parent_id and parent_id in station_hubs:
            hub = station_hubs[parent_id]
            hub["childStops"].append(stop)
            hub["routeIds"].update(routes_for_stop)
        else:
            unattached_stops.append(stop)

    # Prune inactive parent hubs (no routes and no active child stops).
    active_station_hubs = {
        pid: hub
        for pid, hub in station_hubs.items()
        if hub["routeIds"] or hub["childStops"]
    }

    # Phase B: Attach unlinked nearby @ Bay / Station stops to matching parent stations.
    station_key_index: dict[str, list[dict[str, Any]]] = defaultdict(list)
    for hub in active_station_hubs.values():
        station_key_index[station_match_key(hub["name"])].append(hub)

    remaining_bus_stops: list[dict[str, Any]] = []
    for stop in unattached_stops:
        key = station_match_key(stop["stopName"])
        candidates = station_key_index.get(key)
        attached = False
        if candidates:
            closest_hub = None
            closest_dist = float("inf")
            for hub in candidates:
                dist = haversine_meters(stop["lat"], stop["lng"], hub["lat"], hub["lng"])
                if dist < closest_dist:
                    closest_dist = dist
                    closest_hub = hub
            if closest_hub is not None and closest_dist <= exchange_radius:
                closest_hub["childStops"].append(stop)
                closest_hub["routeIds"].update(stop_routes[stop["stopId"]])
                attached = True
        if not attached:
            remaining_bus_stops.append(stop)

    # Phase C: Directional clustering for remaining bus stops.
    groups_by_key: dict[str, list[dict[str, Any]]] = defaultdict(list)
    for stop in remaining_bus_stops:
        display_name, canonical_key = normalize_stop_base_name(stop["stopName"])
        stop["cleanDisplayName"] = display_name
        stop["canonicalKey"] = canonical_key
        groups_by_key[canonical_key].append(stop)

    bus_clusters: list[dict[str, Any]] = []
    for canonical_key, stops_in_group in sorted(groups_by_key.items()):
        # Initial single-stop clusters.
        local_clusters: list[list[dict[str, Any]]] = [[s] for s in stops_in_group]

        def cluster_centroid(cluster: list[dict[str, Any]]) -> tuple[float, float]:
            n_pts = len(cluster)
            return (
                sum(s["lat"] for s in cluster) / n_pts,
                sum(s["lng"] for s in cluster) / n_pts,
            )

        def should_merge(c1: list[dict[str, Any]], c2: list[dict[str, Any]]) -> bool:
            lat1, lng1 = cluster_centroid(c1)
            lat2, lng2 = cluster_centroid(c2)
            centroid_dist = haversine_meters(lat1, lng1, lat2, lng2)
            is_exchange = any(_is_exchange_stop_name(s["stopName"]) for s in c1 + c2)
            threshold = exchange_radius if is_exchange else bus_radius
            if centroid_dist <= threshold:
                return True
            for s1 in c1:
                for s2 in c2:
                    if haversine_meters(s1["lat"], s1["lng"], s2["lat"], s2["lng"]) <= threshold:
                        return True
            return False

        # Iteratively merge clusters until stable so no pair stays within threshold.
        merged = True
        while merged:
            merged = False
            i = 0
            while i < len(local_clusters):
                j = i + 1
                while j < len(local_clusters):
                    if should_merge(local_clusters[i], local_clusters[j]):
                        local_clusters[i].extend(local_clusters[j])
                        local_clusters.pop(j)
                        merged = True
                    else:
                        j += 1
                i += 1

        for idx, cluster in enumerate(local_clusters):
            c_lat, c_lng = cluster_centroid(cluster)
            # Pick most common cleanDisplayName (ties broken deterministically).
            names = sorted(s["cleanDisplayName"] for s in cluster)
            display_name = max(set(names), key=names.count)
            r_ids: set[str] = set()
            for s in cluster:
                r_ids.update(stop_routes[s["stopId"]])
            bus_clusters.append(
                {
                    "hubId": _make_hub_id("bus", canonical_key, idx),
                    "name": display_name,
                    "lat": c_lat,
                    "lng": c_lng,
                    "childStops": cluster,
                    "routeIds": r_ids,
                }
            )

    all_raw_hubs = list(active_station_hubs.values()) + bus_clusters
    normalized_hubs: list[dict[str, Any]] = []
    tier_counts: dict[str, int] = defaultdict(int)

    for raw_hub in all_raw_hubs:
        hub_name = raw_hub["name"].strip()
        r_ids = sorted(raw_hub["routeIds"])
        if not r_ids or not hub_name:
            continue
        tiers_set = {routes_by_id[rid]["tier"] for rid in r_ids if rid in routes_by_id}
        ordered_tiers = _sorted_tiers(tiers_set)
        if not ordered_tiers:
            continue
        primary_tier = ordered_tiers[0]
        tier_counts[primary_tier] += 1
        route_shorts = sorted(
            {routes_by_id[rid]["shortName"] for rid in r_ids if rid in routes_by_id}
        )
        child_ids = sorted({s["stopId"] for s in raw_hub["childStops"]})
        stop_codes = sorted({s["stopCode"] for s in raw_hub["childStops"] if s["stopCode"]})
        normalized_hubs.append(
            {
                "hubId": raw_hub["hubId"],
                "name": hub_name,
                "nameLength": len(hub_name),
                "lat": round(raw_hub["lat"], 6),
                "lng": round(raw_hub["lng"], 6),
                "childStopIds": child_ids,
                "stopCodes": stop_codes,
                "routeIds": r_ids,
                "routeShortNames": route_shorts,
                "tiers": ordered_tiers,
                "primaryTier": primary_tier,
                "peakOnly": ordered_tiers == ["wce"],
            }
        )

    normalized_hubs.sort(
        key=lambda h: (TIER_PRIORITY.index(h["primaryTier"]), h["name"], h["hubId"])
    )

    return {
        "schemaVersion": 1,
        "regionId": config.get("regionId", "lower_mainland_bc"),
        "displayName": config.get("displayName", "Lower Mainland, BC"),
        "generatedAtUtc": dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "attribution": config.get("attribution", ""),
        "feedInfo": feed_info,
        "stats": {
            "totalHubs": len(normalized_hubs),
            "totalRoutes": len(output_routes),
            "hubsByPrimaryTier": {t: tier_counts.get(t, 0) for t in TIER_PRIORITY},
        },
        "routes": output_routes,
        "hubs": normalized_hubs,
    }


def build_schedule_bundle(
    zip_source: Path | bytes,
    config: dict[str, Any],
) -> dict[str, Any]:
    """Extract compact route metadata & rail/WCE/RapidBus upcoming stop schedules."""
    schedule_tiers = {"rail_ferry", "wce", "rapidbus"}

    with _open_zip(zip_source) as zf:
        routes_reader = _csv_rows(zf, "routes.txt")
        if routes_reader is None:
            raise ValueError("GTFS archive missing routes.txt")

        routes_meta: dict[str, dict[str, Any]] = {}
        for row in routes_reader:
            tier = classify_route_tier(row, config)
            if tier is None:
                continue
            route_id = (row.get("route_id") or "").strip()
            if not route_id:
                continue
            routes_meta[route_id] = {
                "shortName": normalize_route_short_name(row),
                "longName": (row.get("route_long_name") or "").strip(),
                "tier": tier,
                "colorHex": _resolve_color_hex(row, tier),
                "dirHeadsigns": {},
            }

        service_buckets: dict[str, set[str]] = {}
        cal_reader = _csv_rows(zf, "calendar.txt")
        if cal_reader is not None:
            for row in cal_reader:
                sid = (row.get("service_id") or "").strip()
                if not sid:
                    continue
                buckets: set[str] = set()
                if any(
                    row.get(d) == "1"
                    for d in ("monday", "tuesday", "wednesday", "thursday", "friday")
                ):
                    buckets.add("wk")
                if row.get("saturday") == "1":
                    buckets.add("sa")
                if row.get("sunday") == "1":
                    buckets.add("su")
                if buckets:
                    service_buckets[sid] = buckets

        dir_headsign_counts: dict[str, dict[str, dict[str, int]]] = defaultdict(
            lambda: defaultdict(lambda: defaultdict(int))
        )
        scheduled_trips: dict[str, tuple[str, str, set[str]]] = {}
        trips_reader = _csv_rows(zf, "trips.txt")
        if trips_reader is None:
            raise ValueError("GTFS archive missing trips.txt")

        for row in trips_reader:
            route_id = (row.get("route_id") or "").strip()
            meta = routes_meta.get(route_id)
            if meta is None:
                continue
            direction_id = (row.get("direction_id") or "0").strip() or "0"
            headsign = (row.get("trip_headsign") or "").strip()
            if headsign:
                dir_headsign_counts[route_id][direction_id][headsign] += 1

            if meta["tier"] not in schedule_tiers:
                continue
            trip_id = (row.get("trip_id") or "").strip()
            if not trip_id:
                continue
            sid = (row.get("service_id") or "").strip()
            buckets = service_buckets.get(sid)
            if buckets is None:
                if cal_reader is None:
                    buckets = {"wk", "sa", "su"}
                else:
                    continue
            scheduled_trips[trip_id] = (route_id, headsign or meta["longName"] or meta["shortName"], buckets)

        for route_id, dir_map in dir_headsign_counts.items():
            routes_meta[route_id]["dirHeadsigns"] = {
                dir_id: max(counts.items(), key=lambda kv: kv[1])[0]
                for dir_id, counts in sorted(dir_map.items())
                if counts
            }

        raw_stop_schedules: dict[str, dict[tuple[str, str], dict[str, set[int]]]] = defaultdict(
            lambda: defaultdict(lambda: {"wk": set(), "sa": set(), "su": set()})
        )
        stop_times_reader = _csv_rows(zf, "stop_times.txt")
        if stop_times_reader is None:
            raise ValueError("GTFS archive missing stop_times.txt")

        for row in stop_times_reader:
            trip_entry = scheduled_trips.get((row.get("trip_id") or "").strip())
            if trip_entry is None:
                continue
            stop_id = (row.get("stop_id") or "").strip()
            dep_str = (row.get("departure_time") or row.get("arrival_time") or "").strip()
            if not stop_id or not dep_str:
                continue
            parts = dep_str.split(":")
            if len(parts) < 2:
                continue
            try:
                mins = int(parts[0]) * 60 + int(parts[1])
            except ValueError:
                continue
            route_id, headsign, buckets = trip_entry
            entry = raw_stop_schedules[stop_id][(route_id, headsign)]
            for b in buckets:
                entry[b].add(mins)

    stop_schedules = {
        stop_id: [
            {
                "r": route_id,
                "h": headsign,
                "wk": sorted(buckets["wk"]),
                "sa": sorted(buckets["sa"]),
                "su": sorted(buckets["su"]),
            }
            for (route_id, headsign), buckets in sorted(entries.items())
        ]
        for stop_id, entries in sorted(raw_stop_schedules.items())
    }

    return {
        "schemaVersion": 1,
        "regionId": config.get("regionId", "lower_mainland_bc"),
        "timezone": "America/Vancouver",
        "generatedAtUtc": dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "routeMeta": routes_meta,
        "stopSchedules": stop_schedules,
    }


def upload_gtfs_json(
    json_bytes: bytes,
    config: dict[str, Any],
    service_account_path: Path,
    configure_cors: bool = False,
    storage_path_override: str | None = None,
) -> str:
    """Upload normalized GTFS JSON to Firebase Cloud Storage using Admin SDK."""
    import firebase_admin
    from firebase_admin import credentials, storage

    if not service_account_path.exists():
        raise FileNotFoundError(
            f"Service account JSON not found at {service_account_path}"
        )

    bucket_name = config["storageBucket"]
    storage_path = storage_path_override or config["storagePath"]

    if not firebase_admin._apps:
        cred = credentials.Certificate(str(service_account_path))
        firebase_admin.initialize_app(cred, {"storageBucket": bucket_name})

    bucket = storage.bucket(bucket_name)
    if configure_cors:
        bucket.cors = [
            {
                "origin": [
                    "http://localhost",
                    "http://localhost:8080",
                    "http://127.0.0.1",
                    "https://hide-and-seek-van.web.app",
                    "https://hide-and-seek-van.firebaseapp.com",
                    "*",
                ],
                "method": ["GET", "HEAD"],
                "responseHeader": [
                    "Content-Type",
                    "Access-Control-Allow-Origin",
                ],
                "maxAgeSeconds": 3600,
            }
        ]
        bucket.patch()

    blob = bucket.blob(storage_path)
    blob.cache_control = "public, max-age=3600"
    blob.upload_from_string(json_bytes, content_type="application/json")
    return f"gs://{bucket_name}/{storage_path}"


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Ingest TransLink GTFS Static ZIP into normalized Jet Lag dataset."
    )
    parser.add_argument(
        "--config",
        type=Path,
        default=Path(__file__).with_name("config_lower_mainland.json"),
    )
    parser.add_argument("--zip", type=Path, default=None, help="Optional local GTFS ZIP")
    parser.add_argument(
        "--output",
        type=Path,
        default=Path(__file__).parent / "output" / "gtfs_normalized.json",
    )
    parser.add_argument("--upload", action="store_true", help="Upload output to Storage")
    parser.add_argument(
        "--configure-cors",
        action="store_true",
        help="Apply browser GET CORS headers on the Cloud Storage bucket",
    )
    parser.add_argument(
        "--service-account",
        type=Path,
        default=Path(__file__).resolve().parents[2] / "serviceAccountKey.json",
    )
    args = parser.parse_args()

    config = json.loads(args.config.read_text(encoding="utf-8"))
    if args.zip is not None:
        zip_bytes = args.zip.read_bytes()
    else:
        cache_dir = Path(__file__).parent / ".cache"
        cache_dir.mkdir(parents=True, exist_ok=True)
        resp = requests.get(config["gtfsStaticUrl"], timeout=60)
        resp.raise_for_status()
        zip_bytes = resp.content
        (cache_dir / "google_transit.zip").write_bytes(zip_bytes)

    dataset = parse_gtfs_zip(zip_bytes, config)
    payload_text = json.dumps(dataset, separators=(",", ":"), ensure_ascii=False)
    payload_bytes = payload_text.encode("utf-8")

    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_bytes(payload_bytes)
    print(
        f"Wrote {args.output} ({len(payload_bytes) / (1024 * 1024):.2f} MB) — "
        f"{dataset['stats']}"
    )

    if args.upload:
        gs_uri = upload_gtfs_json(
            payload_bytes,
            config,
            args.service_account,
            configure_cors=args.configure_cors,
        )
        print(f"Uploaded to {gs_uri}")

    schedule_bundle = build_schedule_bundle(zip_bytes, config)
    schedule_bytes = json.dumps(
        schedule_bundle, separators=(",", ":"), ensure_ascii=False
    ).encode("utf-8")
    schedule_output = args.output.parent / "gtfs_schedules.json"
    schedule_output.write_bytes(schedule_bytes)
    print(
        f"Wrote {schedule_output} ({len(schedule_bytes) / 1024:.1f} KB) — "
        f"{len(schedule_bundle['routeMeta'])} routes, "
        f"{len(schedule_bundle['stopSchedules'])} scheduled stops"
    )
    if args.upload:
        region_id = config.get("regionId", "lower_mainland_bc")
        sched_uri = upload_gtfs_json(
            schedule_bytes,
            config,
            args.service_account,
            storage_path_override=f"regions/{region_id}/gtfs_schedules.json",
        )
        print(f"Uploaded schedule bundle to {sched_uri}")


if __name__ == "__main__":
    main()
