#!/usr/bin/env python3
"""Generates verified static seed JSONs and SVG vector icons from JET_LAG_HIDE_AND_SEEK_REFERENCE.md."""

from __future__ import annotations

import json
import re
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[2]
REF_MD = ROOT / "JET_LAG_HIDE_AND_SEEK_REFERENCE.md"
SEED_DIR = ROOT / "assets" / "seed"
Q_ICON_DIR = ROOT / "assets" / "icons" / "questions"
C_ICON_DIR = ROOT / "assets" / "icons" / "cards"

# Clean pure-white Jet Lag pictograms (#FFFFFF) matching Reference Images/Question Overview.png.
# Note: All numbers/letters are rendered with SVG <path> geometry (zero <text> tags).
_TERRITORY = '<path d="M5 7l4-3 5 2 3-1 1 5-3 3 1 5-5 2-4-2-2-5 1-3z" fill="none" stroke="#FFFFFF" stroke-width="1.7" stroke-linejoin="round"/>'

QUESTION_SVGS: dict[str, str] = {
    # 6 Category Headers
    "matching": '<circle cx="8" cy="8.5" r="2.6" fill="none" stroke="#FFFFFF" stroke-width="2"/><path d="M8 11.1v3.2" stroke="#FFFFFF" stroke-width="1.8" stroke-linecap="round"/><circle cx="16.5" cy="9.5" r="2.6" fill="none" stroke="#FFFFFF" stroke-width="2"/><path d="M16.5 12.1v3.2M7.5 18c2.2-2.2 6.8-2.2 9 0" fill="none" stroke="#FFFFFF" stroke-width="1.8" stroke-linecap="round"/>',
    "measuring": '<circle cx="12" cy="12" r="1.6" fill="#FFFFFF"/><path d="M12 3v4.5m0 9V21M3 12h4.5m9 0H21M9.8 5.2L12 3l2.2 2.2M9.8 18.8L12 21l2.2-2.2M5.2 9.8L3 12l2.2 2.2M18.8 9.8L21 12l-2.2 2.2" fill="none" stroke="#FFFFFF" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"/>',
    "thermometer": '<path d="M14 14.3V5a2 2 0 0 0-4 0v9.3a3.7 3.7 0 1 0 4 0z" fill="none" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/><circle cx="12" cy="16.8" r="1.6" fill="#FFFFFF"/><path d="M12 15V8.5m4-1.5h2m-2 3h1.5m-1.5 3h2" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round"/>',
    "radar": '<circle cx="12" cy="12" r="8.2" fill="none" stroke="#FFFFFF" stroke-width="1.8" stroke-dasharray="18 5"/><circle cx="12" cy="12" r="4.6" fill="none" stroke="#FFFFFF" stroke-width="1.8"/><circle cx="12" cy="12" r="1.6" fill="#FFFFFF"/><path d="M12 12l5.6-5.2" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/>',
    "tentacles": '<path d="M5 20c.5-7 3.8-13.2 9.6-15.2 2.5-.8 5 .3 4.8 2.4-.2 2-2.4 2.8-3.8 1.7-1-.8-.6-2.2.5-2.3M5 20h5.4c1.2-5 3.6-8.6 7-10.2" fill="none" stroke="#FFFFFF" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"/><circle cx="9.2" cy="17.8" r="1.1" fill="#FFFFFF"/><circle cx="10.4" cy="14.5" r="1.1" fill="#FFFFFF"/><circle cx="12.2" cy="11.6" r="1.0" fill="#FFFFFF"/><circle cx="14.5" cy="9.4" r="0.9" fill="#FFFFFF"/>',
    "photos": '<rect x="3" y="6.5" width="18" height="12.5" rx="2.2" fill="#FFFFFF"/><path d="M8 6.5L9.6 4h4.8L16 6.5" fill="#FFFFFF"/><circle cx="12" cy="12.7" r="3.5" fill="#7FB2D4"/><circle cx="12" cy="12.7" r="1.7" fill="#FFFFFF"/>',
    # Matching / Measuring / Tentacles subjects
    "airport": '<path d="M5 20v-7l-1.5-2h7L9 13v7H5zm2-9V7m-2 0h4" fill="none" stroke="#FFFFFF" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/><path d="M12.5 9.5l7.5-4.5-2 5.2 2.5 2-2 1-3.5-1.5-2.5 2V9.5z" fill="#FFFFFF"/>',
    "transit_line": '<rect x="6" y="3.5" width="12" height="13.5" rx="2.4" fill="none" stroke="#FFFFFF" stroke-width="2"/><path d="M6 10.5h12M9 17l-2 3.5M15 17l2 3.5" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/><circle cx="9.2" cy="13.8" r="1.1" fill="#FFFFFF"/><circle cx="14.8" cy="13.8" r="1.1" fill="#FFFFFF"/>',
    "high_speed_rail": '<path d="M3.5 15.5h12c3.2 0 5.5-1.6 5.5-3.3 0-1.6-2.5-3.7-6.2-4.2H5.5L3.5 15.5z" fill="none" stroke="#FFFFFF" stroke-width="2" stroke-linejoin="round"/><path d="M6 11h8m-10.5 7.5h17" stroke="#FFFFFF" stroke-width="1.8" stroke-linecap="round"/>',
    "station_name_length": '<rect x="4" y="4" width="10.5" height="12" rx="2" fill="none" stroke="#FFFFFF" stroke-width="1.8"/><path d="M4 9.5h10.5M6.8 16l-1.3 3M11.7 16l1.3 3" stroke="#FFFFFF" stroke-width="1.8" stroke-linecap="round"/><path d="M15.8 20l2.4-6.5L20.6 20m-3.9-2h3" fill="none" stroke="#FFFFFF" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>',
    "street_path": '<path d="M4 20L9 4h6l5 16H4z" fill="none" stroke="#FFFFFF" stroke-width="2" stroke-linejoin="round"/><path d="M12 6v2.5M12 11v3M12 16.5V19" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/>',
    "admin_1": _TERRITORY + '<path d="M17.5 14.5l1.5-1v6.5m-1.5 0h3" fill="none" stroke="#FFFFFF" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>',
    "admin_2": _TERRITORY + '<path d="M16.5 15a1.8 1.8 0 0 1 3.4.8c0 1.4-3.4 3.2-3.4 4.2h3.6" fill="none" stroke="#FFFFFF" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>',
    "admin_3": _TERRITORY + '<path d="M16.5 14.5a1.6 1.6 0 1 1 1.5 2.5 1.7 1.7 0 1 1-1.5 2.8" fill="none" stroke="#FFFFFF" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>',
    "admin_4": _TERRITORY + '<path d="M19.5 20v-6l-3 4h4" fill="none" stroke="#FFFFFF" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>',
    "international_border": '<path d="M4 6l5-2 6 2 5-2v14l-5 2-6-2-5 2V6z" fill="none" stroke="#FFFFFF" stroke-width="1.8" stroke-linejoin="round"/><path d="M12 4.5v15" stroke="#FFFFFF" stroke-width="2" stroke-dasharray="2.4 2.2"/>',
    "sea_level": '<path d="M3 16c2 1.6 4 1.6 6 0s4-1.6 6 0 4 1.6 6 0M3 19.5c2 1.4 4 1.4 6 0s4-1.4 6 0 4 1.4 6 0" fill="none" stroke="#FFFFFF" stroke-width="1.8" stroke-linecap="round"/><path d="M12 12V4.5m-2.5 2.5L12 4.5 14.5 7" fill="none" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>',
    "body_of_water": '<path d="M3 8c2 1.8 4 1.8 6 0s4-1.8 6 0 4 1.8 6 0M3 12.5c2 1.8 4 1.8 6 0s4-1.8 6 0 4 1.8 6 0M3 17c2 1.8 4 1.8 6 0s4-1.8 6 0 4 1.8 6 0" fill="none" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/>',
    "landmass": '<path d="M4 18.5c4.5-2.5 11.5-2.5 16 0" fill="none" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/><path d="M12 16.5c0-4 1-6.8 2.5-8.5M14.5 8c-2.5-1.5-5.2-.8-6.5 1M14.5 8c2-1.4 4.8-.8 5.8 1.2M14.5 8c-1-2.5-3.2-3.5-5-2.5M14.5 8c2.2-2.2 4.5-1.8 5.2 0" fill="none" stroke="#FFFFFF" stroke-width="1.8" stroke-linecap="round"/>',
    "mountain": '<path d="M2.5 19L9 7.5l3.5 6 3-4.5 6 10H2.5z" fill="none" stroke="#FFFFFF" stroke-width="2" stroke-linejoin="round"/><path d="M7.1 11l1.9 1.3 1.9-1.3" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>',
    "park": '<path d="M8.5 4.5L4.5 10h2.5L4.5 14.5h8L10 10h2.5L8.5 4.5zM8.5 14.5v5" fill="none" stroke="#FFFFFF" stroke-width="1.8" stroke-linejoin="round" stroke-linecap="round"/><path d="M13 15.5h7m-5.5 0l-1 4m5-4l1 4m-5.5-2h5" stroke="#FFFFFF" stroke-width="1.7" stroke-linecap="round"/>',
    "amusement_park": '<circle cx="12" cy="10.5" r="6.5" fill="none" stroke="#FFFFFF" stroke-width="1.8"/><circle cx="12" cy="10.5" r="1.4" fill="#FFFFFF"/><path d="M12 4v13M5.5 10.5h13M7.4 5.9l9.2 9.2m0-9.2l-9.2 9.2M8 19.5l4-9 4 9m-9.5 0h11" stroke="#FFFFFF" stroke-width="1.5" stroke-linecap="round"/>',
    "zoo": '<path d="M8.2 15.5c0-2.1 1.7-3.6 3.8-3.6s3.8 1.5 3.8 3.6c0 1.8-1.4 3-3.8 3s-3.8-1.2-3.8-3z" fill="#FFFFFF"/><ellipse cx="6.2" cy="10.6" rx="1.4" ry="2.1" transform="rotate(-18 6.2 10.6)" fill="#FFFFFF"/><ellipse cx="9.8" cy="7.4" rx="1.4" ry="2.2" transform="rotate(-6 9.8 7.4)" fill="#FFFFFF"/><ellipse cx="14.2" cy="7.4" rx="1.4" ry="2.2" transform="rotate(6 14.2 7.4)" fill="#FFFFFF"/><ellipse cx="17.8" cy="10.6" rx="1.4" ry="2.1" transform="rotate(18 17.8 10.6)" fill="#FFFFFF"/>',
    "aquarium": '<circle cx="12" cy="13" r="6.8" fill="none" stroke="#FFFFFF" stroke-width="2"/><path d="M7.5 7.2h9M7.2 11.5h9.6" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round"/><path d="M9.5 14.2c1.4-1.3 3.4-1.3 4.8 0l1.8-1.2v2.4l-1.8-1.2c-1.4 1.3-3.4 1.3-4.8 0z" fill="#FFFFFF"/>',
    "golf_course": '<path d="M9 17.5V4.5l7.5 3-7.5 3" fill="none" stroke="#FFFFFF" stroke-width="1.9" stroke-linejoin="round" stroke-linecap="round"/><ellipse cx="12" cy="18.5" rx="7" ry="2.2" fill="none" stroke="#FFFFFF" stroke-width="1.8"/><circle cx="9" cy="18.2" r="1.2" fill="#FFFFFF"/>',
    "museum": '<path d="M3.5 8.5L12 4l8.5 4.5H3.5zm2 2v7m4.3-7v7m4.4-7v7m4.3-7v7M3 19.5h18" fill="none" stroke="#FFFFFF" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"/>',
    "movie_theater": '<circle cx="11" cy="12" r="7" fill="none" stroke="#FFFFFF" stroke-width="2"/><circle cx="11" cy="12" r="1.5" fill="#FFFFFF"/><circle cx="11" cy="8" r="1.2" fill="#FFFFFF"/><circle cx="11" cy="16" r="1.2" fill="#FFFFFF"/><circle cx="7" cy="12" r="1.2" fill="#FFFFFF"/><circle cx="15" cy="12" r="1.2" fill="#FFFFFF"/><path d="M15.5 17.5H21" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/>',
    "hospital": '<rect x="5" y="4" width="14" height="16" rx="1.5" fill="none" stroke="#FFFFFF" stroke-width="2"/><path d="M12 7.5v5M9.5 10h5M10 20v-4h4v4" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/>',
    "library": '<path d="M3.5 6.5c2.8-.8 5.7-.3 8.5 1.3 2.8-1.6 5.7-2.1 8.5-1.3v11.8c-2.8-.8-5.7-.3-8.5 1.2-2.8-1.5-5.7-2-8.5-1.2V6.5zM12 7.8v11.7" fill="none" stroke="#FFFFFF" stroke-width="1.9" stroke-linejoin="round"/>',
    "consulate": '<rect x="4" y="4" width="10" height="10" rx="1.5" fill="none" stroke="#FFFFFF" stroke-width="1.8"/><rect x="10" y="10" width="10" height="10" rx="1.5" fill="none" stroke="#FFFFFF" stroke-width="1.8"/><path d="M6.5 7.5h5M9 6v1.5M7 11l4-3.5m-4 0l4 3.5M13.2 17.5l1.8-4.5 1.8 4.5m-2.9-1.4h2.2" fill="none" stroke="#FFFFFF" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/>',
    "metro_tunnel": '<path d="M4.5 19.5V11a7.5 7.5 0 0 1 15 0v8.5" fill="none" stroke="#FFFFFF" stroke-width="1.9" stroke-linecap="round"/><rect x="8" y="9" width="8" height="8" rx="1.8" fill="none" stroke="#FFFFFF" stroke-width="1.7"/><path d="M8 13h8" stroke="#FFFFFF" stroke-width="1.6"/>',
    # Photos (18 dedicated subjects)
    "photo_building_station": '<rect x="3.5" y="4" width="17" height="16" rx="1.5" fill="none" stroke="#FFFFFF" stroke-width="1.9"/><rect x="7" y="8" width="10" height="12" fill="none" stroke="#FFFFFF" stroke-width="1.7"/><path d="M10 11h1.5m2.5 0H15m-5 3h1.5m2.5 0H15" stroke="#FFFFFF" stroke-width="1.7" stroke-linecap="round"/>',
    "photo_widest_street": '<rect x="3.5" y="4" width="17" height="16" rx="1.5" fill="none" stroke="#FFFFFF" stroke-width="1.9"/><path d="M6 19L10 6m8 13L14 6m-2 2.5v2m0 3.5v3" stroke="#FFFFFF" stroke-width="1.8" stroke-linecap="round"/>',
    "photo_tree": '<rect x="3.5" y="4" width="17" height="16" rx="1.5" fill="none" stroke="#FFFFFF" stroke-width="1.9"/><path d="M12 6.5L7.5 13h3l-2 3h7l-2-3h3L12 6.5zm0 9.5v2.5" fill="none" stroke="#FFFFFF" stroke-width="1.7" stroke-linejoin="round" stroke-linecap="round"/>',
    "photo_tallest_structure": '<rect x="3.5" y="4" width="17" height="16" rx="1.5" fill="none" stroke="#FFFFFF" stroke-width="1.9"/><path d="M12 6v2m-2.5 11V10l2.5-2 2.5 2v9m-7 0v-4.5h2.5m5 0h2.5V19" fill="none" stroke="#FFFFFF" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/>',
    "photo_selfie": '<rect x="3.5" y="4" width="17" height="16" rx="1.5" fill="none" stroke="#FFFFFF" stroke-width="1.9"/><circle cx="12" cy="10" r="2.6" fill="none" stroke="#FFFFFF" stroke-width="1.8"/><path d="M7.5 19a4.5 4.5 0 0 1 9 0" fill="none" stroke="#FFFFFF" stroke-width="1.8" stroke-linecap="round"/>',
    "photo_sky": '<rect x="3.5" y="4" width="17" height="16" rx="1.5" fill="none" stroke="#FFFFFF" stroke-width="1.9"/><path d="M8 14.5a3 3 0 0 1 .6-5.9 3.6 3.6 0 0 1 6.9.7 2.5 2.5 0 0 1 .5 5.2H8z" fill="none" stroke="#FFFFFF" stroke-width="1.7" stroke-linejoin="round"/>',
    "photo_tallest_building": '<rect x="3.5" y="4" width="17" height="16" rx="1.5" fill="none" stroke="#FFFFFF" stroke-width="1.9"/><path d="M9 19V7.5l3-2 3 2V19M11 10h2m-2 3h2m-2 3h2" fill="none" stroke="#FFFFFF" stroke-width="1.7" stroke-linecap="round"/>',
    "photo_trace_street": '<rect x="3.5" y="4" width="17" height="16" rx="1.5" fill="none" stroke="#FFFFFF" stroke-width="1.9"/><path d="M6.5 16.5L10 9l4 5 3.5-6.5" fill="none" stroke="#FFFFFF" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"/>',
    "photo_two_buildings": '<rect x="3.5" y="4" width="17" height="16" rx="1.5" fill="none" stroke="#FFFFFF" stroke-width="1.9"/><rect x="6" y="9" width="5" height="10" fill="none" stroke="#FFFFFF" stroke-width="1.7"/><rect x="13" y="7" width="5" height="12" fill="none" stroke="#FFFFFF" stroke-width="1.7"/>',
    "photo_restaurant": '<rect x="3.5" y="4" width="17" height="16" rx="1.5" fill="none" stroke="#FFFFFF" stroke-width="1.9"/><path d="M8.5 7v4.5a1.5 1.5 0 0 0 3 0V7m-1.5 0v10.5M15.5 7v10.5m0-10.5c1.5 0 2 2 2 4h-2" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round"/>',
    "photo_park": '<rect x="3.5" y="4" width="17" height="16" rx="1.5" fill="none" stroke="#FFFFFF" stroke-width="1.9"/><path d="M9 7.5L6.5 12h5L9 7.5zm0 4.5v5.5M14 14h4.5m-4.5 3.5h4.5" fill="none" stroke="#FFFFFF" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/>',
    "photo_grocery": '<rect x="3.5" y="4" width="17" height="16" rx="1.5" fill="none" stroke="#FFFFFF" stroke-width="1.9"/><path d="M6.5 8h2l1.2 6h5.8l1-4H9" fill="none" stroke="#FFFFFF" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/><circle cx="10.2" cy="16.8" r="1" fill="#FFFFFF"/><circle cx="15.2" cy="16.8" r="1" fill="#FFFFFF"/>',
    "photo_worship": '<rect x="3.5" y="4" width="17" height="16" rx="1.5" fill="none" stroke="#FFFFFF" stroke-width="1.9"/><path d="M12 6.5v2.8M10.6 7.8h2.8M8 19v-6.5L12 9.5l4 3V19" fill="none" stroke="#FFFFFF" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/>',
    "photo_platform": '<rect x="3.5" y="4" width="17" height="16" rx="1.5" fill="none" stroke="#FFFFFF" stroke-width="1.9"/><rect x="7.5" y="7" width="9" height="7.5" rx="1.2" fill="none" stroke="#FFFFFF" stroke-width="1.7"/><path d="M6 17.5h12" stroke="#FFFFFF" stroke-width="1.9" stroke-linecap="round"/>',
    "photo_traced_km": '<rect x="3.5" y="4" width="17" height="16" rx="1.5" fill="none" stroke="#FFFFFF" stroke-width="1.9"/><circle cx="13" cy="8" r="1.4" fill="#FFFFFF"/><path d="M11 11.5l2-.5 1.8 1.8M12 11l-1 4-2.5 2M12.5 14l2.5 3" fill="none" stroke="#FFFFFF" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/>',
    "photo_mountain": '<rect x="3.5" y="4" width="17" height="16" rx="1.5" fill="none" stroke="#FFFFFF" stroke-width="1.9"/><path d="M5.5 18L10 10l2.5 4 2-3 4 7H5.5z" fill="none" stroke="#FFFFFF" stroke-width="1.7" stroke-linejoin="round"/>',
    "photo_water": '<rect x="3.5" y="4" width="17" height="16" rx="1.5" fill="none" stroke="#FFFFFF" stroke-width="1.9"/><path d="M6 11c1.5 1.2 3 1.2 4.5 0s3-1.2 4.5 0 2.5 1 3 0M6 15c1.5 1.2 3 1.2 4.5 0s3-1.2 4.5 0 2.5 1 3 0" fill="none" stroke="#FFFFFF" stroke-width="1.7" stroke-linecap="round"/>',
    "photo_five_buildings": '<rect x="3.5" y="4" width="17" height="16" rx="1.5" fill="none" stroke="#FFFFFF" stroke-width="1.9"/><path d="M6 19v-7h2v7m2 0V9h2.2v10m2.3 0v-8.5H17V19" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linejoin="round"/>',
}

# Bold Midnight Navy (#1E2B3A) hexagonal line-art icons matching Hand.png & Card Selection.png.
HEX_FRAME = '<polygon points="12,2 20.5,7 20.5,17 12,22 3.5,17 3.5,7" fill="none" stroke="#1E2B3A" stroke-width="1.8" stroke-linejoin="round"/>'
CARD_SVGS: dict[str, str] = {
    "time_bonus": HEX_FRAME + '<circle cx="12" cy="12" r="5" fill="none" stroke="#1E2B3A" stroke-width="1.8"/><path d="M12 9v3.2l2.4 1.4" fill="none" stroke="#1E2B3A" stroke-width="1.8" stroke-linecap="round"/>',
    "time_bonus_percent": HEX_FRAME + '<circle cx="9.2" cy="9.5" r="1.4" fill="none" stroke="#1E2B3A" stroke-width="1.7"/><circle cx="14.8" cy="14.5" r="1.4" fill="none" stroke="#1E2B3A" stroke-width="1.7"/><path d="M15 9l-6 6" stroke="#1E2B3A" stroke-width="1.8" stroke-linecap="round"/>',
    "veto": HEX_FRAME + '<rect x="9" y="7.5" width="6" height="9" rx="1" fill="none" stroke="#1E2B3A" stroke-width="1.7"/><path d="M8 15.5l8-7" stroke="#1E2B3A" stroke-width="1.9" stroke-linecap="round"/>',
    "randomize": HEX_FRAME + '<rect x="8" y="8" width="8" height="8" rx="1.5" fill="none" stroke="#1E2B3A" stroke-width="1.7"/><circle cx="10.2" cy="10.2" r="0.9" fill="#1E2B3A"/><circle cx="13.8" cy="13.8" r="0.9" fill="#1E2B3A"/><circle cx="12" cy="12" r="0.9" fill="#1E2B3A"/>',
    "duplicate": HEX_FRAME + '<rect x="7.5" y="9" width="6" height="7.5" rx="1" fill="none" stroke="#1E2B3A" stroke-width="1.6"/><rect x="10.5" y="7" width="6" height="7.5" rx="1" fill="#FFFFFF" stroke="#1E2B3A" stroke-width="1.6"/>',
    "move": HEX_FRAME + '<path d="M7.5 12h9m-3-3l3 3-3 3" fill="none" stroke="#1E2B3A" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"/>',
    "discard_draw": HEX_FRAME + '<rect x="8.5" y="8.5" width="7" height="8" rx="1" fill="none" stroke="#1E2B3A" stroke-width="1.6"/><path d="M10.5 6.5l1.5-1.5 1.5 1.5M12 5v4" fill="none" stroke="#1E2B3A" stroke-width="1.6" stroke-linecap="round"/>',
    "expand_hand": HEX_FRAME + '<path d="M8 12h8M12 8v8" stroke="#1E2B3A" stroke-width="2.1" stroke-linecap="round"/>',
    "time_trap": HEX_FRAME + '<circle cx="12" cy="12.5" r="4.3" fill="none" stroke="#1E2B3A" stroke-width="1.7"/><path d="M12 10v2.5l1.6 1M9.5 6.5h5" fill="none" stroke="#1E2B3A" stroke-width="1.7" stroke-linecap="round"/>',
    "discard_me": HEX_FRAME + '<path d="M8 8l8 8m0-8l-8 8" stroke="#1E2B3A" stroke-width="1.9" stroke-linecap="round"/>',
    "nothing": HEX_FRAME + '<circle cx="12" cy="12" r="4.5" fill="none" stroke="#1E2B3A" stroke-width="1.7"/><path d="M9.5 12h5" stroke="#1E2B3A" stroke-width="1.7" stroke-linecap="round"/>',
    "curse_skull": HEX_FRAME + '<circle cx="12" cy="11" r="4.2" fill="none" stroke="#1E2B3A" stroke-width="1.7"/><circle cx="10.4" cy="10.5" r="0.9" fill="#1E2B3A"/><circle cx="13.6" cy="10.5" r="0.9" fill="#1E2B3A"/><path d="M10.2 15v2m1.8-2v2m1.8-2v2" stroke="#1E2B3A" stroke-width="1.5" stroke-linecap="round"/>',
}


def write_svgs() -> None:
    Q_ICON_DIR.mkdir(parents=True, exist_ok=True)
    C_ICON_DIR.mkdir(parents=True, exist_ok=True)
    for stale in Q_ICON_DIR.glob("*.svg"):
        stale.unlink()
    for name, body in QUESTION_SVGS.items():
        assert "<text" not in body.lower(), f"<text> tag not allowed in SVG {name}"
        svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">{body}</svg>\n'
        (Q_ICON_DIR / f"{name}.svg").write_text(svg, encoding="utf-8")
    for name, body in CARD_SVGS.items():
        assert "<text" not in body.lower(), f"<text> tag not allowed in SVG {name}"
        svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">{body}</svg>\n'
        (C_ICON_DIR / f"{name}.svg").write_text(svg, encoding="utf-8")


def slugify(text: str) -> str:
    cleaned = re.sub(r"[^a-z0-9]+", "_", text.lower()).strip("_")
    return cleaned


def strip_md_bold(text: str) -> str:
    return text.replace("**", "").strip()


def infer_question_icon(category: str, subject: str) -> str:
    s = subject.lower().strip()
    if category == "thermometer":
        return "assets/icons/questions/thermometer.svg"
    if category == "radar":
        return "assets/icons/questions/radar.svg"
    if category == "tentacles":
        if "metro" in s:
            return "assets/icons/questions/metro_tunnel.svg"
        if "zoo" in s:
            return "assets/icons/questions/zoo.svg"
        if "aquarium" in s:
            return "assets/icons/questions/aquarium.svg"
        if "amusement" in s:
            return "assets/icons/questions/amusement_park.svg"
        if "museum" in s:
            return "assets/icons/questions/museum.svg"
        if "library" in s or "libraries" in s:
            return "assets/icons/questions/library.svg"
        if "movie" in s:
            return "assets/icons/questions/movie_theater.svg"
        if "hospital" in s:
            return "assets/icons/questions/hospital.svg"
        return "assets/icons/questions/tentacles.svg"
    if category == "photos":
        if "tallest building" in s:
            return "assets/icons/questions/photo_tallest_building.svg"
        if "any building" in s:
            return "assets/icons/questions/photo_building_station.svg"
        if "widest street" in s:
            return "assets/icons/questions/photo_widest_street.svg"
        if "a tree" in s:
            return "assets/icons/questions/photo_tree.svg"
        if "tallest structure" in s:
            return "assets/icons/questions/photo_tallest_structure.svg"
        if s == "you":
            return "assets/icons/questions/photo_selfie.svg"
        if "sky" in s:
            return "assets/icons/questions/photo_sky.svg"
        if "trace nearest" in s:
            return "assets/icons/questions/photo_trace_street.svg"
        if "two buildings" in s:
            return "assets/icons/questions/photo_two_buildings.svg"
        if "restaurant" in s:
            return "assets/icons/questions/photo_restaurant.svg"
        if "park" in s:
            return "assets/icons/questions/photo_park.svg"
        if "grocery" in s:
            return "assets/icons/questions/photo_grocery.svg"
        if "worship" in s:
            return "assets/icons/questions/photo_worship.svg"
        if "platform" in s:
            return "assets/icons/questions/photo_platform.svg"
        if "streets traced" in s:
            return "assets/icons/questions/photo_traced_km.svg"
        if "mountain" in s:
            return "assets/icons/questions/photo_mountain.svg"
        if "water" in s:
            return "assets/icons/questions/photo_water.svg"
        if "five buildings" in s:
            return "assets/icons/questions/photo_five_buildings.svg"
        return "assets/icons/questions/photos.svg"

    # Matching & Measuring subject-exact pictograms
    if "airport" in s:
        return "assets/icons/questions/airport.svg"
    if "high-speed" in s:
        return "assets/icons/questions/high_speed_rail.svg"
    if "station's name" in s:
        return "assets/icons/questions/station_name_length.svg"
    if "transit line" in s or "rail station" in s:
        return "assets/icons/questions/transit_line.svg"
    if "street or path" in s:
        return "assets/icons/questions/street_path.svg"
    if "1st admin" in s:
        return "assets/icons/questions/admin_1.svg"
    if "2nd admin" in s:
        return "assets/icons/questions/admin_2.svg"
    if "3rd admin" in s:
        return "assets/icons/questions/admin_3.svg"
    if "4th admin" in s:
        return "assets/icons/questions/admin_4.svg"
    if "international border" in s:
        return "assets/icons/questions/international_border.svg"
    if "sea level" in s:
        return "assets/icons/questions/sea_level.svg"
    if "body of water" in s:
        return "assets/icons/questions/body_of_water.svg"
    if "coastline" in s or "landmass" in s:
        return "assets/icons/questions/landmass.svg"
    if "mountain" in s:
        return "assets/icons/questions/mountain.svg"
    if "amusement" in s:
        return "assets/icons/questions/amusement_park.svg"
    if "park" in s:
        return "assets/icons/questions/park.svg"
    if "zoo" in s:
        return "assets/icons/questions/zoo.svg"
    if "aquarium" in s:
        return "assets/icons/questions/aquarium.svg"
    if "golf" in s:
        return "assets/icons/questions/golf_course.svg"
    if "museum" in s:
        return "assets/icons/questions/museum.svg"
    if "movie" in s:
        return "assets/icons/questions/movie_theater.svg"
    if "hospital" in s:
        return "assets/icons/questions/hospital.svg"
    if "library" in s:
        return "assets/icons/questions/library.svg"
    if "consulate" in s:
        return "assets/icons/questions/consulate.svg"
    return "assets/icons/questions/matching.svg"


def parse_questions(md_text: str) -> tuple[list[dict[str, Any]], list[dict[str, Any]]]:
    questions: list[dict[str, Any]] = []
    optional_questions: list[dict[str, Any]] = []

    def section_slice(start_marker: str, end_marker: str) -> list[str]:
        start = md_text.index(start_marker)
        end = md_text.index(end_marker, start)
        return md_text[start:end].splitlines()

    # 1. Matching (20)
    for line in section_slice("### Category 1: Matching", "### Category 2: Measuring"):
        if not line.startswith("| **"):
            continue
        cols = [c.strip() for c in line.strip("|").split("|")]
        if len(cols) != 3 or cols[0] == "Subcategory":
            continue
        subcat = strip_md_bold(cols[0])
        subj_raw = strip_md_bold(cols[1])
        m = re.match(r"^(\d+)\.\s*(.+)$", subj_raw)
        assert m, f"Unexpected Matching row: {line}"
        idx = int(m.group(1))
        title = m.group(2).strip()
        questions.append({
            "id": f"matching_{idx:02d}_{slugify(title)}",
            "category": "matching",
            "subcategory": subcat,
            "indexInCategory": idx,
            "title": title,
            "promptTemplate": f"Is your nearest {title.lower()} the same as my nearest {title.lower()}?",
            "validAnswers": ["Yes", "No", "Null"],
            "rewardDraw": 3,
            "rewardKeep": 1,
            "timeLimitMinByScale": {"small": 5, "medium": 5, "large": 5},
            "availableScales": ["small", "medium", "large"],
            "distanceMetric": None,
            "distanceImperial": None,
            "clarifications": cols[2],
            "iconAsset": infer_question_icon("matching", title),
        })

    # 2. Measuring (20 official + 1 optional Sheet 1 row)
    for line in section_slice("### Category 2: Measuring", "### Category 3: Thermometer"):
        if not line.startswith("| **"):
            continue
        cols = [c.strip() for c in line.strip("|").split("|")]
        if len(cols) != 3 or cols[0] == "Subcategory":
            continue
        subcat = strip_md_bold(cols[0])
        subj_cell = cols[1]
        if "*(Sheet 1)*" in subj_cell:
            title = strip_md_bold(subj_cell.replace("*(Sheet 1)*", ""))
            optional_questions.append({
                "id": f"measuring_opt_{slugify(title)}",
                "category": "measuring",
                "subcategory": subcat,
                "indexInCategory": 21,
                "title": title,
                "promptTemplate": f"Compared to me, are you closer to or further from {title.lower()}?",
                "validAnswers": ["Closer", "Further", "Null"],
                "rewardDraw": 3,
                "rewardKeep": 1,
                "timeLimitMinByScale": {"small": 5, "medium": 5, "large": 5},
                "availableScales": ["small", "medium", "large"],
                "distanceMetric": None,
                "distanceImperial": None,
                "clarifications": cols[2],
                "iconAsset": infer_question_icon("measuring", title),
                "isOptional": True,
            })
            continue
        subj_raw = strip_md_bold(subj_cell)
        m = re.match(r"^(\d+)\.\s*(.+)$", subj_raw)
        assert m, f"Unexpected Measuring row: {line}"
        idx = int(m.group(1))
        title = m.group(2).strip()
        questions.append({
            "id": f"measuring_{idx:02d}_{slugify(title)}",
            "category": "measuring",
            "subcategory": subcat,
            "indexInCategory": idx,
            "title": title,
            "promptTemplate": f"Compared to me, are you closer to or further from {title.lower()}?",
            "validAnswers": ["Closer", "Further", "Null"],
            "rewardDraw": 3,
            "rewardKeep": 1,
            "timeLimitMinByScale": {"small": 5, "medium": 5, "large": 5},
            "availableScales": ["small", "medium", "large"],
            "distanceMetric": None,
            "distanceImperial": None,
            "clarifications": cols[2],
            "iconAsset": infer_question_icon("measuring", title),
        })

    # 3. Thermometer (4)
    thermo_idx = 0
    for line in section_slice("### Category 3: Thermometer", "### Category 4: Radar"):
        if not line.startswith("| **"):
            continue
        cols = [c.strip() for c in line.strip("|").split("|")]
        if len(cols) != 3 or cols[0] == "Scale Availability":
            continue
        thermo_idx += 1
        avail_raw = strip_md_bold(cols[0])
        imp = strip_md_bold(cols[1])
        met = strip_md_bold(cols[2])
        if "All Games" in avail_raw:
            scales = ["small", "medium", "large"]
        elif "Medium & Large" in avail_raw:
            scales = ["medium", "large"]
        else:
            scales = ["large"]
        questions.append({
            "id": f"thermometer_{thermo_idx:02d}_{slugify(met)}",
            "category": "thermometer",
            "subcategory": "Distance Travelled",
            "indexInCategory": thermo_idx,
            "title": f"{met} / {imp}",
            "promptTemplate": f"I just traveled (at least) {met}. Am I hotter or colder?",
            "validAnswers": ["Hotter", "Colder"],
            "rewardDraw": 2,
            "rewardKeep": 1,
            "timeLimitMinByScale": {"small": 5, "medium": 5, "large": 5},
            "availableScales": scales,
            "distanceMetric": met,
            "distanceImperial": imp,
            "clarifications": "Seekers send a start pin, travel at least the straight-line distance, and send an end pin. Hider compares straight-line distances to their exact current position.",
            "iconAsset": infer_question_icon("thermometer", met),
        })

    # 4. Radar (10)
    for line in section_slice("### Category 4: Radar", "### Category 5: Tentacles"):
        if not line.startswith("| ") or line.startswith("| #") or line.startswith("| :---"):
            continue
        cols = [c.strip() for c in line.strip("|").split("|")]
        if len(cols) != 4 or not cols[0].isdigit():
            continue
        idx = int(cols[0])
        imp = strip_md_bold(cols[1])
        met = strip_md_bold(cols[2])
        notes = cols[3].strip()
        is_custom = "choose" in met.lower()
        title = "Custom Distance" if is_custom else f"{met} / {imp}"
        prompt = "Are you within [Choose Distance] of me?" if is_custom else f"Are you within {met} of me?"
        questions.append({
            "id": f"radar_{idx:02d}_{slugify(met)}",
            "category": "radar",
            "subcategory": "Custom" if is_custom else "Radius",
            "indexInCategory": idx,
            "title": title,
            "promptTemplate": prompt,
            "validAnswers": ["Yes", "No"],
            "rewardDraw": 2,
            "rewardKeep": 1,
            "timeLimitMinByScale": {"small": 5, "medium": 5, "large": 5},
            "availableScales": ["small", "medium", "large"],
            "distanceMetric": met,
            "distanceImperial": imp,
            "clarifications": f"Checks the Hider's exact current location, not their Hiding Zone circle. ({notes})",
            "iconAsset": infer_question_icon("radar", met),
        })

    # 5. Tentacles (8)
    tent_idx = 0
    for line in section_slice("### Category 5: Tentacles", "### Category 6: Photos"):
        if not line.startswith("| **"):
            continue
        cols = [c.strip() for c in line.strip("|").split("|")]
        if len(cols) != 4 or cols[0] == "Scale Availability":
            continue
        tent_idx += 1
        avail_raw = strip_md_bold(cols[0])
        subj_raw = strip_md_bold(cols[1])
        m = re.match(r"^(\d+)\.\s*(.+)$", subj_raw)
        assert m, f"Unexpected Tentacles row: {line}"
        title = m.group(2).strip()
        reach_parts = [strip_md_bold(p) for p in cols[2].split("/")]
        imp = reach_parts[0]
        met = reach_parts[1]
        scales = ["medium", "large"] if "Medium & Large" in avail_raw else ["large"]
        questions.append({
            "id": f"tentacles_{tent_idx:02d}_{slugify(title)}",
            "category": "tentacles",
            "subcategory": f"{met} Reach",
            "indexInCategory": tent_idx,
            "title": title,
            "promptTemplate": f"Within {met} of me, which {title.lower()} are you nearest to? (You must also be within {met}.)",
            "validAnswers": ["Closest Place Name", "Not within reach"],
            "rewardDraw": 4,
            "rewardKeep": 2,
            "timeLimitMinByScale": {"small": 5, "medium": 5, "large": 5},
            "availableScales": scales,
            "distanceMetric": met,
            "distanceImperial": imp,
            "clarifications": f"Disabled in Small games. {cols[3]}",
            "iconAsset": infer_question_icon("tentacles", title),
        })

    # 6. Photos (18)
    for line in section_slice("### Category 6: Photos", "## 7. The Hider Deck"):
        if not line.startswith("| **"):
            continue
        cols = [c.strip() for c in line.strip("|").split("|")]
        if len(cols) != 4 or cols[0] == "Scale":
            continue
        avail_raw = strip_md_bold(cols[0])
        idx = int(cols[1])
        title = strip_md_bold(cols[2])
        if avail_raw == "All":
            scales = ["small", "medium", "large"]
        elif "Med" in avail_raw:
            scales = ["medium", "large"]
        else:
            scales = ["large"]
        questions.append({
            "id": f"photos_{idx:02d}_{slugify(title)}",
            "category": "photos",
            "subcategory": f"{avail_raw} Scale",
            "indexInCategory": idx,
            "title": title,
            "promptTemplate": f"Send me a photo of: {title}.",
            "validAnswers": ["Photo", "I cannot answer the question"],
            "rewardDraw": 1,
            "rewardKeep": 1,
            "timeLimitMinByScale": {"small": 10, "medium": 10, "large": 20},
            "availableScales": scales,
            "distanceMetric": None,
            "distanceImperial": None,
            "clarifications": cols[3],
            "iconAsset": infer_question_icon("photos", title),
        })

    return questions, optional_questions


def parse_cards(md_text: str) -> tuple[list[dict[str, Any]], str]:
    cards: list[dict[str, Any]] = []

    # 1. Time Bonuses (8 tiers = 67 copies: 55 Base + 12 Exp 1)
    time_bonus_defs = [
        ("tb_red_fixed", "Red", "Red — 2m / 3m / 5m", "base", 25, False, {"small": 2, "medium": 3, "large": 5}, "Adds fixed bonus minutes to your final hiding score if still held in hand at round end."),
        ("tb_orange_fixed", "Orange", "Orange — 4m / 6m / 10m", "base", 15, False, {"small": 4, "medium": 6, "large": 10}, "Adds fixed bonus minutes to your final hiding score if still held in hand at round end."),
        ("tb_yellow_fixed", "Yellow", "Yellow — 6m / 9m / 15m", "base", 10, False, {"small": 6, "medium": 9, "large": 15}, "Adds fixed bonus minutes to your final hiding score if still held in hand at round end."),
        ("tb_green_fixed", "Green", "Green — 8m / 12m / 20m", "base", 3, False, {"small": 8, "medium": 12, "large": 20}, "Adds fixed bonus minutes to your final hiding score if still held in hand at round end."),
        ("tb_blue_fixed", "Blue", "Blue — 12m / 18m / 30m", "base", 2, False, {"small": 12, "medium": 18, "large": 30}, "Adds fixed bonus minutes to your final hiding score if still held in hand at round end."),
        ("tb_black_fixed", "Black", "Black — 20m / 36m / 60m", "expansion1", 4, False, {"small": 20, "medium": 36, "large": 60}, "Expansion Pack Vol. 1 fixed-minute bonus card. Scores if still held in hand when the round ends."),
        ("tb_red_pct5", "Red", "+5% Time Bonus", "expansion1", 4, True, {"small": 5, "medium": 5, "large": 5}, "Adds 5% of your base hiding clock time (excluding all other bonuses). Percentage bonuses do not compound."),
        ("tb_orange_pct10", "Orange", "+10% Time Bonus", "expansion1", 4, True, {"small": 10, "medium": 10, "large": 10}, "Adds 10% of your base hiding clock time (excluding all other bonuses). Percentage bonuses do not compound."),
    ]
    for cid, tier, title, card_set, qty, is_pct, bonus_map, effect in time_bonus_defs:
        cards.append({
            "id": cid,
            "type": "time_bonus",
            "title": title,
            "set": card_set,
            "qty": qty,
            "colorTier": tier.lower(),
            "isPercentage": is_pct,
            "bonusByScale": bonus_map,
            "effect": effect,
            "castingCost": None,
            "notes": "Cannot be played on its own; only discarded in full (whole cards) to pay curse costs. Scores only if held at round end.",
            "countsAsOfficialPowerUp": False,
            "hasLyricsAppendix": False,
            "iconAsset": "assets/icons/cards/time_bonus_percent.svg" if is_pct else "assets/icons/cards/time_bonus.svg",
        })

    # 2. Power-Ups (12 types = 39 copies: 21 Base + 18 Exp 1)
    powerup_icon_map = {
        "Veto": "assets/icons/cards/veto.svg",
        "Randomize": "assets/icons/cards/randomize.svg",
        "Duplicate": "assets/icons/cards/duplicate.svg",
        "Move": "assets/icons/cards/move.svg",
        "Discard 1, Draw 2": "assets/icons/cards/discard_draw.svg",
        "Discard 2, Draw 3": "assets/icons/cards/discard_draw.svg",
        "Discard 3, Draw 4": "assets/icons/cards/discard_draw.svg",
        "Draw 1, Expand 1": "assets/icons/cards/expand_hand.svg",
        "Draw 2, Expand 2": "assets/icons/cards/expand_hand.svg",
        "Time Trap": "assets/icons/cards/time_trap.svg",
        "Discard Me": "assets/icons/cards/discard_me.svg",
        "Nothing": "assets/icons/cards/nothing.svg",
    }
    official_powerups = {
        "Veto",
        "Randomize",
        "Duplicate",
        "Discard 1, Draw 2",
        "Discard 2, Draw 3",
        "Discard 3, Draw 4",
        "Draw 1, Expand 1",
        "Draw 2, Expand 2",
    }
    p_start = md_text.index("### 7.4 Power-Ups")
    p_end = md_text.index("## 8. Complete Curse Compendium", p_start)
    for line in md_text[p_start:p_end].splitlines():
        if not line.startswith("| **"):
            continue
        cols = [c.strip() for c in line.strip("|").split("|")]
        if len(cols) != 4 or cols[0] == "Card":
            continue
        title = strip_md_bold(cols[0])
        card_set = "base" if cols[1] == "Base" else "expansion1"
        qty = int(cols[2])
        effect = cols[3]
        bonus_by_scale = {"small": 10, "medium": 20, "large": 60} if title == "Move" else None
        extra_note = None
        if title == "Move":
            extra_note = "App configurable default relocation window: [S: 10 | M: 20 | L: 60] minutes."
        elif title == "Time Trap":
            extra_note = "App configurable default award: +10 minutes per hour untriggered when Seekers pass through."
        elif title == "Nothing":
            extra_note = "Counts toward max hand size and acts as valid discard fodder for generic discard costs."
        cards.append({
            "id": f"pu_{slugify(title)}",
            "type": "power_up",
            "title": title,
            "set": card_set,
            "qty": qty,
            "colorTier": None,
            "isPercentage": False,
            "bonusByScale": bonus_by_scale,
            "effect": effect,
            "castingCost": None,
            "notes": extra_note,
            "countsAsOfficialPowerUp": title in official_powerups,
            "hasLyricsAppendix": False,
            "iconAsset": powerup_icon_map[title],
        })

    # 3. Curses (74 unique = 24 Base + 50 Exp 1)
    c_start = md_text.index("### 8.2 Alphabetical Compendium of All 74 Curses")
    c_end = md_text.index("### 8.3 Appendix:", c_start)
    curse_block = md_text[c_start:c_end]
    curse_headers = list(re.finditer(r"^####\s+(\d+)\.\s+(.+?)\s+`\[(Base Game|Expansion 1)\]`$", curse_block, re.MULTILINE))
    for i, match in enumerate(curse_headers):
        num = int(match.group(1))
        title = match.group(2).strip()
        card_set = "base" if match.group(3) == "Base Game" else "expansion1"
        body_start = match.end()
        body_end = curse_headers[i + 1].start() if i + 1 < len(curse_headers) else len(curse_block)
        body = curse_block[body_start:body_end]

        eff_m = re.search(r"^\*\s+\*\*Effect:\*\*\s+(.+)$", body, re.MULTILINE)
        cost_m = re.search(r"^\*\s+\*\*Casting Cost:\*\*\s+(.+)$", body, re.MULTILINE)
        note_m = re.search(r"^\*\s+\*\*Rulebook Notes:\*\*\s+(.+)$", body, re.MULTILINE)
        assert eff_m and cost_m and note_m, f"Missing fields on curse #{num}: {title}"
        notes = note_m.group(1).strip()
        if notes in ("—", "-", ""):
            notes = None

        cards.append({
            "id": f"curse_{num:02d}_{slugify(title)}",
            "type": "curse",
            "title": title,
            "number": num,
            "set": card_set,
            "qty": 1,
            "colorTier": None,
            "isPercentage": False,
            "bonusByScale": None,
            "effect": eff_m.group(1).strip(),
            "castingCost": cost_m.group(1).strip(),
            "notes": notes,
            "countsAsOfficialPowerUp": False,
            "hasLyricsAppendix": "Okaihau Express" in title,
            "iconAsset": "assets/icons/cards/curse_skull.svg",
        })

    # 4. Okaihau Express lyrics appendix
    l_start = md_text.index("### 8.3 Appendix: Official Lyrics of *Okaihau Express* by Peter Cape")
    l_end = md_text.index("## 9. Experimental Game Designs", l_start)
    lyric_lines = [
        line[2:] if line.startswith("> ") else ("" if line.strip() == ">" else None)
        for line in md_text[l_start:l_end].splitlines()
    ]
    lyrics = "\n".join(line for line in lyric_lines if line is not None).strip()

    return cards, lyrics


def main() -> None:
    md_text = REF_MD.read_text(encoding="utf-8")
    write_svgs()

    questions, optional_questions = parse_questions(md_text)
    cards, lyrics = parse_cards(md_text)

    # Strict invariants matching JET_LAG_HIDE_AND_SEEK_REFERENCE.md
    by_cat: dict[str, int] = {}
    for q in questions:
        by_cat[q["category"]] = by_cat.get(q["category"], 0) + 1
    assert len(questions) == 80, f"Expected 80 official questions, got {len(questions)}"
    assert by_cat == {
        "matching": 20,
        "measuring": 20,
        "thermometer": 4,
        "radar": 10,
        "tentacles": 8,
        "photos": 18,
    }, f"Unexpected category counts: {by_cat}"
    assert len(optional_questions) == 1

    total_copies = sum(c["qty"] for c in cards)
    base_copies = sum(c["qty"] for c in cards if c["set"] == "base")
    exp1_copies = sum(c["qty"] for c in cards if c["set"] == "expansion1")
    tb_copies = sum(c["qty"] for c in cards if c["type"] == "time_bonus")
    pu_copies = sum(c["qty"] for c in cards if c["type"] == "power_up")
    curse_copies = sum(c["qty"] for c in cards if c["type"] == "curse")
    base_curses = sum(c["qty"] for c in cards if c["type"] == "curse" and c["set"] == "base")
    exp1_curses = sum(c["qty"] for c in cards if c["type"] == "curse" and c["set"] == "expansion1")

    assert len(cards) == 94, f"Expected 94 unique cards, got {len(cards)}"
    assert total_copies == 180, f"Expected 180 card copies, got {total_copies}"
    assert base_copies == 100, f"Expected 100 Base copies, got {base_copies}"
    assert exp1_copies == 80, f"Expected 80 Exp1 copies, got {exp1_copies}"
    assert tb_copies == 67, f"Expected 67 Time Bonus copies, got {tb_copies}"
    assert pu_copies == 39, f"Expected 39 Power-Up copies, got {pu_copies}"
    assert curse_copies == 74 and base_curses == 24 and exp1_curses == 50
    assert len(lyrics) > 300 and "Otiria" in lyrics

    for item in [*questions, *optional_questions, *cards]:
        asset_path = ROOT / item["iconAsset"]
        assert asset_path.exists(), f"Missing icon asset: {asset_path}"

    SEED_DIR.mkdir(parents=True, exist_ok=True)
    (SEED_DIR / "base_questions.json").write_text(
        json.dumps(
            {
                "version": 1,
                "unitSystemDefault": "metric",
                "questions": questions,
                "optionalQuestions": optional_questions,
            },
            indent=2,
            ensure_ascii=False,
        )
        + "\n",
        encoding="utf-8",
    )
    (SEED_DIR / "base_and_exp1_cards.json").write_text(
        json.dumps(
            {
                "version": 1,
                "appendices": {"okaihauExpressLyrics": lyrics},
                "cards": cards,
            },
            indent=2,
            ensure_ascii=False,
        )
        + "\n",
        encoding="utf-8",
    )

    print(
        f"Generated {len(questions)} (+{len(optional_questions)} opt) questions, "
        f"{len(cards)} unique cards ({total_copies} copies: {base_copies} Base + {exp1_copies} Exp1), "
        f"{len(QUESTION_SVGS)} question SVGs, {len(CARD_SVGS)} card SVGs."
    )


if __name__ == "__main__":
    main()
