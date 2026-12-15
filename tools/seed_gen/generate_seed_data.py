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

# Clean white glyph SVGs (#FFFFFF) for 6-color Question Menu square tiles.
QUESTION_SVGS: dict[str, str] = {
    "matching": '<circle cx="8" cy="12" r="4" fill="none" stroke="#FFFFFF" stroke-width="2"/><circle cx="16" cy="12" r="4" fill="none" stroke="#FFFFFF" stroke-width="2"/>',
    "measuring": '<path d="M4 17V7h16v10H4zm4-10v4m4-4v3m4-3v4" fill="none" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>',
    "thermometer": '<path d="M14 14.76V5a2 2 0 0 0-4 0v9.76a4 4 0 1 0 4 0z" fill="none" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/><circle cx="12" cy="17" r="1.6" fill="#FFFFFF"/>',
    "radar": '<circle cx="12" cy="12" r="8" fill="none" stroke="#FFFFFF" stroke-width="2"/><circle cx="12" cy="12" r="4" fill="none" stroke="#FFFFFF" stroke-width="2"/><path d="M12 12l5.6-5.6" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/><circle cx="12" cy="12" r="1.5" fill="#FFFFFF"/>',
    "tentacles": '<circle cx="12" cy="12" r="2.5" fill="#FFFFFF"/><path d="M12 9.5V4m2.1 6.7l4.3-2.5M14.1 13.3l4.3 2.5M12 14.5V20m-2.1-6.7l-4.3 2.5M9.9 10.7L5.6 8.2" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/>',
    "photos": '<rect x="3" y="6" width="18" height="13" rx="2" fill="none" stroke="#FFFFFF" stroke-width="2"/><circle cx="12" cy="12.5" r="3.2" fill="none" stroke="#FFFFFF" stroke-width="2"/><path d="M8 6l1.5-2h5L16 6" fill="none" stroke="#FFFFFF" stroke-width="2" stroke-linejoin="round"/>',
    "airport": '<path d="M21 16v-2l-8-5V3.5a1.5 1.5 0 0 0-3 0V9l-8 5v2l8-2.5V19l-2 1.5V22l3.5-1 3.5 1v-1.5L13 19v-5.5l8 2.5z" fill="#FFFFFF"/>',
    "transit": '<rect x="6" y="3" width="12" height="14" rx="2" fill="none" stroke="#FFFFFF" stroke-width="2"/><path d="M6 11h12M9 17l-2 4m8-4l2 4" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/><circle cx="9.2" cy="14" r="1" fill="#FFFFFF"/><circle cx="14.8" cy="14" r="1" fill="#FFFFFF"/>',
    "border": '<path d="M4 6l5-2 6 2 5-2v14l-5 2-6-2-5 2V6z" fill="none" stroke="#FFFFFF" stroke-width="2" stroke-linejoin="round"/><path d="M9 4v14m6-12v14" stroke="#FFFFFF" stroke-width="1.6" stroke-dasharray="2 2"/>',
    "mountain": '<path d="M3 19l6-11 4 7 3-4 5 8H3z" fill="none" stroke="#FFFFFF" stroke-width="2" stroke-linejoin="round"/>',
    "water": '<path d="M3 10c2 2 4 2 6 0s4-2 6 0 4 2 6 0M3 15c2 2 4 2 6 0s4-2 6 0 4 2 6 0" fill="none" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/>',
    "park": '<path d="M12 3l-5 7h3l-3 5h10l-3-5h3l-5-7z" fill="none" stroke="#FFFFFF" stroke-width="2" stroke-linejoin="round"/><path d="M12 15v6" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/>',
    "landmark": '<path d="M12 3l8 4v2H4V7l8-4zm-6 8v7m4-7v7m4-7v7m4-7v7M3 20h18" fill="none" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>',
    "utility": '<path d="M12 4v16M4 12h16" stroke="#FFFFFF" stroke-width="2.6" stroke-linecap="round"/><rect x="4" y="4" width="16" height="16" rx="2" fill="none" stroke="#FFFFFF" stroke-width="1.8"/>',
    "building": '<rect x="5" y="4" width="14" height="16" rx="1" fill="none" stroke="#FFFFFF" stroke-width="2"/><path d="M9 8h2m2 0h2M9 12h2m2 0h2M10 20v-4h4v4" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/>',
    "person": '<circle cx="12" cy="8" r="3.5" fill="none" stroke="#FFFFFF" stroke-width="2"/><path d="M5 20a7 7 0 0 1 14 0" fill="none" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/>',
    "sky": '<circle cx="12" cy="9" r="3.2" fill="none" stroke="#FFFFFF" stroke-width="2"/><path d="M12 3v1.5M12 13.5V15M6 9h1.5M16.5 9H18M5 18h14" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/>',
    "map_trace": '<circle cx="6" cy="18" r="2.2" fill="none" stroke="#FFFFFF" stroke-width="2"/><circle cx="18" cy="6" r="2.2" fill="none" stroke="#FFFFFF" stroke-width="2"/><path d="M8 17c4 0 2-10 8-10" fill="none" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/>',
    "custom_radar": '<circle cx="12" cy="12" r="8" fill="none" stroke="#FFFFFF" stroke-width="2" stroke-dasharray="3 2"/><path d="M9.8 9.6a2.3 2.3 0 1 1 3.7 1.8c-.9.7-1.5 1.1-1.5 2.1v.5" fill="none" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round"/><circle cx="12" cy="17" r="1.2" fill="#FFFFFF"/>',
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
    for name, body in QUESTION_SVGS.items():
        svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">{body}</svg>\n'
        (Q_ICON_DIR / f"{name}.svg").write_text(svg, encoding="utf-8")
    for name, body in CARD_SVGS.items():
        svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">{body}</svg>\n'
        (C_ICON_DIR / f"{name}.svg").write_text(svg, encoding="utf-8")


def slugify(text: str) -> str:
    cleaned = re.sub(r"[^a-z0-9]+", "_", text.lower()).strip("_")
    return cleaned


def strip_md_bold(text: str) -> str:
    return text.replace("**", "").strip()


def infer_question_icon(category: str, subject: str) -> str:
    s = subject.lower()
    if category == "thermometer":
        return "assets/icons/questions/thermometer.svg"
    if category == "radar":
        if "choose" in s:
            return "assets/icons/questions/custom_radar.svg"
        return "assets/icons/questions/radar.svg"
    if category == "tentacles":
        if "metro" in s:
            return "assets/icons/questions/transit.svg"
        return "assets/icons/questions/tentacles.svg"
    if category == "photos":
        if "tree" in s or "park" in s:
            return "assets/icons/questions/park.svg"
        if "mountain" in s:
            return "assets/icons/questions/mountain.svg"
        if "water" in s:
            return "assets/icons/questions/water.svg"
        if "you" == s.strip():
            return "assets/icons/questions/person.svg"
        if "sky" in s:
            return "assets/icons/questions/sky.svg"
        if "trace" in s or "streets" in s:
            return "assets/icons/questions/map_trace.svg"
        if "platform" in s:
            return "assets/icons/questions/transit.svg"
        if "building" in s or "structure" in s or "restaurant" in s or "grocery" in s or "worship" in s:
            return "assets/icons/questions/building.svg"
        return "assets/icons/questions/photos.svg"

    # Matching & Measuring shared subject mapping
    if "airport" in s:
        return "assets/icons/questions/airport.svg"
    if "transit" in s or "train" in s or "rail" in s or "station" in s:
        return "assets/icons/questions/transit.svg"
    if "admin" in s or "border" in s:
        return "assets/icons/questions/border.svg"
    if "mountain" in s:
        return "assets/icons/questions/mountain.svg"
    if "sea" in s or "water" in s or "coastline" in s:
        return "assets/icons/questions/water.svg"
    if "park" in s and "amusement" not in s:
        return "assets/icons/questions/park.svg"
    if "hospital" in s or "library" in s or "consulate" in s:
        return "assets/icons/questions/utility.svg"
    if "landmass" in s or "street" in s:
        return "assets/icons/questions/map_trace.svg"
    return "assets/icons/questions/landmark.svg"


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
