"""Open-Meteo DEM elevation batch lookup, disk caching, and bilinear grid sampler."""

from __future__ import annotations

import json
import time
from pathlib import Path
from typing import Any

import requests

OPEN_METEO_ELEVATION_URL = "https://api.open-meteo.com/v1/elevation"
_USER_AGENT = "HideAndSeekLowerMainlandIngest/0.7 (non-commercial personal project)"


def _coord_key(lat: float, lng: float) -> str:
    return f"{lat:.4f},{lng:.4f}"


def _load_cache(cache_path: Path | None) -> dict[str, float]:
    if cache_path is None or not cache_path.exists():
        return {}
    try:
        raw = json.loads(cache_path.read_text(encoding="utf-8"))
        return {str(k): float(v) for k, v in raw.items()}
    except Exception:
        return {}


def _save_cache(cache_path: Path | None, cache: dict[str, float]) -> None:
    if cache_path is None:
        return
    cache_path.parent.mkdir(parents=True, exist_ok=True)
    cache_path.write_text(json.dumps(cache), encoding="utf-8")


def fetch_elevations(
    coords: list[tuple[float, float]],
    cache_path: Path | None = None,
    batch_size: int = 100,
) -> list[float]:
    """Fetch ground elevation (meters above sea level) for a list of (lat, lng)."""
    if not coords:
        return []

    cache = _load_cache(cache_path)
    missing: list[tuple[int, float, float]] = []
    results: list[float] = [0.0] * len(coords)

    for idx, (lat, lng) in enumerate(coords):
        key = _coord_key(lat, lng)
        if key in cache:
            results[idx] = cache[key]
        else:
            missing.append((idx, lat, lng))

    if missing:
        for offset in range(0, len(missing), batch_size):
            chunk = missing[offset : offset + batch_size]
            lats = ",".join(f"{lat:.5f}" for _, lat, _ in chunk)
            lngs = ",".join(f"{lng:.5f}" for _, _, lng in chunk)
            elevations: list[float] | None = None
            for attempt in range(3):
                resp = requests.get(
                    OPEN_METEO_ELEVATION_URL,
                    params={"latitude": lats, "longitude": lngs},
                    headers={"User-Agent": _USER_AGENT},
                    timeout=25,
                )
                if resp.status_code == 429:
                    time.sleep(1.5 * (attempt + 1))
                    continue
                resp.raise_for_status()
                payload = resp.json()
                elevations = [round(float(val), 1) for val in payload["elevation"]]
                break
            if elevations is None or len(elevations) != len(chunk):
                raise RuntimeError("Failed to fetch elevation chunk from Open-Meteo")
            for (orig_idx, lat, lng), elev in zip(chunk, elevations):
                results[orig_idx] = elev
                cache[_coord_key(lat, lng)] = elev
            if offset + batch_size < len(missing):
                time.sleep(0.2)
        _save_cache(cache_path, cache)

    return results


def build_elevation_grid(
    min_lat: float,
    max_lat: float,
    min_lng: float,
    max_lng: float,
    rows: int,
    cols: int,
    cache_path: Path | None = None,
) -> dict[str, Any]:
    """Build a row-major bilinear-interpolable ground elevation grid (meters)."""
    if rows < 2 or cols < 2:
        raise ValueError("Elevation grid requires rows >= 2 and cols >= 2")

    coords: list[tuple[float, float]] = []
    lat_step = (max_lat - min_lat) / (rows - 1)
    lng_step = (max_lng - min_lng) / (cols - 1)

    for r in range(rows):
        lat = round(min_lat + r * lat_step, 5)
        for c in range(cols):
            lng = round(min_lng + c * lng_step, 5)
            coords.append((lat, lng))

    values = fetch_elevations(coords, cache_path=cache_path)
    return {
        "minLat": min_lat,
        "maxLat": max_lat,
        "minLng": min_lng,
        "maxLng": max_lng,
        "rows": rows,
        "cols": cols,
        "valuesM": values,
    }


def interpolate_grid_elevation(
    grid: dict[str, Any],
    lat: float,
    lng: float,
) -> float:
    """Bilinearly interpolate elevation (meters) from a regular grid."""
    min_lat = float(grid["minLat"])
    max_lat = float(grid["maxLat"])
    min_lng = float(grid["minLng"])
    max_lng = float(grid["maxLng"])
    rows = int(grid["rows"])
    cols = int(grid["cols"])
    values = grid["valuesM"]

    if max_lat <= min_lat or max_lng <= min_lng or rows < 2 or cols < 2:
        return 0.0

    norm_r = ((lat - min_lat) / (max_lat - min_lat)) * (rows - 1)
    norm_c = ((lng - min_lng) / (max_lng - min_lng)) * (cols - 1)
    norm_r = max(0.0, min(float(rows - 1), norm_r))
    norm_c = max(0.0, min(float(cols - 1), norm_c))

    r0 = min(int(norm_r), rows - 2)
    c0 = min(int(norm_c), cols - 2)
    r1 = r0 + 1
    c1 = c0 + 1
    dr = norm_r - r0
    dc = norm_c - c0

    v00 = float(values[r0 * cols + c0])
    v01 = float(values[r0 * cols + c1])
    v10 = float(values[r1 * cols + c0])
    v11 = float(values[r1 * cols + c1])

    top = v00 * (1.0 - dc) + v01 * dc
    bottom = v10 * (1.0 - dc) + v11 * dc
    return round(top * (1.0 - dr) + bottom * dr, 1)
