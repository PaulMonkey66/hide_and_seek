"""Unit and live-output tests for TransLink GTFS ingestion pipeline."""

from __future__ import annotations

import io
import json
import zipfile
from pathlib import Path

import pytest

from ingest_gtfs import (
    build_schedule_bundle,
    classify_route_tier,
    haversine_meters,
    normalize_stop_base_name,
    parse_gtfs_zip,
)

CONFIG_PATH = Path(__file__).with_name("config_lower_mainland.json")
LIVE_OUTPUT_PATH = Path(__file__).parent / "output" / "gtfs_normalized.json"
LIVE_SCHEDULE_PATH = Path(__file__).parent / "output" / "gtfs_schedules.json"


def _load_config() -> dict:
    return json.loads(CONFIG_PATH.read_text(encoding="utf-8"))


def _build_synthetic_gtfs_zip() -> bytes:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as zf:
        zf.writestr(
            "routes.txt",
            "\n".join(
                [
                    "route_id,route_short_name,route_long_name,route_type,route_color",
                    "30053,,Expo Line,1,0033a0",
                    "37807,R5,Hastings St,3,",
                    "6641,099,Broadway B-Line,3,",
                    "6770,WCE,West Coast Express,2,87189d",
                    "1001,14,Hastings / UBC,3,",
                    "HD,HD,HandyDART,715,",
                ]
            ),
        )
        zf.writestr(
            "stops.txt",
            "\n".join(
                [
                    "stop_id,stop_code,stop_name,stop_lat,stop_lon,location_type,parent_station",
                    "99917,,Commercial-Broadway Station,49.2625,-123.0691,1,",
                    "plat1,59917,Commercial-Broadway Station Platform 1,49.26251,-123.06911,0,99917",
                    "bay1,50001,Commercial-Broadway Station @ Bay 1,49.2626,-123.0692,0,",
                    "eb_comm,50101,Eastbound E Broadway @ Commercial Dr,49.2622,-123.0695,0,",
                    "wb_comm,50102,Westbound E Broadway @ Commercial Dr,49.2624,-123.0695,0,",
                    "far_broadway,50103,Eastbound E Broadway @ Commercial Dr,49.2640,-123.0695,0,",
                    "wce_poco,51001,Port Coquitlam Station,49.2626,-122.7745,1,",
                    "wce_plat,51002,Port Coquitlam Station Platform 1,49.26261,-122.77451,0,wce_poco",
                    "hd_stop,59999,Eastbound HandyDART Only,49.2500,-123.1000,0,",
                ]
            ),
        )
        zf.writestr(
            "trips.txt",
            "\n".join(
                [
                    "route_id,service_id,trip_id,trip_headsign,direction_id,shape_id",
                    "30053,1,t_expo,Waterfront,0,s_expo",
                    "37807,1,t_r5,SFU,0,s_r5",
                    "6641,1,t_99,UBC,0,",
                    "6770,1,t_wce,Waterfront,0,s_wce",
                    "1001,1,t_14,UBC,0,",
                    "HD,1,t_hd,Special,0,",
                ]
            ),
        )
        zf.writestr(
            "stop_times.txt",
            "\n".join(
                [
                    "trip_id,arrival_time,departure_time,stop_id,stop_sequence",
                    "t_expo,08:00:00,08:00:00,plat1,1",
                    "t_99,08:05:00,08:05:00,bay1,1",
                    "t_14,08:10:00,08:10:00,eb_comm,1",
                    "t_14,08:12:00,08:12:00,wb_comm,2",
                    "t_r5,08:15:00,08:15:00,far_broadway,1",
                    "t_wce,07:00:00,07:00:00,wce_plat,1",
                    "t_hd,09:00:00,09:00:00,hd_stop,1",
                ]
            ),
        )
        zf.writestr(
            "shapes.txt",
            "\n".join(
                [
                    "shape_id,shape_pt_lat,shape_pt_lon,shape_pt_sequence",
                    "s_expo,49.2625,-123.0691,1",
                    "s_expo,49.2859,-123.1115,2",
                    "s_wce,49.2626,-122.7745,1",
                    "s_wce,49.2859,-123.1115,2",
                ]
            ),
        )
    return buf.getvalue()


def test_classify_route_tiers():
    cfg = _load_config()
    assert classify_route_tier({"route_type": "1", "route_short_name": ""}, cfg) == "rail_ferry"
    assert classify_route_tier({"route_type": "4", "route_short_name": ""}, cfg) == "rail_ferry"
    assert classify_route_tier({"route_type": "3", "route_short_name": "R5"}, cfg) == "rapidbus"
    assert classify_route_tier({"route_type": "3", "route_short_name": "099"}, cfg) == "rapidbus"
    assert classify_route_tier({"route_type": "2", "route_short_name": "WCE"}, cfg) == "wce"
    assert classify_route_tier({"route_type": "3", "route_short_name": "14"}, cfg) == "ftn_bus"
    assert classify_route_tier({"route_type": "715", "route_short_name": "HD"}, cfg) is None


def test_stop_clustering_and_parent_attachment_synthetic():
    cfg = _load_config()
    dataset = parse_gtfs_zip(_build_synthetic_gtfs_zip(), cfg)
    hubs = {h["name"]: h for h in dataset["hubs"]}

    # HandyDART stop must be excluded.
    assert not any("HandyDART" in name for name in hubs)

    # Parent station absorbs both child platform and nearby @ Bay 1 stop + RapidBus 99.
    comm_hub = hubs["Commercial-Broadway Station"]
    assert comm_hub["primaryTier"] == "rail_ferry"
    assert comm_hub["nameLength"] == len("Commercial-Broadway Station")
    assert sorted(comm_hub["childStopIds"]) == ["bay1", "plat1"]
    assert "99" in comm_hub["routeShortNames"]

    # Eastbound + Westbound stops (~22m apart) merge, while far_broadway (~200m) stays separate.
    broadway_hubs = [h for h in dataset["hubs"] if h["name"] == "E Broadway @ Commercial Dr"]
    assert len(broadway_hubs) == 2
    merged_hub = next(h for h in broadway_hubs if len(h["childStopIds"]) == 2)
    assert sorted(merged_hub["childStopIds"]) == ["eb_comm", "wb_comm"]

    # WCE station hub + route flagged peakOnly.
    poco = hubs["Port Coquitlam Station"]
    assert poco["peakOnly"] is True
    wce_route = next(r for r in dataset["routes"] if r["shortName"] == "WCE")
    assert wce_route["tier"] == "wce"
    assert wce_route["peakOnly"] is True


def test_live_lower_mainland_gtfs_output():
    if not LIVE_OUTPUT_PATH.exists():
        pytest.skip("Run ingest_gtfs.py first to generate output/gtfs_normalized.json")

    raw_bytes = LIVE_OUTPUT_PATH.read_bytes()
    assert len(raw_bytes) < 6 * 1024 * 1024

    data = json.loads(raw_bytes.decode("utf-8"))
    hubs = data["hubs"]
    routes = data["routes"]

    rail_hubs = [h for h in hubs if h["primaryTier"] == "rail_ferry"]
    assert 50 <= len(rail_hubs) <= 65
    rail_names = {h["name"] for h in rail_hubs}
    for expected in (
        "Waterfront Station",
        "Lonsdale Quay Station",
        "Commercial-Broadway Station",
        "YVR-Airport Station",
    ):
        assert expected in rail_names

    rapid_routes = {r["shortName"] for r in routes if r["tier"] == "rapidbus"}
    assert {"R1", "R2", "R3", "R4", "R5", "R6", "99"}.issubset(rapid_routes)

    wce_routes = [r for r in routes if r["tier"] == "wce"]
    assert len(wce_routes) == 1
    assert wce_routes[0]["peakOnly"] is True

    # Zero duplicate unlinked bus hubs within 85m sharing the same canonical base name.
    bus_by_key: dict[str, list[dict]] = {}
    for h in hubs:
        assert h["nameLength"] == len(h["name"]) > 0
        assert 48.95 <= h["lat"] <= 49.6
        assert -123.6 <= h["lng"] <= -122.05
        if h["hubId"].startswith("bus_"):
            _, key = normalize_stop_base_name(h["name"])
            bus_by_key.setdefault(key, []).append(h)

    for key, group in bus_by_key.items():
        if len(group) < 2:
            continue
        for i in range(len(group)):
            for j in range(i + 1, len(group)):
                dist = haversine_meters(
                    group[i]["lat"],
                    group[i]["lng"],
                    group[j]["lat"],
                    group[j]["lng"],
                )
                assert dist > 85.0, f"Duplicate bus hubs for {key}: {dist:.1f}m apart"


def test_build_schedule_bundle_synthetic_and_live():
    cfg = _load_config()
    bundle = build_schedule_bundle(_build_synthetic_gtfs_zip(), cfg)
    assert "30053" in bundle["routeMeta"]
    assert "1001" in bundle["routeMeta"]
    assert "plat1" in bundle["stopSchedules"]
    assert bundle["stopSchedules"]["plat1"][0]["wk"] == [480]

    if not LIVE_SCHEDULE_PATH.exists():
        pytest.skip("Run ingest_gtfs.py first to generate output/gtfs_schedules.json")

    sched = json.loads(LIVE_SCHEDULE_PATH.read_text(encoding="utf-8"))
    assert len(sched["routeMeta"]) >= 200
    assert len(sched["stopSchedules"]) >= 250
