"""OpenStreetMap Overpass, municipal neighborhoods, landmasses, POIs & DEM ingestion.

Builds the compact Firestore `regions/<regionId>` document (strictly < 900 KB)
containing simplified administrative boundaries, Vancouver neighborhoods (or OSM
admin_level=10), islands/landmasses, categorized POIs across all 15 Hide+Seek
categories, and an Open-Meteo elevation grid. Optionally enriches normalized
GTFS hubs with `elevationM`.
"""

from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import re
import time
from collections import defaultdict
from pathlib import Path
from typing import Any

import requests

from dem_lookup import (
    build_elevation_grid,
    fetch_elevations,
    interpolate_grid_elevation,
)
from ingest_gtfs import haversine_meters, simplify_polyline, upload_gtfs_json

_USER_AGENT = "HideAndSeekLowerMainlandIngest/0.7 (non-commercial personal project)"

# Key Metro Vancouver coastal waypoints so Coastline measuring works cleanly even
# where OSM coastline ways split into thousands of raw segments.
_LOWER_MAINLAND_COASTLINE_ANCHORS = [
    ("English Bay Coastline", 49.2869, -123.1436, "coastline_english_bay"),
    ("Spanish Banks Coastline", 49.2772, -123.2171, "coastline_spanish_banks"),
    ("Burrard Inlet (Coal Harbour)", 49.2907, -123.1165, "coastline_coal_harbour"),
    ("Lonsdale Waterfront Coastline", 49.3095, -123.0815, "coastline_lonsdale"),
    ("Ambleside Seawall Coastline", 49.3267, -123.1544, "coastline_ambleside"),
    ("Horseshoe Bay Coastline", 49.3736, -123.2712, "coastline_horseshoe_bay"),
    ("Deep Cove Coastline", 49.3274, -122.9485, "coastline_deep_cove"),
    ("Rocky Point (Burrard Inlet)", 49.2782, -122.8492, "coastline_rocky_point"),
    ("Steveston Harbour Coastline", 49.1243, -123.1823, "coastline_steveston"),
    ("Boundary Bay / White Rock Coastline", 49.0202, -122.8012, "coastline_white_rock"),
]


def _slugify(text: str) -> str:
    return re.sub(r"[^a-z0-9]+", "_", text.lower()).strip("_")[:48]


def _pts_close(
    a: tuple[float, float],
    b: tuple[float, float],
    eps: float = 1e-5,
) -> bool:
    return abs(a[0] - b[0]) <= eps and abs(a[1] - b[1]) <= eps


def stitch_osm_ways_to_rings(
    ways: list[list[tuple[float, float]]],
) -> list[list[tuple[float, float]]]:
    """Stitch unordered OSM outer way segments into closed polygon rings."""
    pool = [list(w) for w in ways if len(w) >= 2]
    rings: list[list[tuple[float, float]]] = []

    while pool:
        current = pool.pop(0)
        progressed = True
        while progressed and not _pts_close(current[0], current[-1]):
            progressed = False
            for idx, seg in enumerate(pool):
                if _pts_close(current[-1], seg[0]):
                    current.extend(seg[1:])
                    pool.pop(idx)
                    progressed = True
                    break
                if _pts_close(current[-1], seg[-1]):
                    current.extend(list(reversed(seg[:-1])))
                    pool.pop(idx)
                    progressed = True
                    break
                if _pts_close(current[0], seg[-1]):
                    current = list(seg[:-1]) + current
                    pool.pop(idx)
                    progressed = True
                    break
                if _pts_close(current[0], seg[0]):
                    current = list(reversed(seg[1:])) + current
                    pool.pop(idx)
                    progressed = True
                    break
        if len(current) >= 3:
            if not _pts_close(current[0], current[-1]):
                current.append(current[0])
            rings.append(current)

    return rings


def encode_firestore_rings(
    rings: list[list[tuple[float, float]]],
    tolerance_deg: float,
) -> tuple[list[dict[str, Any]], dict[str, float] | None, dict[str, float] | None]:
    """Simplify rings and flatten into Firestore-safe `[{"pts": [lat, lng, ...]}]`."""
    encoded: list[dict[str, Any]] = []
    min_lat = 90.0
    max_lat = -90.0
    min_lng = 180.0
    max_lng = -180.0

    for ring in rings:
        if len(ring) < 3:
            continue
        open_pts = ring[:-1] if _pts_close(ring[0], ring[-1]) else list(ring)
        if len(open_pts) < 3:
            continue
        simplified = simplify_polyline(open_pts, tolerance_deg)
        if len(simplified) < 3:
            simplified = open_pts[:3]
        flat: list[float] = []
        for lat, lng in simplified:
            rlat = round(float(lat), 4)
            rlng = round(float(lng), 4)
            flat.extend([rlat, rlng])
            min_lat = min(min_lat, rlat)
            max_lat = max(max_lat, rlat)
            min_lng = min(min_lng, rlng)
            max_lng = max(max_lng, rlng)
        if len(flat) >= 6:
            encoded.append({"pts": flat})

    if not encoded:
        return [], None, None

    bbox = {
        "minLat": min_lat,
        "maxLat": max_lat,
        "minLng": min_lng,
        "maxLng": max_lng,
    }
    center = {
        "lat": round((min_lat + max_lat) / 2.0, 5),
        "lng": round((min_lng + max_lng) / 2.0, 5),
    }
    return encoded, bbox, center


def query_overpass(
    query: str,
    overpass_urls: list[str],
    cache_dir: Path | None = None,
    cache_name: str | None = None,
) -> dict[str, Any]:
    """Query Overpass API across mirror URLs with optional local JSON cache."""
    if cache_dir is not None and cache_name is not None:
        key_hash = hashlib.sha256(query.encode("utf-8")).hexdigest()[:12]
        cache_file = cache_dir / f"overpass_{cache_name}_{key_hash}.json"
        if cache_file.exists():
            return json.loads(cache_file.read_text(encoding="utf-8"))
    else:
        cache_file = None

    last_err: Exception | None = None
    for url in overpass_urls:
        for attempt in range(2):
            try:
                resp = requests.post(
                    url,
                    data={"data": query},
                    headers={"User-Agent": _USER_AGENT},
                    timeout=75,
                )
                if resp.status_code in (429, 504):
                    time.sleep(2.0 * (attempt + 1))
                    continue
                resp.raise_for_status()
                data = resp.json()
                if "elements" not in data:
                    raise RuntimeError(f"Overpass error from {url}: {str(data)[:200]}")
                if cache_file is not None:
                    cache_file.parent.mkdir(parents=True, exist_ok=True)
                    cache_file.write_text(
                        json.dumps(data, ensure_ascii=False),
                        encoding="utf-8",
                    )
                return data
            except Exception as ex:
                last_err = ex
                time.sleep(1.0)
    raise RuntimeError(f"All Overpass endpoints failed: {last_err}")


def _extract_relation_outer_rings(element: dict[str, Any]) -> list[list[tuple[float, float]]]:
    outer_ways: list[list[tuple[float, float]]] = []
    for member in element.get("members", []):
        role = (member.get("role") or "outer").strip()
        if member.get("type") == "way" and role in ("outer", ""):
            geom = member.get("geometry") or []
            pts = [(float(pt["lat"]), float(pt["lon"])) for pt in geom]
            if len(pts) >= 2:
                outer_ways.append(pts)
    return stitch_osm_ways_to_rings(outer_ways)


def _bbox_str(bbox: list[float]) -> str:
    return f"{bbox[0]},{bbox[1]},{bbox[2]},{bbox[3]}"


def fetch_municipalities(
    osm_cfg: dict[str, Any],
    cache_dir: Path | None,
) -> list[dict[str, Any]]:
    bbox = _bbox_str(osm_cfg["bbox"])
    q = f'[out:json][timeout:60];relation["boundary"="administrative"]["admin_level"="8"]({bbox});out body geom;'
    data = query_overpass(q, osm_cfg["overpassUrls"], cache_dir, "admin8_polys")

    target_muni = set(osm_cfg.get("municipalityNames", []))
    electoral = set(osm_cfg.get("electoralAreaNames", []))
    allowed = target_muni | electoral
    tol = float(osm_cfg.get("municipalitySimplifyToleranceDeg", 0.0012))

    # Collect raw elements by admin_level=8 name first so mergedSubBoundaries can
    # fold campus/enclave rings (e.g., UBC inside Electoral Area A) into UEL.
    elements_by_name: dict[str, dict[str, Any]] = {}
    for el in data.get("elements", []):
        tags = el.get("tags") or {}
        name = (tags.get("name") or "").strip()
        if name:
            elements_by_name[name] = el

    # Deduplicate by name, keeping the largest ring vertex count if duplicates exist.
    by_name: dict[str, dict[str, Any]] = {}
    for el in data.get("elements", []):
        tags = el.get("tags") or {}
        name = (tags.get("name") or "").strip()
        if not name or (allowed and name not in allowed):
            continue
        rings = _extract_relation_outer_rings(el)
        if not rings:
            continue
        encoded_rings, bbox_dict, center = encode_firestore_rings(rings, tol)
        if not encoded_rings or bbox_dict is None or center is None:
            continue
        vertex_count = sum(len(r["pts"]) for r in encoded_rings)
        existing = by_name.get(name)
        if existing is not None and existing["_verts"] >= vertex_count:
            continue
        by_name[name] = {
            "id": f"muni_{_slugify(name)}",
            "name": name,
            "adminLevel": 8,
            "osmId": f"relation/{el['id']}",
            "isElectoralArea": name in electoral,
            "center": center,
            "bbox": bbox_dict,
            "rings": encoded_rings,
            "_rawRings": rings,
            "_verts": vertex_count,
        }

    for merge_spec in osm_cfg.get("mergedSubBoundaries", []):
        target_name = merge_spec.get("targetMunicipalityName", "")
        source_name = merge_spec.get("sourceAdmin8Name", "")
        if target_name not in by_name or source_name not in elements_by_name:
            continue
        source_rings = _extract_relation_outer_rings(elements_by_name[source_name])
        bbox_filter = merge_spec.get("ringBboxFilter")
        matched_rings: list[list[tuple[float, float]]] = []
        for ring in source_rings:
            if not ring:
                continue
            r_min_lat = min(pt[0] for pt in ring)
            r_max_lat = max(pt[0] for pt in ring)
            r_min_lng = min(pt[1] for pt in ring)
            r_max_lng = max(pt[1] for pt in ring)
            if bbox_filter and len(bbox_filter) == 4:
                f_min_lat, f_min_lng, f_max_lat, f_max_lng = bbox_filter
                if not (
                    r_min_lat >= f_min_lat
                    and r_max_lat <= f_max_lat
                    and r_min_lng >= f_min_lng
                    and r_max_lng <= f_max_lng
                ):
                    continue
            matched_rings.append(ring)
        if not matched_rings:
            continue
        target_entry = by_name[target_name]
        new_raw_rings = (
            matched_rings
            if merge_spec.get("replaceTargetRings")
            else (target_entry["_rawRings"] + matched_rings)
        )
        encoded_rings, bbox_dict, center = encode_firestore_rings(new_raw_rings, tol)
        if encoded_rings and bbox_dict and center:
            target_entry["_rawRings"] = new_raw_rings
            target_entry["rings"] = encoded_rings
            target_entry["bbox"] = bbox_dict
            target_entry["center"] = center
            if merge_spec.get("displayName"):
                target_entry["name"] = merge_spec["displayName"]

    reserve_mapping = osm_cfg.get("mergedReserveBoundaries") or {}
    if reserve_mapping:
        q_reserves = (
            f'[out:json][timeout:60];relation["boundary"="aboriginal_lands"]({bbox});'
            'out body geom;'
        )
        reserves_data = query_overpass(
            q_reserves,
            osm_cfg["overpassUrls"],
            cache_dir,
            "reserves_polys",
        )
        reserves_by_target: dict[str, list[list[tuple[float, float]]]] = defaultdict(list)
        for el in reserves_data.get("elements", []):
            tags = el.get("tags") or {}
            res_name = (tags.get("name") or "").strip()
            target_muni = reserve_mapping.get(res_name)
            if not target_muni or target_muni not in by_name:
                continue
            res_rings = _extract_relation_outer_rings(el)
            if res_rings:
                reserves_by_target[target_muni].extend(res_rings)

        for target_muni, extra_rings in reserves_by_target.items():
            target_entry = by_name[target_muni]
            combined_raw = target_entry["_rawRings"] + extra_rings
            encoded_rings, bbox_dict, center = encode_firestore_rings(combined_raw, tol)
            if encoded_rings and bbox_dict and center:
                target_entry["_rawRings"] = combined_raw
                target_entry["rings"] = encoded_rings
                target_entry["bbox"] = bbox_dict
                target_entry["center"] = center

    result = []
    for name in sorted(by_name):
        item = dict(by_name[name])
        item.pop("_verts", None)
        result.append(item)
    return result


def fetch_neighborhoods(
    osm_cfg: dict[str, Any],
    cache_dir: Path | None,
) -> list[dict[str, Any]]:
    url = osm_cfg.get("neighborhoodGeoJsonUrl")
    parent_muni = osm_cfg.get("neighborhoodParentMunicipality", "Vancouver")
    tol = float(osm_cfg.get("neighborhoodSimplifyToleranceDeg", 0.0005))

    if not url:
        return []

    cache_file = (cache_dir / "neighborhoods_geojson.json") if cache_dir else None
    if cache_file is not None and cache_file.exists():
        geojson = json.loads(cache_file.read_text(encoding="utf-8"))
    else:
        resp = requests.get(url, headers={"User-Agent": _USER_AGENT}, timeout=30)
        resp.raise_for_status()
        geojson = resp.json()
        if cache_file is not None:
            cache_file.parent.mkdir(parents=True, exist_ok=True)
            cache_file.write_text(json.dumps(geojson), encoding="utf-8")

    neighborhoods: list[dict[str, Any]] = []
    for feat in geojson.get("features", []):
        props = feat.get("properties") or {}
        name = (props.get("name") or props.get("mapid") or "").strip()
        geom = feat.get("geometry") or {}
        gtype = geom.get("type")
        coords = geom.get("coordinates") or []
        raw_rings: list[list[tuple[float, float]]] = []
        if gtype == "Polygon" and coords:
            raw_rings.append([(float(pt[1]), float(pt[0])) for pt in coords[0]])
        elif gtype == "MultiPolygon":
            for poly in coords:
                if poly:
                    raw_rings.append([(float(pt[1]), float(pt[0])) for pt in poly[0]])
        encoded_rings, bbox_dict, center = encode_firestore_rings(raw_rings, tol)
        if not name or not encoded_rings or bbox_dict is None or center is None:
            continue
        neighborhoods.append(
            {
                "id": f"nbhd_{_slugify(name)}",
                "name": name,
                "adminLevel": 10,
                "parentMunicipality": parent_muni,
                "center": center,
                "bbox": bbox_dict,
                "rings": encoded_rings,
                "_rawRings": raw_rings,
            }
        )

    neighborhoods.sort(key=lambda item: item["name"])
    return neighborhoods


def fetch_landmasses(
    osm_cfg: dict[str, Any],
    cache_dir: Path | None,
) -> list[dict[str, Any]]:
    bbox = _bbox_str(osm_cfg["bbox"])
    q = f"""[out:json][timeout:60];
(
  way["place"="island"]({bbox});
  relation["place"="island"]({bbox});
);
out body geom;"""
    data = query_overpass(q, osm_cfg["overpassUrls"], cache_dir, "islands_polys")

    target_islands = set(osm_cfg.get("islandNames", []))
    tol = float(osm_cfg.get("islandSimplifyToleranceDeg", 0.001))
    by_name: dict[str, dict[str, Any]] = {}

    for el in data.get("elements", []):
        tags = el.get("tags") or {}
        name = (tags.get("name") or "").strip()
        if not name or (target_islands and name not in target_islands):
            continue
        if el["type"] == "way":
            geom = el.get("geometry") or []
            rings = [[(float(pt["lat"]), float(pt["lon"])) for pt in geom]]
        else:
            rings = _extract_relation_outer_rings(el)
        if not rings:
            continue
        encoded_rings, bbox_dict, center = encode_firestore_rings(rings, tol)
        if not encoded_rings or bbox_dict is None or center is None:
            continue
        verts = sum(len(r["pts"]) for r in encoded_rings)
        existing = by_name.get(name)
        if existing is not None and existing["_verts"] >= verts:
            continue
        by_name[name] = {
            "id": f"landmass_{_slugify(name)}",
            "name": name,
            "osmId": f"{el['type']}/{el['id']}",
            "isMainlandFallback": False,
            "center": center,
            "bbox": bbox_dict,
            "rings": encoded_rings,
            "_rawRings": rings,
            "_verts": verts,
        }

    landmasses = []
    for name in sorted(by_name):
        item = dict(by_name[name])
        item.pop("_verts", None)
        landmasses.append(item)

    b = osm_cfg["bbox"]
    landmasses.append(
        {
            "id": "landmass_mainland",
            "name": "Mainland",
            "osmId": "logical/mainland",
            "isMainlandFallback": True,
            "center": {"lat": 49.25, "lng": -122.95},
            "bbox": {"minLat": b[0], "maxLat": b[2], "minLng": b[1], "maxLng": b[3]},
            "rings": [],
        }
    )
    return landmasses


def deduplicate_pois(
    pois: list[dict[str, Any]],
    radius_m: float = 150.0,
) -> list[dict[str, Any]]:
    """Collapse near-duplicate POIs sharing category and normalized name."""
    kept: list[dict[str, Any]] = []
    by_key: dict[tuple[str, str], list[dict[str, Any]]] = defaultdict(list)

    for poi in pois:
        norm_name = re.sub(r"[^a-z0-9]+", " ", poi["name"].lower()).strip()
        key = (poi["category"], norm_name)
        duplicate = False
        for existing in by_key[key]:
            if haversine_meters(poi["lat"], poi["lng"], existing["lat"], existing["lng"]) <= radius_m:
                duplicate = True
                break
        if not duplicate:
            by_key[key].append(poi)
            kept.append(poi)
    return kept


def _element_center(el: dict[str, Any]) -> tuple[float, float] | None:
    if "lat" in el and "lon" in el:
        return float(el["lat"]), float(el["lon"])
    c = el.get("center")
    if isinstance(c, dict) and "lat" in c and "lon" in c:
        return float(c["lat"]), float(c["lon"])
    return None


def fetch_pois(
    osm_cfg: dict[str, Any],
    cache_dir: Path | None,
    elevation_grid: dict[str, Any],
) -> list[dict[str, Any]]:
    bbox = _bbox_str(osm_cfg["bbox"])
    airport_bbox = _bbox_str(osm_cfg.get("airportBbox", osm_cfg["bbox"]))

    q_facilities = f"""[out:json][timeout:60];
(
  nwr["aeroway"="aerodrome"]["iata"]({airport_bbox});
  nwr["tourism"="zoo"]["name"]({bbox});
  nwr["tourism"="aquarium"]["name"]({bbox});
  nwr["tourism"="theme_park"]["name"]({bbox});
  nwr["name"~"Playland|PNE",i]["leisure"~"park|amusement"]({bbox});
  nwr["tourism"="museum"]["name"]({bbox});
  nwr["amenity"="cinema"]["name"]({bbox});
  nwr["amenity"="hospital"]["name"]({bbox});
  nwr["amenity"="library"]["name"]({bbox});
  nwr["leisure"="golf_course"]["name"]({bbox});
  nwr["office"="diplomatic"]["name"]({bbox});
  nwr["amenity"="embassy"]["name"]({bbox});
  nwr["railway"="station"]["highspeed"="yes"]({bbox});
);
out center tags;"""
    fac_data = query_overpass(q_facilities, osm_cfg["overpassUrls"], cache_dir, "pois_facilities")

    q_natural = f"""[out:json][timeout:60];
(
  node["natural"="peak"]["name"]({bbox});
  way["leisure"="park"]["name"]({bbox});
  relation["leisure"="park"]["name"]({bbox});
  way["leisure"="nature_reserve"]["name"]({bbox});
  relation["leisure"="nature_reserve"]["name"]({bbox});
  way["natural"="water"]["name"]({bbox});
  relation["natural"="water"]["name"]({bbox});
);
out center tags;"""
    nat_data = query_overpass(q_natural, osm_cfg["overpassUrls"], cache_dir, "pois_natural")

    raw_pois: list[dict[str, Any]] = []
    for el in fac_data.get("elements", []):
        tags = el.get("tags") or {}
        coords = _element_center(el)
        if coords is None:
            continue
        name = (tags.get("name") or "").strip()
        if not name:
            continue
        lat, lng = coords
        osm_id = f"{el['type']}/{el['id']}"

        category: str | None = None
        if tags.get("aeroway") == "aerodrome" and tags.get("iata"):
            iata = tags["iata"].strip().upper()
            if iata in ("YVR", "YXX", "CXH", "ZTS", "YPK"):
                category = "commercial_airport"
                if iata not in name:
                    name = f"{name} ({iata})"
        elif tags.get("tourism") == "zoo":
            category = "zoo"
        elif tags.get("tourism") == "aquarium":
            category = "aquarium"
        elif tags.get("tourism") == "theme_park" or (
            "playland" in name.lower() or "pacific national exhibition" in name.lower()
        ):
            category = "amusement_park"
        elif tags.get("tourism") == "museum":
            category = "museum"
        elif tags.get("amenity") == "cinema":
            category = "movie_theater"
        elif tags.get("amenity") == "hospital":
            category = "hospital"
        elif tags.get("amenity") == "library":
            category = "library"
        elif tags.get("leisure") == "golf_course":
            category = "golf_course"
        elif tags.get("office") == "diplomatic" or tags.get("amenity") == "embassy":
            category = "foreign_consulate"
        elif tags.get("railway") == "station" and tags.get("highspeed") == "yes":
            category = "high_speed_rail"

        if category is None:
            continue

        raw_pois.append(
            {
                "id": f"poi_{category}_{el['type']}_{el['id']}",
                "category": category,
                "name": name,
                "lat": round(lat, 6),
                "lng": round(lng, 6),
                "osmId": osm_id,
                "active": True,
                "elevationM": interpolate_grid_elevation(elevation_grid, lat, lng),
            }
        )

    parks: list[tuple[int, dict[str, Any]]] = []
    peaks: list[tuple[float, dict[str, Any]]] = []
    waters: list[tuple[int, dict[str, Any]]] = []

    for el in nat_data.get("elements", []):
        tags = el.get("tags") or {}
        coords = _element_center(el)
        if coords is None:
            continue
        name = (tags.get("name") or "").strip()
        if not name:
            continue
        lat, lng = coords
        osm_id = f"{el['type']}/{el['id']}"
        notability = (
            (3 if "wikidata" in tags or "wikipedia" in tags else 0)
            + (2 if el["type"] == "relation" else 0)
            + (1 if "regional" in (tags.get("park:type") or "").lower() or "regional" in name.lower() else 0)
        )

        if tags.get("natural") == "peak":
            try:
                ele = float(str(tags.get("ele", "0")).split(";")[0])
            except ValueError:
                ele = 0.0
            peaks.append(
                (
                    ele + notability * 1000.0,
                    {
                        "id": f"poi_mountain_{el['type']}_{el['id']}",
                        "category": "mountain",
                        "name": name,
                        "lat": round(lat, 6),
                        "lng": round(lng, 6),
                        "osmId": osm_id,
                        "active": True,
                        "elevationM": round(ele, 1)
                        if ele > 0
                        else interpolate_grid_elevation(elevation_grid, lat, lng),
                    },
                )
            )
        elif tags.get("leisure") in ("park", "nature_reserve"):
            parks.append(
                (
                    notability,
                    {
                        "id": f"poi_park_{el['type']}_{el['id']}",
                        "category": "park",
                        "name": name,
                        "lat": round(lat, 6),
                        "lng": round(lng, 6),
                        "osmId": osm_id,
                        "active": True,
                        "elevationM": interpolate_grid_elevation(elevation_grid, lat, lng),
                    },
                )
            )
        elif tags.get("natural") == "water":
            if any(skip in name.lower() for skip in ("pond", "basin", "reservoir")):
                continue
            waters.append(
                (
                    notability,
                    {
                        "id": f"poi_body_of_water_{el['type']}_{el['id']}",
                        "category": "body_of_water",
                        "name": name,
                        "lat": round(lat, 6),
                        "lng": round(lng, 6),
                        "osmId": osm_id,
                        "active": True,
                        "elevationM": interpolate_grid_elevation(elevation_grid, lat, lng),
                    },
                )
            )

    parks.sort(key=lambda item: (-item[0], item[1]["name"]))
    peaks.sort(key=lambda item: (-item[0], item[1]["name"]))
    waters.sort(key=lambda item: (-item[0], item[1]["name"]))

    raw_pois.extend(p for _, p in parks[:60])
    raw_pois.extend(p for _, p in peaks[:45])
    raw_pois.extend(p for _, p in waters[:40])

    for cname, clat, clng, cid in _LOWER_MAINLAND_COASTLINE_ANCHORS:
        raw_pois.append(
            {
                "id": f"poi_{cid}",
                "category": "coastline",
                "name": cname,
                "lat": clat,
                "lng": clng,
                "osmId": f"curated/{cid}",
                "active": True,
                "elevationM": 0.0,
            }
        )

    deduped = deduplicate_pois(raw_pois, radius_m=150.0)
    deduped.sort(key=lambda p: (p["category"], p["name"], p["id"]))
    return deduped


def _apply_tolerance_and_strip_raw(
    items: list[dict[str, Any]],
    tolerance_deg: float,
) -> list[dict[str, Any]]:
    cleaned: list[dict[str, Any]] = []
    for item in items:
        copy_item = {k: v for k, v in item.items() if k != "_rawRings"}
        raw_rings = item.get("_rawRings")
        if raw_rings:
            encoded, bbox, center = encode_firestore_rings(raw_rings, tolerance_deg)
            if encoded and bbox and center:
                copy_item["rings"] = encoded
                copy_item["bbox"] = bbox
                copy_item["center"] = center
        cleaned.append(copy_item)
    return cleaned


def build_region_document(
    config: dict[str, Any],
    cache_dir: Path | None = None,
) -> dict[str, Any]:
    """Build the complete `regions/<regionId>` Firestore document under size cap."""
    osm_cfg = config["osm"]
    grid_cfg = osm_cfg["elevationGridBounds"]
    elev_cache = (cache_dir / "elevation_cache.json") if cache_dir else None

    elevation_grid = build_elevation_grid(
        min_lat=float(grid_cfg["minLat"]),
        max_lat=float(grid_cfg["maxLat"]),
        min_lng=float(grid_cfg["minLng"]),
        max_lng=float(grid_cfg["maxLng"]),
        rows=int(grid_cfg["rows"]),
        cols=int(grid_cfg["cols"]),
        cache_path=elev_cache,
    )

    raw_munis = fetch_municipalities(osm_cfg, cache_dir)
    raw_nbhds = fetch_neighborhoods(osm_cfg, cache_dir)
    raw_landmasses = fetch_landmasses(osm_cfg, cache_dir)
    pois = fetch_pois(osm_cfg, cache_dir, elevation_grid)

    muni_tol = float(osm_cfg.get("municipalitySimplifyToleranceDeg", 0.0012))
    nbhd_tol = float(osm_cfg.get("neighborhoodSimplifyToleranceDeg", 0.0005))
    land_tol = float(osm_cfg.get("islandSimplifyToleranceDeg", 0.001))
    max_bytes = int(osm_cfg.get("maxFirestoreDocBytes", 900000))

    doc: dict[str, Any] = {}
    for scale in (1.0, 1.35, 1.75, 2.25):
        municipalities = _apply_tolerance_and_strip_raw(raw_munis, muni_tol * scale)
        neighborhoods = _apply_tolerance_and_strip_raw(raw_nbhds, nbhd_tol * scale)
        landmasses = _apply_tolerance_and_strip_raw(raw_landmasses, land_tol * scale)

        poi_counts: dict[str, int] = defaultdict(int)
        for p in pois:
            poi_counts[p["category"]] += 1

        doc = {
            "schemaVersion": 1,
            "regionId": config.get("regionId", "lower_mainland_bc"),
            "name": config.get("displayName", "Lower Mainland, BC"),
            "country": "CA",
            "storagePath": config.get(
                "storagePath",
                "regions/lower_mainland_bc/gtfs_normalized.json",
            ),
            "updatedAtUtc": dt.datetime.now(dt.timezone.utc).strftime(
                "%Y-%m-%dT%H:%M:%SZ"
            ),
            "elevationGrid": elevation_grid,
            "municipalities": municipalities,
            "neighborhoods": neighborhoods,
            "landmasses": landmasses,
            "defaultPois": pois,
            "stats": {
                "municipalityCount": sum(
                    1 for m in municipalities if not m.get("isElectoralArea")
                ),
                "electoralAreaCount": sum(
                    1 for m in municipalities if m.get("isElectoralArea")
                ),
                "neighborhoodCount": len(neighborhoods),
                "landmassCount": len(landmasses),
                "poiCount": len(pois),
                "poiCountsByCategory": dict(sorted(poi_counts.items())),
            },
        }
        size_bytes = len(
            json.dumps(doc, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
        )
        if size_bytes <= max_bytes:
            return doc

    raise RuntimeError(
        f"Region document still exceeds {max_bytes} bytes after simplification"
    )


def enrich_gtfs_with_elevation(
    gtfs_path: Path,
    elevation_grid: dict[str, Any],
    cache_dir: Path | None = None,
) -> bytes:
    """Attach `elevationM` to every GTFS hub using DEM lookup + grid interpolation."""
    data = json.loads(gtfs_path.read_text(encoding="utf-8"))
    hubs = data.get("hubs", [])
    priority_indices = [
        idx
        for idx, h in enumerate(hubs)
        if h.get("primaryTier") in ("rail_ferry", "rapidbus", "wce")
    ]
    elev_cache = (cache_dir / "elevation_cache.json") if cache_dir else None
    priority_coords = [(float(hubs[i]["lat"]), float(hubs[i]["lng"])) for i in priority_indices]
    exact_elevs = fetch_elevations(priority_coords, cache_path=elev_cache)

    exact_map = {idx: elev for idx, elev in zip(priority_indices, exact_elevs)}
    for idx, hub in enumerate(hubs):
        if idx in exact_map:
            hub["elevationM"] = exact_map[idx]
        else:
            hub["elevationM"] = interpolate_grid_elevation(
                elevation_grid,
                float(hub["lat"]),
                float(hub["lng"]),
            )

    payload_bytes = json.dumps(
        data,
        separators=(",", ":"),
        ensure_ascii=False,
    ).encode("utf-8")
    gtfs_path.write_bytes(payload_bytes)
    return payload_bytes


def upload_region_to_firestore(
    doc: dict[str, Any],
    service_account_path: Path,
) -> str:
    """Write `regions/<regionId>` to Cloud Firestore via Firebase Admin SDK."""
    import firebase_admin
    from firebase_admin import credentials, firestore

    if not service_account_path.exists():
        raise FileNotFoundError(f"Missing service account at {service_account_path}")

    if not firebase_admin._apps:
        cred = credentials.Certificate(str(service_account_path))
        firebase_admin.initialize_app(cred)

    db = firestore.client()
    region_id = doc["regionId"]
    db.collection("regions").document(region_id).set(doc)
    return f"regions/{region_id}"


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Ingest OSM municipalities, neighborhoods, landmasses, DEM & POIs."
    )
    parser.add_argument(
        "--config",
        type=Path,
        default=Path(__file__).with_name("config_lower_mainland.json"),
    )
    parser.add_argument(
        "--output",
        type=Path,
        default=Path(__file__).parent / "output" / "region_lower_mainland_bc.json",
    )
    parser.add_argument(
        "--gtfs-json",
        type=Path,
        default=Path(__file__).parent / "output" / "gtfs_normalized.json",
    )
    parser.add_argument(
        "--enrich-gtfs",
        action="store_true",
        help="Attach elevationM onto gtfs_normalized.json hubs",
    )
    parser.add_argument(
        "--upload",
        action="store_true",
        help="Upload region doc to Firestore (and enriched GTFS to Storage if --enrich-gtfs)",
    )
    parser.add_argument(
        "--service-account",
        type=Path,
        default=Path(__file__).resolve().parents[2] / "serviceAccountKey.json",
    )
    args = parser.parse_args()

    config = json.loads(args.config.read_text(encoding="utf-8"))
    cache_dir = Path(__file__).parent / ".cache"

    region_doc = build_region_document(config, cache_dir=cache_dir)
    payload_bytes = json.dumps(
        region_doc,
        separators=(",", ":"),
        ensure_ascii=False,
    ).encode("utf-8")

    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_bytes(payload_bytes)
    print(
        f"Wrote {args.output} ({len(payload_bytes) / 1024:.1f} KB) — "
        f"{region_doc['stats']}"
    )

    if args.enrich_gtfs and args.gtfs_json.exists():
        gtfs_bytes = enrich_gtfs_with_elevation(
            args.gtfs_json,
            region_doc["elevationGrid"],
            cache_dir=cache_dir,
        )
        print(
            f"Enriched {args.gtfs_json} with elevationM "
            f"({len(gtfs_bytes) / (1024 * 1024):.2f} MB)"
        )
        if args.upload:
            gs_uri = upload_gtfs_json(
                gtfs_bytes,
                config,
                args.service_account,
                configure_cors=False,
            )
            print(f"Re-uploaded enriched GTFS to {gs_uri}")

    if args.upload:
        doc_path = upload_region_to_firestore(region_doc, args.service_account)
        print(f"Uploaded Firestore document {doc_path}")


if __name__ == "__main__":
    main()
