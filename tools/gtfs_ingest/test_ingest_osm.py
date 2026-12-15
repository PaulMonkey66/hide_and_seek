"""Unit and live-output tests for OSM boundaries, landmasses, elevation, and POIs."""

from __future__ import annotations

import json
from pathlib import Path

import pytest

from dem_lookup import interpolate_grid_elevation
from ingest_osm import (
    deduplicate_pois,
    encode_firestore_rings,
    stitch_osm_ways_to_rings,
)

LIVE_REGION_PATH = (
    Path(__file__).parent / "output" / "region_lower_mainland_bc.json"
)
LIVE_GTFS_PATH = Path(__file__).parent / "output" / "gtfs_normalized.json"


def test_stitch_osm_ways_to_rings_handles_reversed_segments():
    ways = [
        [(49.0, -123.0), (49.1, -123.0)],
        [(49.1, -122.9), (49.1, -123.0)],  # reversed
        [(49.1, -122.9), (49.0, -122.9)],
        [(49.0, -123.0), (49.0, -122.9)],  # reversed
    ]
    rings = stitch_osm_ways_to_rings(ways)
    assert len(rings) == 1
    assert rings[0][0] == rings[0][-1]
    assert len(rings[0]) == 5


def test_encode_firestore_rings_has_zero_nested_arrays():
    rings = [
        [
            (49.20, -123.10),
            (49.25, -123.10),
            (49.25, -123.05),
            (49.20, -123.05),
            (49.20, -123.10),
        ]
    ]
    encoded, bbox, center = encode_firestore_rings(rings, tolerance_deg=0.0005)
    assert len(encoded) == 1
    pts = encoded[0]["pts"]
    assert all(isinstance(v, float) for v in pts)
    assert len(pts) % 2 == 0
    assert bbox is not None and center is not None


def test_interpolate_grid_elevation():
    grid = {
        "minLat": 49.0,
        "maxLat": 50.0,
        "minLng": -123.0,
        "maxLng": -122.0,
        "rows": 2,
        "cols": 2,
        "valuesM": [0.0, 100.0, 200.0, 300.0],
    }
    assert interpolate_grid_elevation(grid, 49.0, -123.0) == 0.0
    assert interpolate_grid_elevation(grid, 50.0, -122.0) == 300.0
    assert interpolate_grid_elevation(grid, 49.5, -122.5) == 150.0


def test_deduplicate_pois_collapses_nearby_matches():
    pois = [
        {
            "id": "poi_1",
            "category": "museum",
            "name": "Science World",
            "lat": 49.2734,
            "lng": -123.1038,
        },
        {
            "id": "poi_2",
            "category": "museum",
            "name": "Science World",
            "lat": 49.2735,
            "lng": -123.1039,
        },
        {
            "id": "poi_3",
            "category": "museum",
            "name": "Vancouver Art Gallery",
            "lat": 49.2829,
            "lng": -123.1205,
        },
    ]
    deduped = deduplicate_pois(pois, radius_m=150.0)
    assert len(deduped) == 2


def test_live_lower_mainland_region_output():
    if not LIVE_REGION_PATH.exists():
        pytest.skip("Run ingest_osm.py first to generate region_lower_mainland_bc.json")

    raw_bytes = LIVE_REGION_PATH.read_bytes()
    assert len(raw_bytes) < 900_000

    doc = json.loads(raw_bytes.decode("utf-8"))
    official_munis = [
        m for m in doc["municipalities"] if not m.get("isElectoralArea")
    ]
    assert len(official_munis) == 21
    for m in official_munis:
        assert len(m["rings"]) >= 1
        assert len(m["rings"][0]["pts"]) >= 6

    uel_matches = [
        m for m in doc["municipalities"] if m["id"] == "muni_university_endowment_lands"
    ]
    assert len(uel_matches) == 1
    assert uel_matches[0]["name"] == "University Endowment Lands & UBC"
    assert uel_matches[0]["bbox"]["minLng"] <= -123.2478 <= uel_matches[0]["bbox"]["maxLng"]
    assert uel_matches[0]["bbox"]["minLat"] <= 49.2669 <= uel_matches[0]["bbox"]["maxLat"]

    by_muni_name = {m["name"]: m for m in official_munis}
    assert len(by_muni_name["West Vancouver"]["rings"]) >= 2
    assert len(by_muni_name["North Vancouver"]["rings"]) >= 2
    assert len(by_muni_name["District of North Vancouver"]["rings"]) >= 3

    assert len(doc["neighborhoods"]) == 22
    for n in doc["neighborhoods"]:
        assert len(n["rings"]) >= 1

    landmass_names = {l["name"] for l in doc["landmasses"]}
    for expected in (
        "Lulu Island",
        "Sea Island",
        "Annacis Island",
        "Barnston Island",
        "Bowen Island",
        "Mainland",
    ):
        assert expected in landmass_names

    poi_names = " | ".join(p["name"] for p in doc["defaultPois"])
    assert "Vancouver International Airport" in poi_names or "YVR" in poi_names
    assert "Abbotsford International Airport" in poi_names or "YXX" in poi_names
    assert "Vancouver Aquarium" in poi_names
    assert "Playland" in poi_names or "PNE" in poi_names

    grid_vals = doc["elevationGrid"]["valuesM"]
    assert len(grid_vals) == 12 * 16
    assert max(grid_vals) > 100.0

    if LIVE_GTFS_PATH.exists():
        gtfs = json.loads(LIVE_GTFS_PATH.read_text(encoding="utf-8"))
        assert all("elevationM" in h for h in gtfs["hubs"])
