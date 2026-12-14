# Jet Lag: The Game — Hide + Seek (Complete Game Reference)

> **Comprehensive Reference Document** covering the **Base Home Game** and **Expansion Pack Volume 1**, compiled from official rulebooks, community-transcribed card/question databases, and web research. Intended as the authoritative specification for rule lookups and designing a digital companion app.

---

## Table of Contents

1. [Scope & Source Provenance](#1-scope--source-provenance)
2. [Game Overview, Philosophy & Win Conditions](#2-game-overview-philosophy--win-conditions)
3. [Game Scales & Master Parameter Matrix](#3-game-scales--master-parameter-matrix)
4. [Pre-Game Setup: Transit, Borders, Mapping Apps, Rest Periods & Safety](#4-pre-game-setup-transit-borders-mapping-apps-rest-periods--safety)
5. [Round Lifecycle & State Machine](#5-round-lifecycle--state-machine)
6. [The Question System (All 6 Categories — 80 Questions)](#6-the-question-system-all-6-categories--80-questions)
7. [The Hider Deck (Complete 180-Card Reference)](#7-the-hider-deck-complete-180-card-reference)
8. [Complete Curse Compendium (All 74 Curses: 24 Base + 50 Expansion 1)](#8-complete-curse-compendium-all-74-curses-24-base--50-expansion-1)
9. [Experimental Game Designs & Official Variants](#9-experimental-game-designs--official-variants)
10. [Existing Digital Ecosystem & Companion Tools](#10-existing-digital-ecosystem--companion-tools)
11. [Known Gaps / Unverified Physical Card-Face Details](#11-known-gaps--unverified-physical-card-face-details)

---

## 1. Scope & Source Provenance

This document synthesizes all rules, mechanics, question tables, card distributions, curse texts, and clarifications gathered from the five reference sources provided plus supplemental web searches:

| Source | Status | Coverage & Notes |
| :--- | :--- | :--- |
| **lifack.ch** (`https://www.lifack.ch/`) | Accessed in full | Unofficial fan recreation (by Collin Jones / `TeakIvy`) containing the complete **Base Game Rulebook** (Quick Start Guide, Setting Up Your Map, Seeking & all 6 Question Categories, Hiding, Hider Deck, General Tips, Experimental Game Designs), plus an interactive Investigation Book checklist, Hider Deck simulator, and link to external map generator. |
| **Master Spreadsheet — Base Game & Expansion Pack Vol. 1** (`https://docs.google.com/spreadsheets/d/1ZigDKsSCDxbp0JDWTnt0OGOlfxNEqICA3FnXy46p1Jk/htmlview`) | Accessed in full (all 8 tabs) | Transcribed by `u/Jim777PS3` and adapted for Expansion Pack Vol. 1 by `@d_ph`. Contains full 180-card Hider Deck inventory, all **74 Curses** (24 Base + 50 Expansion 1) with exact card text, casting costs, and rulebook notes, plus all **6 Question Category** sheets. |
| **Base Game Spreadsheet** (`https://docs.google.com/spreadsheets/u/0/d/1jbE0vujOeOzc4oSfkqbOxmL9IiEaln2w_IOkmN60rQY/htmlview?pli=1#gid=0`) | Accessed in full | Original 100-card Base Game spreadsheet (`Hider Deck`, `Curses` #1–#24, and the 6 question tabs). |
| **Expansion Pack Vol. 1 Official PDF** (`https://jetlagthegame.com/JLTG-Home-Game-Expansion-1-Rules.pdf`) | Accessed in full (all 14 pages) | Official *Jet Lag: The Game — Hide + Seek Expansion Pack Volume 1 Additional Reference Rules* (©2025 Wendover Productions LLC). Covers Percentage Time Bonuses, Time Traps, 21 Expansion 1 curse rulings, and full *Okaihau Express* lyrics. |
| **Scribd Rulebook** (`https://www.scribd.com/document/937613966/Jet-Lag-Hide-Seek-Rulebook`) | **Not accessed** (blocked by anti-bot Client Challenge) | Not scraped or bypassed. Virtually all rulebook content is covered by `lifack.ch` and the spreadsheets; the 3 minor physical card-face details that could not be cross-checked there are documented in [Section 11](#11-known-gaps--unverified-physical-card-face-details). |

### Community Companion Tools Referenced
* **lifack.ch Interactive Tools:** Client-side Hider Deck simulator (`/your_deck`) and clickable Investigation Book (`/investigation/*`).
* **JetLagHideAndSeek Map Generator** (`taibeled.github.io/JetLagHideAndSeek`): Open-source geospatial elimination tool using OpenStreetMap / Overpass data for 48+ questions, with Radar circles, Thermometer bisectors, Tentacle/Matching/Measuring overlays, **Hider Mode** auto-answering, and shareable game-state links.

---

## 2. Game Overview, Philosophy & Win Conditions

**Jet Lag: The Game — Hide + Seek** (created by Sam Denby, Ben Doyle, and Adam Chase) is a real-world, city- or country-scale asymmetric deduction and transit strategy game. It blends childhood hide-and-seek with the spatial elimination of *Battleship*, the transit tracking of *Scotland Yard*, and the resource-management tension of a card game.

### The Core 5-Step Loop
1. **Travel & Hide:** One player (or hiding team) uses public transit and foot travel during a fixed **Hiding Period** to reach a transit station within the agreed map borders and establish a **Hiding Zone**.
2. **Seek & Question:** The remaining players band together as **Seekers**, turn on live GPS tracking (visible to the Hider), and travel the transit network while asking questions from the **6 Question Categories** (80 questions total) to eliminate parts of the map.
3. **Draw & Sabotage:** Every answered question rewards the Hider with card draws from the **Hider Deck** (Time Bonuses, Power-Ups, and Curses) to pad their score, disrupt Seekers' deductions, or impose real-world tasks and transit restrictions.
4. **Endgame & Catch:** Once Seekers enter the Hiding Zone **off-transit**, the Hider is frozen in a publicly accessible final hiding spot until Seekers spot them and come within **5 feet**.
5. **Rotate & Score:** Players swap roles (starting the next round from the previous Hider's hiding spot) until everyone has hidden. **Whoever achieved the longest single hiding run wins.**

### Asymmetric Information vs. Time
* **The Hider's Dilemma:** Has complete knowledge of the map, their own exact position, and the Seekers' live GPS locations. However, once the hiding period ends, they are locked inside a fixed circular **Hiding Zone** and cannot relocate (unless they play the rare *Move* power-up). Answering questions gives away information—but it is also the only way to draw cards.
* **The Seekers' Dilemma:** Start with zero knowledge of the Hider's destination and are prohibited from using **Google Street View** or outside human help. They must physically reposition themselves across the transit network to make Radar, Thermometer, Matching, Measuring, and Tentacles questions effective while minimizing total card draws handed to the Hider.

### Player Count, Teams & Multi-Round Scoring
* **Recommended Player Count:** Up to **4 players** individually.
* **Teams:** For groups larger than 4, younger players, or situations where a solo Hider might feel unsafe or uncomfortable alone for hours, group players into **teams of 2 or more** acting as a single player (hiding together when it is their turn).
  * *Team Edge Cases:* Because some questions and curses assume a single Hider, teams resolve single-player ambiguities on a case-by-case basis.
* **Hiding Order:** Determined **at random** before the game begins.
* **Multi-Round Scoring Rule:** By default, each player/team hides **once**. If a group chooses to play multiple rounds per player/team, **hiding time is NOT cumulative**—only each player's/team's **single best hiding run** counts toward winning.
* **Final Score Calculation:**
  $$\text{Total Hiding Time} = \text{Clock Time} + \text{Held Time Bonus Minutes} + \text{Percentage Bonuses (of Clock Time)} + \text{Instant Bonuses Earned}$$
  *(Subject to card modifiers such as Duplicate, Curse of the Tiny Home +50%, Curse of the Seventh Seal, Time Traps, and penalty bonuses from Egg Partner / Lemon Phylactery / Water Weight / Mediocre Travel Agent / Endless Tumble.)*

---

## 3. Game Scales & Master Parameter Matrix

Hide + Seek is explicitly calibrated for three scales—**Small**, **Medium**, and **Large**—which adjust timers, zone radii, question availability, Time Bonus values, and Curse thresholds.

| Parameter | SMALL | MEDIUM | LARGE |
| :--- | :--- | :--- | :--- |
| **Geographic Scope** | Single town, small city, or neighborhood/district | Major city, metro area, or region | Large region, entire country, or several small countries |
| **Official Examples** | Lower Manhattan; Winston-Salem, NC | Hong Kong; New York City; Greater London, UK | Switzerland (~1,800 stations); Japan (8,500+ stations); New England, US |
| **Typical Total Game Duration** | 4–8 hours | ~1 full day | 2–4 days |
| **Recommended Transit Complexity** | 30–100 stations | 100–500 stations | 500+ stations |
| **Recommended Map Area** | 10–100 sq. miles | 100–1,000 sq. miles | 1,000+ sq. miles |
| **Hiding Period (Escape Time)** | **30 minutes** | **60 minutes** | **180 minutes** (3 hours) |
| **Hiding Zone Radius** | **¼ mile** / **500 m** | **¼ mile** / **500 m** | **½ mile** / **1 km** |
| **Non-Photo Question Time Limit** | 5 minutes | 5 minutes | 5 minutes |
| **Photo Question Time Limit** | **10 minutes** | **10 minutes** | **20 minutes** |
| **Question Categories Active** | **5 categories** (No Tentacles) | **6 categories** | **6 categories** |
| **Thermometer Distances** | Imperial: `0.5, 3 mi`<br>Metric: `1, 5 km` | Imperial: `0.5, 3, 10 mi`<br>Metric: `1, 5, 15 km` | Imperial: `0.5, 3, 10, 50 mi`<br>Metric: `1, 5, 15, 75 km` |
| **Tentacles Availability** | Disabled | 4 categories (`1 mi` / `2 km` radius) | 8 categories (`1 mi / 2 km` + `15 mi / 25 km`) |
| **Photo Questions Available** | 6 base subjects | 14 subjects (6 + 8) | 18 subjects (6 + 8 + 4) |
| **Time Bonus: Red (×25)** | +2 min | +3 min | +5 min |
| **Time Bonus: Orange (×15)** | +4 min | +6 min | +10 min |
| **Time Bonus: Yellow (×10)** | +6 min | +9 min | +15 min |
| **Time Bonus: Green (×3)** | +8 min | +12 min | +20 min |
| **Time Bonus: Blue (×2)** | +12 min | +18 min | +30 min |
| **Time Bonus: Black [Exp 1] (×4)** | +20 min | +36 min | +60 min |
| **Time Bonus: % [Exp 1] (×4 ea.)** | +5% / +10% | +5% / +10% | +5% / +10% |

---

## 4. Pre-Game Setup: Transit, Borders, Mapping Apps, Rest Periods & Safety

### 4.1 Choosing a Transit System
* Public transit is the backbone of the game (trains, trams, metros, light rail, buses, ferries, etc.).
* **Pre-Game Definition:** Players must explicitly agree on **which transit networks/lines are in play** before starting, because every Hiding Zone must be centered on a valid station/stop in that system.
* **Density Adjustment:** If a rail/metro system has too few stations (e.g., only a few dozen stops), layer a bus network on top to reach the recommended station count for your chosen game size.
* *(See [Section 9.2](#92-playing-with-cars-or-on-foot) if playing in an area without public transit.)*

### 4.2 Setting Definitive Map Borders
* **Identical Borders:** All players must use the **exact same map borders**.
* **Natural vs. Custom Borders:** Country-wide games can use national borders. Metro/city games often have fuzzy city limits—draw hard borders (typically a square or circle encompassing the transit network) using a tool like **Google My Maps**.
* **Safety Exclusion:** Discuss safety before starting and explicitly block out any neighborhoods or areas where **any** player would feel unsafe traveling.
* **Out-of-Bounds Rule for Questions:** If a feature (e.g., an airport or international border) lies outside the map's borders, **players must operate as if it does not exist**.

### 4.3 Mapping Apps & POI Error Resolution
* **Recommended App:** **Google Maps** is the recommended primary app because questions were designed around its categories and icons, and it supports easy point-to-point distance measurement (*long-press an unmarked spot → scroll down → "Measure distance" → drag*).
* **Apple Maps Note:** Apple Maps has superior rail line visualization and sometimes more accurate timetables; the creators use Apple Maps for rail routing/hypothetical transit planning and Google Maps for everything else.
* **Same-App Mandate:** Both Hider and Seekers **must use the same mapping app** when looking up POI categories (parks, museums, libraries, etc.) to avoid discrepancies.
* **Legitimacy Threshold (Fixing Map Spam/Errors):**
  * **Google Maps:** Any listed location with **5 or more Google Reviews** is assumed legitimate; anything with **fewer than 5 Google Reviews** is assumed illegitimate—unless all players agree otherwise.
  * **Apple Maps / Other Apps:** Everything is assumed legitimate unless all players agree otherwise.
* **Clarifying Ambiguity:** It is the **Seekers' responsibility** to clarify any ambiguity when asking a question (e.g., sending a screenshot of all pins they consider valid "amusement parks" in the area).

### 4.4 Rest Periods & Ending the Game
* **Multi-Day Rest Periods:** For games spanning multiple days, set fixed daily rest periods **ahead of time**.
  * Recommended minimum: **10 hours** per rest period for adequate sleep.
  * **Reset Rule:** Players may leave their positions to sleep/eat/stay in a hotel during rest periods, **so long as all players reset to their exact positions when the game resumes** (though staying within the zone is recommended to preserve rest time).
* **Ending the Game:** Normally ends after all predetermined rounds finish. If players have a hard deadline (flight, work, school), set an **end-of-game timer**; the game ends when either all rounds finish or the hard timer expires.

### 4.5 Safety, Pausing & Gear Checklist
* **Emergency/Comfort Pause:** Any player may pause the game at any time for safety or comfort (do not abuse for strategic advantage). Pausing stops the Hider's clock and all in-game timers; when resumed, all players must be in the **exact same spot** where the game was paused.
* **Third-Party Safety Tracking:** Both Hider and Seekers should share their live location with a **non-playing third party** in case of weather or medical emergencies.
* **Recommended Gear:**
  * Smartphones with **live location sharing** (Apple Find My or Google Maps) + **portable battery packs** (heavy phone drain).
  * **At least two 6-sided dice (d6)** per side (official box includes 6 d6s).
  * Printed game map + writing implements (optional, helpful for Seekers).
  * Food and water for at least one full day (Hiders may be stranded far from stores for hours).
  * Weather-appropriate clothing (check mountain/flash-storm forecasts).
  * Bathroom & hotel check: Hiders should verify accessible restrooms exist inside their chosen Hiding Zone (small rail/bus stops often lack them).

---

## 5. Round Lifecycle & State Machine

### Phase 1: Round Start & Prep (Up to 10 Minutes)
* At the very start of the game, players begin at any agreed starting location within the map.
* Between rounds, the **new Hider** gets up to **10 minutes** for final route planning before the Hiding Period begins.
* During prep:
  1. New Seekers reshuffle all cards (hand + discard) back into the Hider Deck and hand it to the new Hider.
  2. Exchange the Investigation Book (and rulebooks).
  3. **Seekers turn ON** their live GPS trackers (visible to the Hider).
  4. **Hider turns OFF** their live GPS tracker (Seekers cannot track the Hider).
  5. Subsequent rounds begin from the **previous Hider's final hiding spot**.

### Phase 2: The Hiding Period (30 / 60 / 180 Minutes)
* Seekers wait at the starting location while the Hider uses valid public transit and walking to reach a destination.
* **Lock-in at Zero:** When the Hiding Period ends, wherever the Hider is located becomes their **Hiding Zone**—even if they failed to reach their intended target.
* **Choosing the Center Station:** The Hider must designate **one specific valid transit station/stop** (from the agreed transit network) as *"their"* station. Even if multiple stations fall inside the circle, this single station's map icon is the geometric center of the zone and the reference point for station-based questions and photos.
* **Zone Radius:** **¼ mile / 500 m** (Small & Medium) or **½ mile / 1 km** (Large) measured from the station's map icon. *(Expandable by +50% via Curse of the Prosperous Home, or halved via Curse of the Tiny Home.)*
* **Free Movement in Zone:** Until the Endgame starts, the Hider may walk around freely inside their zone (eat, shop, scope out hiding spots, and **pre-take Photo answers** ahead of time).
* **Strategic Trade-Off:** Remote edge stations are harder to identify and slow to travel to, but sparse station density can betray the exact stop quickly once narrowed down. Dense urban cores offer station-density camouflage, but give Seekers fast transit transfers and expose the Hider to devastating **Tentacles** questions.

### Phase 3: The Seeking Phase
* Hider's hiding clock starts running.
* Seekers move across the transit network and ask **one question at a time** from the Investigation Book.
* **Research Rules:** Seekers may use the internet freely to research clues, transit timetables, maps, and landmarks, **EXCEPT Google Street View** (strictly prohibited). Groups may optionally agree on extra bans (e.g., banning photo searches of train stations).

### Phase 4: The Endgame & Final Hiding Spots
* **Trigger Condition:** The Endgame begins the instant the Seekers are **physically inside the Hider's Hiding Zone AND "off-transit"** (physically disembarked from their vehicle, and that transit vehicle has left the station—you cannot step onto a platform while a train is still stopped to trigger or satisfy off-transit checks).
* **Hider Freeze:** The moment the Endgame begins, the Hider's current location becomes their **final hiding spot**—they may no longer move freely and must stay put until found.
  * *Emergency Adjustment:* If the Hider happens to be somewhere **not publicly accessible** when Endgame triggers, they must immediately move to the nearest valid publicly accessible spot and stay there.
  * *(Exception: Playing **Curse of the Untethered Spirit** [Exp 1] allows the Hider to move freely within their zone during that round's Endgame.)*
* **Final Hiding Spot Rules:**
  1. **Publicly Accessible:** Must be accessible to Seekers during **all game hours** (excluding scheduled rest periods). No private homes, locked areas, or bathroom stalls. Even open businesses/stores are discouraged if loitering could raise suspicion or get you kicked out.
  2. **10-Foot / 3-Meter Path/Road Rule:** Must be within **10 feet (3 m)** of a marked path or road on the agreed mapping app—specifically, a path/road the app uses for **walking directions** (Seekers must theoretically be able to walk via map directions to within 10 ft / 3 m of the Hider). No wandering off-trail into wilderness or swimming out to sea.
* **Answering Questions During Endgame:**
  * Some photo questions require standing at a specific location (e.g., *"directly outside a transit station entrance"*). If the Hider is frozen away from the station, **`"I cannot answer the question"`** is a valid answer and **still awards the Hider their card draw**.
  * All non-photo questions (and general photo questions not tied to the station) remain answerable during the Endgame.

### Phase 5: Catch & Scoring
* **Catch Condition:** Seekers must **physically spot/identify** the Hider **AND come within 5 feet (2 m)** of them. (Being within 5 feet / 2 m without spotting them does *not* end the round.)
* **Clock Stop & Tally:** Stop the hiding timer immediately, verify any pending penalties/bonuses, and add all **Time Bonus cards currently in the Hider's hand** (plus *Duplicate* copying a bonus, *Curse of the Tiny Home* +50%, and Percentage bonuses) to the run time.

---

## 6. The Question System (All 6 Categories — 80 Questions)

### Global Question Rules
* **Sequential Asking:** Only **one question** may be active at a time. Seekers cannot ask a new question until the previous one is answered (or vetoed).
* **Truthfulness:** Hiders must answer truthfully (unless *Curse of the Trickster* [Exp 1] is active).
* **Response Timers & Penalty:**
  * **Non-Photo Questions:** **5 minutes** (all game sizes).
  * **Photo Questions:** **10 minutes** (Small & Medium) / **20 minutes** (Large).
  * **Late Penalty:** If the Hider fails to answer within the time limit, **the Hider's clock pauses** until they answer, and **they receive NO card draw** for that question.
* **Out-of-Bounds / Null Answers:** If a question references a feature that does not exist inside the agreed map borders, it returns a **null answer**—which still counts as an answered question and **still awards the Hider their card draw**.
* **Re-Asking Questions (Escalating Cost):** Once a specific question has been asked, it cannot be asked again unless the Seekers pay **double** its card reward (2×), then **triple** (3×) for a third ask, **quadruple** (4×), etc.
  * *Sequential Draw Rule:* Multiple costs are executed as **separate sequential draws**, NOT pooled! For example, re-asking a Matching question (Draw 3, Keep 1) at 2× cost means: *Draw 3, Keep 1; then Draw 3, Keep 1*—**NOT** Draw 6, Keep 2.

---

### Category 1: Matching (20 Questions)
* **Format:** *"Is your nearest _______ the same as my nearest _______?"*
* **Valid Answers:** `Yes` / `No` (or `Null` if none exist inside map borders).
* **Hider Reward:** **Draw 3, Keep 1** | **Time Limit:** **5 minutes** | **Available:** All game sizes.
* **General Rule:** Unless otherwise specified, measure straight-line distance from the player's location to the **map icon** of the feature on the agreed mapping app.

| Subcategory | Question Subject | Official Rules & Edge-Case Clarifications |
| :--- | :--- | :--- |
| **Transit** | **1. Commercial Airport** | Ambiguity test: an airport is commercial if flights to/from it appear on **Google Flights** (`flights.google.com`). |
| **Transit** | **2. Transit Line** | **Seekers must be ON a moving form of transit** to ask this. Answer is **Yes** only if the specific vehicle/line Seekers are currently riding **would stop at the Hider's station**. Express/limited-stop trains that pass through without stopping = **No**. Best practice: Seekers screenshot all upcoming stops on their line and send it to the Hider. |
| **Transit** | **3. Station's Name Length** | Count **all characters** (including spaces, hyphens, and the word `"Station"` if your agreed mapping app includes it in the station name). |
| **Transit** | **4. Street or Path** | A street/path ends when its name changes (including directional suffixes like `"Jet Lag St. East"` → `"Jet Lag St. West"`). Unnamed streets/paths start and end at intersections. |
| **Admin Divisions** | **5. 1st Admin. Division** | Largest formal division: **US** = State; **Switzerland** = Canton; **Japan** = Prefecture. |
| **Admin Divisions** | **6. 2nd Admin. Division** | Next level down: **US** = County; **Switzerland** = District; **Japan** = Subprefecture. |
| **Admin Divisions** | **7. 3rd Admin. Division** | **Municipality / City / Town** (US, Switzerland, Japan). Because municipal borders can be fuzzy, Seekers must clarify ambiguity when asking. |
| **Admin Divisions** | **8. 4th Admin. Division** | Optional in regions without one; in large cities: **NYC** = Borough; **Zurich** = District; **Tokyo** = Special Ward. |
| **Natural** | **9. Mountain** | Anything correctly classified as a mountain by your mapping app; measure to the **map icon**. |
| **Natural** | **10. Landmass** | A contiguous piece of land unbroken by a waterway. **Containment Rule:** If the Hider is on a landmass completely surrounded by the Seekers' landmass, it counts as a match. Discuss borderline cases (e.g., artificial canals like Cape Cod) pre-game; Seekers clarify ambiguity when asking. |
| **Natural** | **11. Park** | Anything correctly classified as a park by your mapping app; measure to the **map icon**. *(Note: Even if standing inside a huge park, you may be closer to a small nearby park's map icon—stick to icon distance for objectivity.)* |
| **Places of Interest** | **12. Amusement Park** | Correctly categorized by mapping app (verify ≥5 Google reviews if on Google Maps). Measure to map icon. |
| **Places of Interest** | **13. Zoo** | Correctly categorized by mapping app. Measure to map icon. |
| **Places of Interest** | **14. Aquarium** | Correctly categorized by mapping app. Measure to map icon. |
| **Places of Interest** | **15. Golf Course** | **Outdoor golf courses only.** Miniature golf and driving ranges **do not count**. Seekers should clarify qualifying courses when asking. |
| **Places of Interest** | **16. Museum** | Correctly categorized by mapping app. Measure to map icon. |
| **Places of Interest** | **17. Movie Theater** | Correctly categorized by mapping app. Measure to map icon. |
| **Public Utilities** | **18. Hospital** | Correctly categorized by mapping app. Measure to map icon. |
| **Public Utilities** | **19. Library** | Correctly categorized by mapping app. Measure to map icon. |
| **Public Utilities** | **20. Foreign Consulate** | Correctly categorized by mapping app. **Exclude honorary consulates.** Measure to map icon. |

---

### Category 2: Measuring (20–21 Questions)
* **Format:** *"Compared to me, are you closer to or further from _______?"*
* **Valid Answers:** `Closer` / `Further` (or `Null` if none exist inside map borders).
* **Hider Reward:** **Draw 3, Keep 1** | **Time Limit:** **5 minutes** | **Available:** All game sizes.
* *(Note on count: `lifack.ch` documents 20 items under Measuring—omitting 4th Admin Border—while Sheet 1 includes `4th Admin (Borough)` as a 21st row. Both are listed below for completeness.)*

| Subcategory | Question Subject | Official Rules & Edge-Case Clarifications |
| :--- | :--- | :--- |
| **Transit** | **1. Commercial Airport** | Google Flights (`flights.google.com`) test for commercial status. |
| **Transit** | **2. High-Speed Train Line** | Use locally applicable definition; otherwise EU standard: dedicated HSR lines ≥ **250 km/h (155 mph)**, or upgraded existing lines ≥ **200 km/h (124 mph)**. |
| **Transit** | **3. Rail Station** | Includes light rail and heavy rail; **metros/subways count**. |
| **Borders** | **4. International Border** | **Enclaves count.** |
| **Borders** | **5. 1st Admin. Border** | Border between 1st-level divisions (State / Canton / Prefecture). |
| **Borders** | **6. 2nd Admin. Border** | Border between 2nd-level divisions (County / District / Subprefecture). |
| **Borders** | *(Sheet 1)* **4th Admin. (Borough)** | Listed on the Base + Expansion 1 Spreadsheet (`4th Admin (Borough)`); not listed on `lifack.ch`. |
| **Natural** | **7. Sea Level** | Compares **player altitude** (found via phone's Compass app). Caveat: phone altitude sensors can be inaccurate—do not rely on tiny differences. |
| **Natural** | **8. Body of Water** | Any **named** body of water on your mapping app, **excluding pools**. |
| **Natural** | **9. Coastline** | Defined objectively as any place where land meets **the ocean**, a **Great Lake**, or a **body of water flowing directly into an ocean or Great Lake via a waterway that is NEVER less than 1 mile (Metric: 2 km) wide**. Consult each other on weird edge cases. |
| **Natural** | **10. Mountain** | Correctly classified by mapping app; measure to map icon. |
| **Natural** | **11. Park** | Correctly classified by mapping app; measure to map icon (same large-park icon caveat as Matching). |
| **Places of Interest** | **12. Amusement Park** | Measure to map icon. |
| **Places of Interest** | **13. Zoo** | Measure to map icon. |
| **Places of Interest** | **14. Aquarium** | Measure to map icon. |
| **Places of Interest** | **15. Golf Course** | Outdoor golf courses only (no mini-golf or driving ranges). Measure to map icon. |
| **Places of Interest** | **16. Museum** | Measure to map icon. |
| **Places of Interest** | **17. Movie Theater** | Measure to map icon. |
| **Public Utilities** | **18. Hospital** | Measure to map icon. |
| **Public Utilities** | **19. Library** | Measure to map icon. |
| **Public Utilities** | **20. Foreign Consulate** | Exclude honorary consulates. Measure to map icon. |

---

### Category 3: Thermometer (4 Questions)
* **Format:** *"I just traveled (at least) [Distance]. Am I hotter or colder?"*
* **Valid Answers:** `Hotter` (closer to Hider) / `Colder` (farther from Hider). Effectively bisects the map with a perpendicular bisector between the start and end pins.
* **Hider Reward:** **Draw 2, Keep 1** | **Time Limit:** **5 minutes**
* **Procedure:**
  1. Seekers notify the Hider they are starting a Thermometer and send a pin of their **start location** (via Google/Apple Maps).
  2. Seekers travel at least the chosen **straight-line ("as the crow flies")** distance.
  3. Seekers send their **end location** pin; Hider compares straight-line distances from their exact current position to both pins.

*(Note: Metric values below use the official **Jet Lag Metric Edition** whole-number tiers rather than raw decimal conversions from Sheet 1.)*

| Scale Availability | Distance (Imperial) | Distance (Official Metric) |
| :--- | :--- | :--- |
| **All Games (Small, Medium, Large)** | **0.5 miles** | **1 km** |
| **All Games (Small, Medium, Large)** | **3 miles** | **5 km** |
| **Medium & Large Only** | **10 miles** | **15 km** |
| **Large Only** | **50 miles** | **75 km** |

---

### Category 4: Radar (10 Questions)
* **Format:** *"Are you within [Distance] of me?"*
* **Valid Answers:** `Yes` / `No`.
* **Hider Reward:** **Draw 2, Keep 1** | **Time Limit:** **5 minutes** | **Available:** All game sizes.
* **Critical Rule:** Radar checks the Hider's **exact current location** at the moment of answering—**NOT** their Hiding Zone circle. If the radar circle clips part of the Hiding Zone but does not cover where the Hider is physically standing, the answer is **No**.

| # | Distance (Imperial) | Distance (Official Metric) | Notes |
| :--- | :--- | :--- | :--- |
| 1 | **¼ mile** (0.25 mi) | **500 m** | Standard |
| 2 | **½ mile** (0.50 mi) | **1 km** | Standard |
| 3 | **1 mile** | **2 km** | Standard |
| 4 | **3 miles** | **5 km** | Standard |
| 5 | **5 miles** | **10 km** | Standard |
| 6 | **10 miles** | **15 km** | Standard |
| 7 | **25 miles** | **40 km** | Standard |
| 8 | **50 miles** | **80 km** | Standard |
| 9 | **100 miles** | **160 km** | Standard |
| 10 | **Choose** | **Choose** (Custom) | Seekers may specify **any distance** they wish. |

---

### Category 5: Tentacles (8 Questions)
* **Format:** *"Within [Distance] of me, which [Places] are you nearest to? (You must also be within [Distance].)"*
* **Valid Answers:** Name of the closest qualifying location within the radius of the Seekers, **OR** `"Not within reach"` if the Hider is outside the specified radius from the Seekers.
* **Hider Reward:** **Draw 4, Keep 2** | **Time Limit:** **5 minutes**
* **Scale Gating:** **DISABLED in Small games** (causes Small games to only have **5 categories**, which matters for dice-based curses like *Spotty Memory*).

| Scale Availability | Place Category | Reach Radius (Imperial / Official Metric) | Mapping App Notes |
| :--- | :--- | :--- | :--- |
| **Medium & Large** | **1. Museums** | **1 mile** / **2 km** | Categorized as a museum by agreed mapping app. |
| **Medium & Large** | **2. Libraries** | **1 mile** / **2 km** | Categorized as a library by agreed mapping app. |
| **Medium & Large** | **3. Movie Theaters** | **1 mile** / **2 km** | Categorized as a movie theater by agreed mapping app. |
| **Medium & Large** | **4. Hospitals** | **1 mile** / **2 km** | Categorized as a hospital by agreed mapping app. |
| **Large Only** | **5. Metro Lines** | **15 miles** / **25 km** | Drawn as colored lines in Google Maps. |
| **Large Only** | **6. Zoos** | **15 miles** / **25 km** | Categorized as a zoo by agreed mapping app. |
| **Large Only** | **7. Aquariums** | **15 miles** / **25 km** | Categorized as an aquarium by agreed mapping app. |
| **Large Only** | **8. Amusement Parks** | **15 miles** / **25 km** | Categorized as an amusement park by agreed mapping app. |

---

### Category 6: Photos (18 Questions)
* **Format:** *"Send me a photo of [Subject]."*
* **Valid Answers:** A photo meeting all framing specifications, **OR** `"I cannot answer the question"` if the subject does not exist inside the Hiding Zone (or cannot be photographed due to Endgame immobility).
* **Hider Reward:** **Draw 1, Keep 1** | **Time Limit:** **10 minutes** (Small & Medium) / **20 minutes** (Large).
* **Global Photo Rule:** All photos must be shot in your phone's **normal aspect ratio**. Seekers **cannot use Google Street View** to analyze photos. Hiders may pre-take photos while roaming their Hiding Zone before Endgame.

| Scale | # | Subject | Exact Framing Requirements & Clarifications |
| :--- | :--- | :--- | :--- |
| **All** | 1 | **Any Building Visible from Transit Station** | Stand directly outside a transit station entrance (if multiple entrances, Hider chooses). Must include roof and both sides, with the top of the building in the **top ⅓ of the frame**. |
| **All** | 2 | **Widest Street** | Must include **both sides** of the street; does not have to include background. |
| **All** | 3 | **A Tree** | Must include the **entire tree**. |
| **All** | 4 | **Tallest Structure in Your Current Sightline** | Tallest **from your current perspective/sightline**, not objectively tallest (e.g., a close apartment building blocking/towering over a distant Burj Khalifa wins). Must include top and both sides; top in the **top ⅓ of the frame**. |
| **All** | 5 | **You** | Selfie mode, phone **perpendicular to ground**, arm **fully extended**, default lens, **no zoom**. |
| **All** | 6 | **The Sky** | Place phone **on the ground**, shoot **directly up**, default lens, **no zoom**. |
| **Med & Large** | 7 | **Tallest Building Visible from Transit Station** | Tallest from your **perspective/sightline** standing directly outside a station entrance (Hider picks entrance). Roof + both sides; top in **top ⅓ of frame**. **Station Exclusion:** The transit station itself does *not* count unless an unrelated tall building sits atop it (e.g., the MetLife Building atop Grand Central Station counts). |
| **Med & Large** | 8 | **Trace Nearest Street / Path** | Street/path must appear on mapping app; **trace intersection to intersection**. Methods: screenshot map and black out everything else using phone markup tools, or place paper over screen and trace by hand. |
| **Med & Large** | 9 | **Two Buildings** | Must include bottom and **up to four stories** *(Sheet 1 also notes: `Must include 5'x5' section with three distinct elements`—confirm locally whether Two Buildings uses bottom+4 stories as in `lifack.ch` or 5'×5' elements)*. |
| **Med & Large** | 10 | **Restaurant Interior** | **No zoom**; must take photo **from outside through a window**. |
| **Med & Large** | 11 | **Park** | **No zoom**, phone **perpendicular to ground**, must stand **5 feet (2 m) away from any obstruction**. |
| **Med & Large** | 12 | **Grocery Store Aisle** | **No zoom**; stand at the end of the aisle and shoot **directly down the aisle**. |
| **Med & Large** | 13 | **Place of Worship** | Must include a **5' × 5' (2 m × 2 m) section with three distinct elements**. *Litmus test:* Someone visiting that spot could confidently match it and be certain it wasn't taken elsewhere. |
| **Med & Large** | 14 | **Train Platform** | Must include a **5' × 5' (2 m × 2 m) section with three distinct elements** (same uniqueness litmus test). |
| **Large Only** | 15 | **½ Mile (1 km) of Streets Traced** | Must be **continuous**, include **5 turns**, **no doubling back**, sent **North–South oriented**, and streets must appear on the mapping app (screenshot/blackout or paper-trace). |
| **Large Only** | 16 | **Tallest Mountain Visible from Transit Station** | Tallest from your **perspective/sightline** from the station. **Max 3× zoom** *(Sheet 1 says `Must be 3x zoom`; `lifack.ch` rulebook says `Max 3x zoom`)*; top of mountain in **top ⅓ of frame**. |
| **Large Only** | 17 | **Biggest Body of Water in Your Zone** | **Max 3× zoom**. Must include **both sides of the water OR the horizon**. *Overlap Rule:* A body of water merely visible from the zone without touching it doesn't count; however, if a large body of water (e.g., an ocean/lake) only *partially* enters the zone, its **overall total size** makes it the largest body of water in the zone. |
| **Large Only** | 18 | **Five Buildings** | Must include bottom and **up to four stories**. |

---

## 7. The Hider Deck (Complete 180-Card Reference)

### 7.1 Core Deck Rules
* **Drawing Cards:** Whenever the Hider answers a question on time, they draw $N$ cards from the top of the deck, keep $K$ in their hand, and discard the remaining $N - K$ into the discard pile.
* **Hand Limit:** **6 cards** maximum by default (expandable via `Draw 1, Expand 1` / `Draw 2, Expand 2`, or removed entirely by `Curse of the Open Mind` / `Curse of the Sniper`).
* **Overflow Rule:** If at any point the Hider exceeds their hand limit, they must **immediately** play or discard cards until back within the limit.
* **Playing Cards:** Time Bonuses cannot be "played" (only discarded for costs). Power-Ups and Curses are discarded when used. You only need to notify Seekers that you played a Power-Up if it directly affects them.
* **Reshuffling:** Between rounds, all cards (hand + discard + placed Time Traps) are reshuffled back into the deck.

### 7.2 Complete Deck Composition (Base Game vs. Expansion 1)

| Category | Card Name | Base Game | Expansion 1 | Combined Total | % of Combined (180) |
| :--- | :--- | :---: | :---: | :---: | :---: |
| **Time Bonus** | Red — `2m / 3m / 5m` | 25 | — | 25 | 13.9% |
| **Time Bonus** | Orange — `4m / 6m / 10m` | 15 | — | 15 | 8.3% |
| **Time Bonus** | Yellow — `6m / 9m / 15m` | 10 | — | 10 | 5.6% |
| **Time Bonus** | Green — `8m / 12m / 20m` | 3 | — | 3 | 1.7% |
| **Time Bonus** | Blue — `12m / 18m / 30m` | 2 | — | 2 | 1.1% |
| **Time Bonus** | Black — `20m / 36m / 60m` | — | 4 | 4 | 2.2% |
| **Time Bonus** | Orange — `+10%` | — | 4 | 4 | 2.2% |
| **Time Bonus** | Red — `+5%` | — | 4 | 4 | 2.2% |
| *Subtotal* | **All Time Bonuses** | **55** (55%) | **12** | **67** | **37.2%** |
| **Power-Up** | Randomize | 4 | — | 4 | 2.2% |
| **Power-Up** | Veto | 4 | — | 4 | 2.2% |
| **Power-Up** | Duplicate | 2 | — | 2 | 1.1% |
| **Power-Up** | Move | 1 | — | 1 | 0.6% |
| **Power-Up** | Discard 1, Draw 2 | 4 | — | 4 | 2.2% |
| **Power-Up** | Discard 2, Draw 3 | 4 | — | 4 | 2.2% |
| **Power-Up** | Draw 1, Expand 1 | 2 | — | 2 | 1.1% |
| **Power-Up** | Discard 3, Draw 4 | — | 4 | 4 | 2.2% |
| **Power-Up** | Draw 2, Expand 2 | — | 2 | 2 | 1.1% |
| **Power-Up** | Time Trap | — | 5 | 5 | 2.8% |
| **Power-Up** | Discard Me | — | 2 | 2 | 1.1% |
| **Power-Up** | Nothing | — | 5 | 5 | 2.8% |
| *Subtotal* | **All Power-Ups** | **21** (21%) | **18** | **39** | **21.7%** |
| **Curse** | Base Game Curses | 24 (24%) | — | 24 | 13.3% |
| **Curse** | Expansion 1 Curses | — | 50 | 50 | 27.8% |
| *Subtotal* | **All Curses** | **24** (24%) | **50** | **74** | **41.1%** |
| **TOTAL** | **Playable Deck** | **100** | **80** | **180** | **100.0%** |

**Additional Physical Box Components:**
* **Base Game Box:** 25 Blank Cards (for custom cards), 2 rubber bands, 6 six-sided dice (d6).
* **Expansion Pack Vol. 1 Box:** 1 Greeting & Rules QR/link card, 14 Alternative-Unit Curse cards (metric vs. imperial duplicates so you swap in your preferred unit system rather than adding both).
* **Deck Customization Rule of Thumb:** Default recommendation is roughly **50% Time Bonuses, 25% Power-Ups, 25% Curses**. Groups should prune infeasible or unwanted curses (e.g., money-spending curses, no-bridge maps, low-Street-View countries, ethical objections) and substitute custom cards using the 25 blanks.

---

### 7.3 Time Bonuses (67 Cards — 8 Tiers)
* **Fixed-Minute Time Bonuses (Red, Orange, Yellow, Green, Blue, Black):**
  * Automatically scale by game size (`Small / Medium / Large`).
  * Only score if **still in the Hider's hand when the round ends**. Discarding a Time Bonus to pay a curse's casting cost removes its minutes permanently.
  * **Whole-Card Discard Rule:** When a curse requires discarding $X$ minutes of time bonuses (e.g., *Express Route*, *Data Leak*, *Prosperous Home*, *Runner*), players **cannot discard part of a time bonus**—cards must be discarded in full, even if that overpays the required minutes.
* **Percentage Time Bonuses (`+5%` Red, `+10%` Orange — Expansion 1):**
  * Scored only at the end of a Hider's round.
  * Worth a percentage of the **Hider's total hiding time excluding all other time bonuses** (i.e., applied to base clock time; **they do NOT stack cumulatively/compound**).

---

### 7.4 Power-Ups (39 Cards — 12 Types)

> **Official "Power-Up" Definition (for Curse Costs like *Shark* and *Zipped Lip*):**
> Per the Expansion 1 Rules PDF, cards officially counted as **power-ups** when paying "Discard a power-up" costs are: `Veto`, `Randomize`, `Duplicate`, `Discard 1 Draw 2`, `Discard 2 Draw 3`, `Discard 3 Draw 4`, `Draw 1 Expand 1` (expand max hand size by 1), and `Draw 2 Expand 2` (expand max hand size by 2). *(Notice Time Trap, Discard Me, Nothing, and Move are grouped in the Power-Ups table but excluded from that explicit list.)*

| Card | Set | Qty | Official Rules & Clarifications |
| :--- | :--- | :---: | :--- |
| **Veto** | Base | 4 | Played in response to a question instead of answering. Inform Seekers you used a Veto; **no answer** is given and **no cards are drawn**. The question **still counts as asked** (future re-asks cost 2×, 3×, etc.). Playable any time during the response window. |
| **Randomize** | Base | 4 | Played in response to a question instead of answering. Seekers must randomly pick (via RNG or dice) a **different unasked question from the same category** (e.g., 10 mi Radar → 50 mi Radar). That new question is asked and answered normally. The original question **does NOT count as asked** (still available at 1× cost later). If the randomized question yields a null answer, that is allowed. |
| **Duplicate** | Base | 2 | Played as an exact copy of **another card (Curse, Power-Up, or Time Bonus)** currently in your hand. The original card remains in your hand and can still be used later. If held at the end of the round, it can copy any **Time Bonus** in your hand, effectively doubling that bonus. |
| **Move** | Base | 1 | **Cannot be played during the Endgame.** When played: (1) your hiding timer **pauses**; (2) Seekers must **freeze** where they are and refrain from asking questions until the move timer expires; (3) you must **immediately discard your entire hand** and **reveal your original transit station** to the Seekers; (4) you receive a relocation window *(see Section 11 for exact S/M/L card-face minutes; community notes report up to 60 min)* to travel by valid transit/foot to a **new transit station** and establish a new Hiding Zone. Once the move timer ends, your hiding clock resumes. *(Expansion 1 ruling: `Discard Me` can pay the hand-discard cost of `Move`.)* |
| **Discard 1, Draw 2** | Base | 4 | Playable any time (as long as you have ≥1 other card to discard). Discard 1 card from hand, then draw and keep 2 new cards. Net hand size change: **0** (since this card leaves your hand too). |
| **Discard 2, Draw 3** | Base | 4 | Playable any time (requires ≥2 other cards to discard). Discard 2 cards from hand, draw and keep 3 new cards. Net hand size change: **0**. |
| **Draw 1, Expand 1** | Base | 2 | Playable any time. Immediately draw and keep **1 card**, and permanently increase your maximum hand size by **+1** for the rest of the round (e.g., 6 → 7, or 8 if two are played). |
| **Discard 3, Draw 4** | Exp 1 | 4 | Playable any time (requires ≥3 other cards to discard). Discard 3 cards from hand, draw and keep 4 new cards. Net hand size change: **0**. |
| **Draw 2, Expand 2** | Exp 1 | 2 | Playable any time. Immediately draw and keep **2 cards**, and permanently increase your maximum hand size by **+2** for the rest of the round. |
| **Time Trap** | Exp 1 | 5 | Placed on any **valid transit station in the official game network** (stations eligible as hiding zones—anywhere on the map) and **revealed to the Seekers**. Leaves your hand as soon as placed. If Seekers **"pass through"** that station—defined as traveling along a transit line that physically passes through the station (rail line for train stations; same side of the road for bus stations)—the Hider is awarded extra time **immediately** *(see Section 11 for exact card-face minute formula; community notes report +10 min per hour untriggered)*. |
| **Discard Me** | Exp 1 | 2 | Discarding this card pays the **entirety of a card's casting cost**, provided that casting cost involves discarding cards (including `Move` and multi-card / hand-discard curses). |
| **Nothing** | Exp 1 | 5 | Deck-dilution "dud" cards (`Nothing :(`) included in Expansion 1 to balance out stronger expansion cards. *(See Section 11 for exact discard/hand-limit wording.)* |

---

## 8. Complete Curse Compendium (All 74 Curses: 24 Base + 50 Expansion 1)

### 8.1 General Curse Mechanics & Official Definitions
* **Casting Costs:** Every curse has a casting cost that must be satisfied *before* playing it—either a card/resource discard, a real-world action/photo by the Hider, a Seeker condition (distance, location, off-transit), a free Seeker question, or a dice roll.
  * *Immediate-Cast Feats:* For curses requiring a real-world Hider feat (e.g., *The Cairn*, *The Ransom Note*), **you cannot begin fulfilling the casting cost if you would otherwise be unable to play a curse**; once the cost is fulfilled, the curse **must be cast immediately**.
* **Concurrency Limit:** You may have multiple curses active simultaneously, **EXCEPT there can NEVER be more than one active curse preventing the Seekers from asking questions or taking transit at a time**. While such a curse is active, you must wait until Seekers clear it (and notify you) before casting another blocker.
* **Standardized Terms (Expansion 1 Official PDF):**
  * **"Off-Transit":** Players have **physically disembarked** their last form of transit **AND that transit vehicle has left the station** (you cannot step off a train while it is stopped at the platform to qualify).
  * **"Frozen":** Seekers cannot make progress on clearing other curses or take any form of transit. If on transit when frozen, they must disembark at the next opportunity and wait out the freeze at that station. They may walk freely for non-game-related reasons, but must resume from the freeze location when the timer ends.
* **Deck Curation:** Remove curses incompatible with your map or group preferences before starting (e.g., *Bridge Troll* if no bridges exist; *Unguided Tourist* in countries with poor Google Street View like Germany; *Impressionable Consumer* / *Egg Partner* if players don't want forced purchases or object on ethical grounds).

---

### 8.2 Alphabetical Compendium of All 74 Curses

#### 1. Curse of The Anonymous Benefactor `[Expansion 1]`
* **Effect:** Seekers must place one dollar/euro/pound (or your country's equivalent) in a public place and confirm that it has been taken by a stranger before asking another question. Seekers cannot speak directly to any strangers about the money.
* **Casting Cost:** Donate money under the same circumstances.
* **Rulebook Notes:** —

#### 2. Curse of The Archaeologist `[Expansion 1]`
* **Effect:** Send the seekers a photo of a building or structure whose age you can verify to within a century. The seekers must find a building or structure (whose age they can also verify) from the same century or earlier before asking another question.
* **Casting Cost:** A standard photo of a building or structure.
* **Rulebook Notes:** “Building or structure” encompasses any manmade objects. To verify the age, you must have at least one credible source that specifically references that object. Partially rebuilt or renovated structures may use their original build date, but fully rebuilt structures (or structures designed to emulate an older structure) may not.

#### 3. Curse of The Bargain Hunter `[Expansion 1]`
* **Effect:** Send the seekers a picture of a discounted price tag (or other written discount) that you found in the real world. They must find an item that is equally (or more) discounted, by percentage, before asking another question.
* **Casting Cost:** A photo of a price tag.
* **Rulebook Notes:** The discount cannot be found online or in a publication; it must be in a store that is selling that item in-person. The discount must be clearly marked as being a discount; it can’t just be an item that happens to be cheaper than normal.

#### 4. Curse of The Bird Guide `[Base Game]`
* **Effect:** You have one chance to film a bird for as long as possible, up to `[S: 5 | M: 10 | L: 15]` minutes straight. If, at any point, the bird leaves the frame, your timer is stopped. The seekers must then film a bird for the same amount of time or longer before asking another question.
* **Casting Cost:** Film a bird.
* **Rulebook Notes:** The bird must be in frame from the moment the video starts. It is considered "in frame" so long as there is any recognizable portion of the bird on camera. The seekers have unlimited attempts to accomplish this.

#### 5. Curse of The Blind Wanderer `[Expansion 1]`
* **Effect:** Seekers must ask their next question at least `[S: 1 | M: 3 | L: 10]` mi / `[S: 2 | M: 5 | L: 15]` km from where they are right now.
* **Casting Cost:** Seekers must be at least `[S: 2 | M: 6 | L: 20]` mi / `[S: 4 | M: 12 | L: 30]` km from you.
* **Rulebook Notes:** —

#### 6. Curse of The Bridge Troll `[Base Game]`
* **Effect:** The seekers must ask their next question from under a bridge.
* **Casting Cost:** Seekers must be at least `[S: 1 | M: 5 | L: 30]` mi / `[S: 2 | M: 10 | L: 50]` km from you.
* **Rulebook Notes:** "Bridge" is defined as any elevated structure, acting as a path, road or railway, intended to be crossed by pedestrians, cars, or other vehicles. All seekers must have some part of their body under some part of the bridge when the next question is asked. If there are no bridges on the game map, this curse should be removed from the deck.

#### 7. Curse of The Cairn `[Base Game]`
* **Effect:** You have one attempt to stack as many rocks on top of each other as you can in a freestanding tower. Each rock may only touch one other rock. Once you have added a rock to the tower, it may not be removed. Before adding another rock, the tower must stand for at least five seconds. If at any point, any rock other than the base rock touches the ground, your tower has fallen. Once your tower falls, tell the seekers how many rocks high your tower was when it last stood for five seconds. The seekers must then construct a rock tower of the same number of rocks, under the same parameters, before asking another question. If their tower falls, they must restart. The rocks must be found in nature, and both teams must disperse the rocks after building.
* **Casting Cost:** Build a rock tower.
* **Rulebook Notes:** You cannot begin fulfilling the casting cost of this curse if you would be otherwise unable to play a curse; once the cost is fulfilled, this curse must be cast immediately. "Found in nature," in this context, does not necessarily mean found in a natural space or untouched by humans; it simply means that you must find the rocks yourself, and cannot buy them.

#### 8. Curse of The Chasm `[Expansion 1]`
* **Effect:** For the next three questions that the seekers ask, they must roll a die. If they roll a 1, 2, 3, or 4, that question is automatically randomized.
* **Casting Cost:** Discard a randomize.
* **Rulebook Notes:** —

#### 9. Curse of The Clone `[Expansion 1]`
* **Effect:** Find a stranger in public and note the following things about them: Do they have long sleeves or short sleeves? Do they have long pants/skirt or short pants/skirt? Do they have glasses or no glasses? Do they have a hat or no hat? Do they have a bag or no bag? The seekers must find a stranger with the same qualities before asking another question.
* **Casting Cost:** Find a stranger.
* **Rulebook Notes:** Long sleeves are defined as sleeves that extend past the elbow, and long pants/skirts are defined as extending past the knee.

#### 10. Curse of The Curious Explorer `[Expansion 1]`
* **Effect:** Seekers must spend at least `[S: 10 | M: 20 | L: 30]` minutes in a museum before asking another question. If there is an entry fee, they may wait in the lobby or directly outside.
* **Casting Cost:** Seekers must be off-transit within 0.5 mi (1 km) of a museum that is open for at least another hour.
* **Rulebook Notes:** “Museum” is anything categorized as a museum by the mapping app you are using. Players may also choose to wait outside if the museum is closed by the time they arrive. “Off-transit” means that players have physically disembarked their last form of transit and that it has left the station (i.e. you cannot temporarily step off a train while it’s stopped to fulfill the condition.)

#### 11. Curse of The Data Leak `[Expansion 1]`
* **Effect:** For the rest of the run, seekers must tell you their route and destination every time they board any form of transit. They may not disembark at any other destination unless forced to.
* **Casting Cost:** Discard `[S: 4 | M: 6 | L: 10]` minutes worth of time bonuses.
* **Rulebook Notes:** “Route” includes start and end destinations and the line of transit (if applicable.) If forced off a route for any reason, the hider must be notified immediately. Players may not discard part of a time bonus; they must discard cards in their entirety. It is possible that players may have to discard more than the required number of minutes in order to pay for this curse.

#### 12. Curse of The Distant Cuisine `[Base Game]`
* **Effect:** Find a restaurant within your zone that explicitly serves food from a specific foreign country. The seekers must visit a restaurant serving food from a country that is an equal or greater distance away before asking another question.
* **Casting Cost:** You must be at the restaurant.
* **Rulebook Notes:** The restaurants used for this curse must explicitly reference a single country or region within a single country in either their name or some other public-facing material such as a menu. If a restaurant associates itself with multiple countries or a region larger than a single country (such as an "Asian" restaurant), it cannot be used for this curse. Distance from a given country is measured from your exact location to the nearest point in that country.

#### 13. Curse of The Divine Blessing `[Expansion 1]`
* **Effect:** For the rest of the round, keep all cards drawn. Hand size limit still applies.
* **Casting Cost:** Discard 3 curses.
* **Rulebook Notes:** —

#### 14. Curse of The Drained Brain `[Base Game]`
* **Effect:** Choose three questions in different categories. The seekers cannot ask those questions for the rest of the run.
* **Casting Cost:** Discard your hand.
* **Rulebook Notes:** This curse may be used (and its price paid) during the time interval between a question and its answer, allowing a player to discard their hand before receiving the reward from a given question. You may not, however, ban the question that has just been asked, even if you have not yet answered it. Questions removed from the game using this curse cannot be asked, even for increased cost.

#### 15. Curse of The Egg Partner `[Base Game]`
* **Effect:** Seekers must acquire an egg before asking another question. This egg is now treated as an official team member of the seekers. If any team members are abandoned or killed (defined as crack, in the egg's case) before the end of your run, you are awarded an extra `[S: 30 | M: 45 | L: 60]` minutes. This curse cannot be played during the endgame.
* **Casting Cost:** Discard two cards.
* **Rulebook Notes:** The egg can be from any type of animal, but it must be a real egg (a chocolate egg or a plastic egg, for example, would not count.) Any visible fracture, however small, counts as killing the egg. If you do not want to buy items during the course of your game, or object to this curse on ethical grounds, this curse should be removed from the deck. For any other curse that requires all seekers to do something, the egg counts as a seeker. For example, Curse of the Lemon Phylactery after this curse has been played would require the egg to have a lemon attached to it.

#### 16. Curse of The Empty Mind `[Expansion 1]`
* **Effect:** Search through the deck and choose any three cards to add to your hand. You must play this curse immediately.
* **Casting Cost:** You cannot draw cards for the rest of the round.
* **Rulebook Notes:** “Immediately” means that this curse never enters your hand; it is played the moment it is chosen. Cards must be chosen before the next question is asked.

#### 17. Curse of The Endless Tumble `[Base Game]`
* **Effect:** Seekers must roll a die at least 100 ft (30 m) and have it land on a 5 or a 6 before they can ask another question. The die must roll the full distance, unaided, using only the momentum from the initial throw and gravity to travel the 100 ft (30 m). If the seekers accidentally hit someone with a die you are awarded a `[S: 10 | M: 20 | L: 30]` minute bonus.
* **Casting Cost:** Roll a die. If it's a 5 or 6, this card has no effect.
* **Rulebook Notes:** 100 ft / 30 m is measured parallel to the ground. The die can, and likely should, be rolled on an inclined surface. If the die is lost or does not land cleanly on one side, it cannot be counted. Any bonuses awarded to the hider should be delivered immediately.

#### 18. Curse of The Express Route `[Expansion 1]`
* **Effect:** Seekers cannot disembark any transit for the next `[S: 10 | M: 20 | L: 30]` minutes, unless they've reached the end of a line.
* **Casting Cost:** Discard at least `[S: 10 | M: 15 | L: 20]` minutes worth of time bonuses.
* **Rulebook Notes:** Players may not discard part of a time bonus; they must discard cards in their entirety. It is possible that players may have to discard more than the required number of minutes in order to pay for this curse.

#### 19. Curse of Featherless Flight `[Expansion 1]`
* **Effect:** Construct a paper airplane. You may practice throwing it, but you get one official attempt to measure how far it flies horizontally. The seekers must construct, throw, and retrieve an airplane from at least the same distance before asking another question.
* **Casting Cost:** Throw and retrieve a paper airplane.
* **Rulebook Notes:** A paper airplane may take any form, but must be constructed entirely from paper. The paper airplane may be thrown from a height in order to achieve extra lateral distance.

#### 20. Curse of The 5-Minute King `[Expansion 1]`
* **Effect:** Remove all 5-minute bonuses from the deck for the rest of your run. After doing so, you must reshuffle the deck.
* **Casting Cost:** Discard two 5-minute bonus cards.
* **Rulebook Notes:** —

#### 21. Curse of The Freewheeler `[Expansion 1]`
* **Effect:** The next three questions that the seekers ask must be asked while on a moving form of transit.
* **Casting Cost:** Seekers must be at least `[S: 2 | M: 5 | L: 50]` mi / `[S: 4 | M: 8 | L: 80]` km from you.
* **Rulebook Notes:** —

#### 22. Curse of The Gambler's Feet `[Base Game]`
* **Effect:** For the next `[S: 20 | M: 40 | L: 60]` minutes, seekers must roll a die before they take any steps in any direction. They may take that many steps before rolling again.
* **Casting Cost:** Roll a die. If it's an even number, this curse has no effect.
* **Rulebook Notes:** The die rolled for this curse must be a d6. If there are multiple seekers, seekers may choose to roll independently or have one die dictate steps for all seekers at once; either is acceptable. If seekers accidentally take extra steps, they should stop and roll the die retroactively until they have made up for all the unaccounted steps. Seekers cannot take unaccounted steps on purpose, except in situations where it would be unsafe to not take extra steps (such as crossing a busy road.)

#### 23. Curse of The Gilded Inquiry `[Expansion 1]`
* **Effect:** Secretly choose one question. If the seekers ask that question after this curse is played, the question is automatically vetoed and you instantly draw and keep three extra cards.
* **Casting Cost:** The seekers' next question is free.
* **Rulebook Notes:** “Vetoed” in this case should be treated identically to a veto card being played; the question is not answered, no reward is given, and it is removed from the game for the rest of the round.

#### 24. Curse of The Grass-Toucher `[Expansion 1]`
* **Effect:** The next question that the seekers ask must be asked at least 250 ft (75 m) from any named street (on Google Maps). As always, no trespassing.
* **Casting Cost:** This curse must be cast at least 250 ft (75 m) from any named street.
* **Rulebook Notes:** —

#### 25. Curse of The Hidden Hangman `[Base Game]`
* **Effect:** Before asking another question or boarding another form of transportation, seekers must beat the hider in a game of hangman. To play, the hider chooses a 5-letter word, and the game ends after either a correct word guess or 7 wrong letter guesses (head, body, two arms, two legs, and a hat). The hider must respond to all queries within 30 seconds. The seekers cannot challenge the hider for 10 minutes after a loss. After `[S: 1 | M: 2 | L: 3]` losses, the seekers must wait 10 more minutes and then the curse is cleared.
* **Casting Cost:** Discard 2 cards.
* **Rulebook Notes:** The chosen five-letter word must be a real word, found in a dictionary, in the language that the game is being played in. You cannot, for example, use a French word if all players only speak English. If the hider ever fails to respond to a query in 30 seconds, this curse is instantly cleared.

#### 26. Curse of The Hide-And-Seek-Ception `[Expansion 1]`
* **Effect:** All seekers but one must close their eyes. Without discussion, the remaining seeker must go somewhere at least 1,000 ft (300 m) away and not within direct eyeshot in any direction. The other seekers must find them, without asking them for any information, before asking another question.
* **Casting Cost:** The seekers must be off-transit, at least 1,000 ft (300 m) from a transit station.
* **Rulebook Notes:** The hiding seeker may call or text the other seeker(s) when they are in position, but no more communication is allowed. “Off-transit” means that players have physically disembarked their last form of transit and that it has left the station (i.e. you cannot temporarily step off a train while it’s stopped to fulfill the condition.)

#### 27. Curse of The Impenetrable Fog `[Expansion 1]`
* **Effect:** For the next hour, any time the seekers reach a street intersection, they must assign each direction to a number on their die. They may assign a direction to multiple numbers, but each direction must be assigned to at least one. Then, they roll the die to see what direction to go.
* **Casting Cost:** Roll a die. If it's odd, this curse has no effect.
* **Rulebook Notes:** “Intersection” here is defined as any point along a named path or street (i.e. has a name on whatever mapping app you choose to use) where the player has an opportunity to turn onto one or more different named paths or streets. If there are somehow more than six divergent paths, a random number generator can be used instead of a die.

#### 28. Curse of The Impressionable Consumer `[Base Game]`
* **Effect:** Seekers must enter and gain admission (if applicable) to a location or buy a product that they saw an advertisement for before asking another question. This advertisement must be found out in the world, and must be at least 100 ft (30 m) from the product or location itself.
* **Casting Cost:** The seekers' next question is free.
* **Rulebook Notes:** Any object or display whose primary purpose is to raise awareness of a product, service, or business counts as an advertisement. If the advertisement is for a specific service, such as a massage, the seekers must pay for and receive the service advertised. If the advertisement is for a location but not a specific service, such as an amusement park, the seekers must enter that location. Locations that are not private businesses, such as a public park, do not count. If you do not want to be forced to potentially spend money to fulfill this curse, it should be removed from the deck.

#### 29. Curse of The Jammed Door `[Base Game]`
* **Effect:** For the next `[S: 0.5 | M: 1 | L: 3]` hours, whenever the seekers want to pass through a doorway into a building, business, train, or other vehicle, they must first roll 2 dice. If they do not roll a 7 or higher, they cannot enter that space (including through other doorways.) Any given doorway can be re-attempted after `[S: 5 | M: 10 | L: 15]` minutes.
* **Casting Cost:** Discard two cards.
* **Rulebook Notes:** Seekers must roll two d6 dice. Dice can only be rolled to enter a doorway once the doorway is visible to the seekers. For example, if you are attempting to roll to enter a train, you cannot roll the dice before the train arrives; you must be able to see the train door first. Doorways within a building that lead to other parts of the same building, such as a store within a train station, do not need to pass a dice check. If there is any reasonable dispute as to whether something counts as a separate building, err on the side of doing a dice check. If the curse expires while a doorway is on cooldown, that cooldown also immediately expires.

#### 30. Curse of The Labyrinth `[Base Game]`
* **Effect:** Spend up to `[S: 10 | M: 20 | L: 30]` minutes drawing a solvable maze and send a photo of it to the seekers. You cannot use the internet to research maze designs. The seekers must solve the maze before asking another question.
* **Casting Cost:** Draw a maze.
* **Rulebook Notes:** "Solvable," in this context, refers to a conventional solution to the maze—you must be able to draw an unbroken line from the start of the maze to the end of the maze. Your time limit begins from the moment you draw your first line; time spent gathering materials does not count. You may discard your maze and start drawing a new maze at any point, but you cannot restart your timer. You may not consult the internet or any other materials when drawing your maze; it must come entirely from your own head.

#### 31. Curse of The Landline `[Expansion 1]`
* **Effect:** For the next two hours, seekers may only use their phone for game-related purposes while it is charging via a wall outlet.
* **Casting Cost:** Seekers must be at least `[S: 2 | M: 5 | L: 50]` mi / `[S: 4 | M: 8 | L: 80]` km from you.
* **Rulebook Notes:** —

#### 32. Curse of The Lemon Phylactery `[Base Game]`
* **Effect:** Before asking another question, the seekers must each find a lemon and affix it to their outermost layer of their clothes or skin. If, at any point, one of these lemons is no longer touching a seeker, you are awarded `[S: 30 | M: 45 | L: 60]` minutes. This curse cannot be played during the endgame.
* **Casting Cost:** Discard a power-up.
* **Rulebook Notes:** The lemon must be a real lemon. It can be affixed using any means, but must be constantly touching the seeker's skin or clothes. Once the lemon falls, the hider should be informed of their bonus immediately.

#### 33. Curse of The Long Shot `[Expansion 1]`
* **Effect:** Once this curse is cast, the seekers have five minutes to provide one guess as to what transit station you are centered at. If they are correct, you must tell them so. If they are incorrect, they are frozen for `[S: 18 | M: 27 | L: 45]` minutes.
* **Casting Cost:** Seekers must be within `[S: 2 | M: 5 | L: 50]` mi / `[S: 3 | M: 8 | L: 80]` km of you.
* **Rulebook Notes:** When seekers are “frozen,” they cannot make progress on clearing other curses or take any form of transit. If they are currently on transit when they become frozen, they must disembark at the next opportunity and wait out the rest of their freeze period at that station. Players may walk around freely while frozen for non-game-related reasons, but must resume from the place where they were frozen when the freeze period concludes.

#### 34. Curse of The Luxury Car `[Base Game]`
* **Effect:** Take a photo of a car. The seekers must take a photo of a more expensive car before asking another question.
* **Casting Cost:** A photo of a car.
* **Rulebook Notes:** You must be able to identify the car in question when sending the photo, and the seekers must agree that it is, in fact, the car that you claim it is. Use the MSRP of the car, factoring in its year of production, and disregarding any add-ons or modifications that may have been paid for. (For example: upgrades to the car's interior, special tires, custom colors, etc.) The photo sent to the seekers must include enough of the car for it to be identifiable. All of these rules also apply to the car found by the seekers. If you cannot confirm a car's exact production year or exact model, both sides must come to a consensus on which model and year to use for determining price.

#### 35. Curse of The Mediocre Travel Agent `[Base Game]`
* **Effect:** Choose any publicly-accessible place within `[S: 0.25 | M: 0.25 | L: 0.50]` mi / `[S: 0.5 | M: 0.5 | L: 1]` km of the seekers' current location. They cannot currently be on transit. They must go there, and spend at least `[S: 5 | M: 5 | L: 10]` minutes there, before asking another question. They must send you at least three photos of them enjoying their vacation, and procure an object to bring you as a souvenir. If this souvenir is lost before they can give it to you, you are awarded an extra `[S: 30 | M: 45 | L: 60]` minutes.
* **Casting Cost:** Their vacation destination must be further from you than their current location.
* **Rulebook Notes:** "Publicly accessible" in this context follows the same rules as "publicly accessible" in the context of hiding spots. The destination does not need to be a single point; it can be a small general area like a park or store. The souvenir can be literally any physical object. It does not need to be with the seekers at all times, but it must be with them at the moment that the hider is caught.

#### 36. Curse of The Mind Meld `[Expansion 1]`
* **Effect:** On the count of three, any two seekers say any word at the same time. Assuming they're not the same word, they must wait `[S: 1 | M: 3 | L: 5]` minutes, and both seekers say a new word that they believe to be the midpoint between the last two words. You may not say any words that have already been said, or do anything at all to indicate what word you will say next. Seekers may not ask another question until they both say the same word.
* **Casting Cost:** Discard a card.
* **Rulebook Notes:** —

#### 37. Curse of The Non-Dominant Hand `[Expansion 1]`
* **Effect:** For the next `[S: 30 | M: 45 | L: 60]` minutes, seekers may not use their dominant hand for any game-related task. That includes using their phone, completing a challenge, or writing anything on a map. If you're ambidextrous, choose a hand.
* **Casting Cost:** Discard a card.
* **Rulebook Notes:** —

#### 38. Curse of The Okaihau Express `[Expansion 1]`
* **Effect:** Seekers must record and send a video of themselves singing the full, memorized lyrics of Okaihau Express by Peter Cape — without any outside support — before asking another question. It is up to you, however, to prove if they have made a mistake.
* **Casting Cost:** Discard three time bonuses.
* **Rulebook Notes:** The full lyrics are included in [Section 8.3](#83-appendix-official-lyrics-of-okaihau-express-by-peter-cape) below (per Expansion 1 Rules PDF pp. 6–7).

#### 39. Curse of The Open Mind `[Expansion 1]`
* **Effect:** You no longer have a hand size limit.
* **Casting Cost:** Discard your hand.
* **Rulebook Notes:** —

#### 40. Curse of The Oracle `[Expansion 1]`
* **Effect:** Seekers must flip a coin and predict its outcome while it is in the air. If they are correct, they do it again. If they are wrong, they must wait `[S: 1 | M: 3 | L: 5]` minutes. They may not ask another question until they get it correct three times in a row.
* **Casting Cost:** Discard two cards.
* **Rulebook Notes:** —

#### 41. Curse of The Overflowing Chalice `[Base Game]`
* **Effect:** For the next three questions, you may draw (not keep) an additional card when drawing from the hider deck.
* **Casting Cost:** Discard a card.
* **Rulebook Notes:** Matching questions become draw 4, keep 1. Measuring questions become draw 4, keep 1. Thermometer questions become draw 3, keep 1. Radar questions become draw 3, keep 1. Photo questions become draw 2, keep 1. Tentacle questions become draw 5, keep 2.

#### 42. Curse of The Passenger Princess `[Expansion 1]`
* **Effect:** The hider selects one seeker to be the passenger princess for the next `[S: 30 | M: 45 | L: 60]` minutes. The other seeker is the driver. The passenger princess is not permitted to carry their own belongings, do any research, hold any maps, or discuss the game in any way. They may be involved in clearing curses if instructed to do so.
* **Casting Cost:** Discard two cards.
* **Rulebook Notes:** If there are more than two seekers, there is still only one passenger princess. If there is only one seeker, this card cannot be played. The passenger princess may speak to the other seeker(s) as normal, but must effectively act as though the game does not exist and cannot provide any substantive commentary that could help the other players in any way.

#### 43. Curse of The Plagued Word `[Expansion 1]`
* **Effect:** For the next `[S: 1 | M: 1 | L: 2]` hours, asking a question creates a `[S: 0.25 | M: 1 | L: 5]` mi / `[S: 0.5 | M: 2 | L: 8]` km radius where questions cannot be asked until this curse expires.
* **Casting Cost:** Seekers must be at least `[S: 1 | M: 3 | L: 25]` mi / `[S: 2 | M: 6 | L: 40]` km from you.
* **Rulebook Notes:** —

#### 44. Curse of The Planespotter `[Expansion 1]`
* **Effect:** The seekers must take a photo of an airplane and send it to the hider before asking another question.
* **Casting Cost:** Seekers must be within 10 mi (15 km) of a commercial airport.
* **Rulebook Notes:** —

#### 45. Curse of The Pomologist `[Expansion 1]`
* **Effect:** Send the seekers a photo of a fruit, along with a link to its corresponding Wikipedia page. They must find the same type of fruit before asking another question.
* **Casting Cost:** A photo of a fruit.
* **Rulebook Notes:** Specificity is defined by the title of the Wikipedia page (e.g. “Golden Delicious” is a variety of apple that has a Wikipedia page, so finding a Golden Delicious apple would require the seekers to do the same. “Summerset” is a variety of apple that does not have a Wikipedia page, so you could send the Wikipedia page for “apple” and the seekers could respond with anything that would fall under the category of “apple.”) You cannot create a Wikipedia page.

#### 46. Curse of The Pong Champion `[Expansion 1]`
* **Effect:** Throw a die into a container (maximum 6 in / 15 cm in diameter) from any distance you choose. You have three attempts. Seekers must throw a die into a container from the same horizontal distance before asking another question, but must wait `[S: 1 | M: 3 | L: 5]` minutes between attempts.
* **Casting Cost:** Successfully land the die in three attempts.
* **Rulebook Notes:** Players may not practice or solicit any external support from people outside the game. The hider attempt follows the same parameters as the seeker attempt. The dice must come to rest in the cup; if they enter but bounce out, they are not scored.

#### 47. Curse of The Post Office `[Expansion 1]`
* **Effect:** Seekers must successfully mail a letter with their next question in it to your home address before asking another question.
* **Casting Cost:** Seekers must be within 0.5 mi (1 km) of a post office that is open for the next hour. You must provide them your home address.
* **Rulebook Notes:** After the letter has been mailed, they may also use any other form of communication to ask you the question.

#### 48. Curse of The Prophet `[Expansion 1]`
* **Effect:** Rearrange the top ten cards of the deck in any order you choose.
* **Casting Cost:** Discard two cards.
* **Rulebook Notes:** —

#### 49. Curse of The Prosperous Home `[Expansion 1]`
* **Effect:** Expand the radius of your hiding zone by 50%.
* **Casting Cost:** Discard at least `[S: 10 | M: 15 | L: 20]` minutes worth of time bonuses.
* **Rulebook Notes:** Players may not discard part of a time bonus; they must discard cards in their entirety. It is possible that players may have to discard more than the required number of minutes in order to pay for this curse.

#### 50. Curse of The Queue `[Expansion 1]`
* **Effect:** Seekers may not ask another question until they've waited in line for at least five minutes. They may wait in different lines, but they cannot wait in the same line more than once. They may not let people cut in front of them in line, and lines must have at least two people when they enter them.
* **Casting Cost:** You must currently be in line somewhere.
* **Rulebook Notes:** Players are considered no longer in line once there are no more people in front of them.

#### 51. Curse of The Quill `[Expansion 1]`
* **Effect:** Before asking another question, the seekers must spell out the name of the category they intend to use (e.g. PHOTO or MATCHING) by sending photos of handwritten letters they've found in the world. The letters do not all need to be found in the same place, but they must be created by other people and not printed by any kind of machine. They cannot use a letter twice.
* **Casting Cost:** Seekers must be at least 500 ft (150 m) from any transit station.
* **Rulebook Notes:** The category words are: `MATCHING`, `MEASURING`, `RADAR`, `THERMOMETER`, `PHOTO`, `TENTACLES`. There must be reasonable evidence to suggest that a handwritten letter was written directly on the surface by a person (with a pencil, pen, marker, paintbrush, spray can, chalk, etc.) and not printed.

#### 52. Curse of The Ransom Note `[Base Game]`
* **Effect:** The next question that the seekers ask must be composed of words and letters cut out of any printed material. The question must be coherent and include at least 5 words.
* **Casting Cost:** Spell out "ransom note" as a ransom note (without using this card).
* **Rulebook Notes:** You cannot begin fulfilling the casting cost of this curse if you would be otherwise unable to play a curse; once the cost is fulfilled, this curse must be cast immediately. The printed material cannot be printed by the seekers; the letters should be gathered from magazines, newspapers, or any other material that the seekers encounter in the wild. "Coherence" in this context does not necessarily mean complete sentences, but the hider should be able to discern the meaning of the question without further clarification. You may use easy-to-understand abbreviations for certain words (such as a "2" instead of "to.") If the question requires additional context outside of the basic sentence itself, this context does NOT need to be provided in the form of a ransom note. For example, if you are asking a thermometer question, you can simply ask something along the lines of, "Went 10 km. Hotter/colder?" Any information about where you started and ended the thermometer can be provided as normal, in the form of a location pin or text.

#### 53. Curse of The Rewind `[Expansion 1]`
* **Effect:** Seekers must ask their next question from the exact place they asked their last question.
* **Casting Cost:** The last question must have been asked during the end game.
* **Rulebook Notes:** It is the responsibility of the hider to keep track of where the last question was asked (and therefore where the seekers must return before asking their next question.)

#### 54. Curse of The Right Turn `[Base Game]`
* **Effect:** For the next `[S: 20 | M: 40 | L: 60]` minutes the seekers can only turn right at any street intersection. If at any point, they find themselves in a dead end where they cannot continue forward or turn right for another 1,000 ft (300 m) they may do a full 180. A right turn is defined as a road at any angle that veers to the right of the seekers.
* **Casting Cost:** Discard a card.
* **Rulebook Notes:** This curse only applies to street intersections, meaning the intersection between two roads intended for cars (or the pedestrian sidewalks along those roads.) This curse would not have any effect indoors, or in an area where there are no streets.

#### 55. Curse of The Runner `[Expansion 1]`
* **Effect:** For the next `[S: 30 | M: 45 | L: 60]` minutes, the seekers are only allowed to run or be still. They may not walk.
* **Casting Cost:** Discard `[S: 4 | M: 6 | L: 10]` minutes worth of time bonuses.
* **Rulebook Notes:** “Running” is defined as a gait that does not have a double-support phase (i.e. both feet cannot be touching the ground at the same time.) If players want to be still and place both feet on the ground simultaneously, they must do so for 5 seconds or longer. Players may not discard part of a time bonus; they must discard cards in their entirety. It is possible that players may have to discard more than the required number of minutes in order to pay for this curse.

#### 56. Curse of The Seabird `[Expansion 1]`
* **Effect:** Seekers must photograph a bird within 10 ft (3 m) of a body of water. If, after `[S: 30 | M: 45 | L: 60]` minutes, no bird has been photographed, this curse is automatically cleared.
* **Casting Cost:** Seekers must be off-transit within 0.5 mi (1 km) of a natural body of water.
* **Rulebook Notes:** “Body of water” can be natural or manmade, but must be large enough to be visible on the mapping app you are using. “Off-transit” means that players have physically disembarked their last form of transit and that it has left the station (i.e. you cannot temporarily step off a train while it’s stopped to fulfill the condition.)

#### 57. Curse of The Seventh Seal `[Expansion 1]`
* **Effect:** Your current hiding time, excluding bonuses, is doubled. All remaining time this run is not doubled.
* **Casting Cost:** Discard six curses.
* **Rulebook Notes:** —

#### 58. Curse of The Shark `[Expansion 1]`
* **Effect:** For the next `[S: 30 | M: 45 | L: 60]` minutes, the seekers are not allowed to stop walking for any reason.
* **Casting Cost:** Discard a power-up.
* **Rulebook Notes:** Power-ups include veto, randomize, duplicate, discard 1 draw 2, discard 2 draw 3, discard 3 draw 4, expand maximum hand size by 1, and expand maximum hand size by 2.

#### 59. Curse of The Shrewd Critic `[Expansion 1]`
* **Effect:** Without using the internet, the seekers must find and visit a location (going inside or immediately outside) that has at least a 4.3 star average rating on Google Maps before asking another question. If their guess was wrong, they must wait `[S: 2 | M: 5 | L: 10]` minutes before guessing another location. They cannot be on transit when submitting a guess.
* **Casting Cost:** Seekers must be currently off-transit within 500 ft (150 m) of a location that has at least a 4.3 star average rating on Google Maps.
* **Rulebook Notes:** If the guessed location does not have a Google pin or any reviews, seekers may make another guess immediately. “Off-transit” means that players have physically disembarked their last form of transit and that it has left the station (i.e. you cannot temporarily step off a train while it’s stopped to fulfill the condition.)

#### 60. Curse of The Sniper `[Expansion 1]`
* **Effect:** Send the seekers a photo you've taken of them. Upon receiving this curse, they have 60 seconds to take a photo of you and end your run. If they fail, draw and keep five cards. You no longer have a maximum hand size.
* **Casting Cost:** A photo of the seekers.
* **Rulebook Notes:** All seekers must be visible in the photo provided. The 60 seconds begins from the moment the curse and photo are delivered.

#### 61. Curse of The Soothsayer `[Expansion 1]`
* **Effect:** For the rest of the round, you may choose to predict the next question after each question is asked. If you are right, you earn triple rewards. If you are wrong, you earn no reward.
* **Casting Cost:** Discard a curse.
* **Rulebook Notes:** “Triple rewards” means that the reward is earned three times in succession, not all at once (i.e. a radar question would have you draw two, keep one, draw two, keep one, draw two, keep one.)

#### 62. Curse of Spotty Memory `[Base Game]`
* **Effect:** For the rest of the run, one random category of questions will be disabled at all times. After this curse is played, seekers must roll a die to determine the category of questions to be disabled. This category remains disabled until the next question is asked, at which point a die is rolled again to choose a new category. The same category can be disabled multiple times in a row.
* **Casting Cost:** Discard a time bonus.
* **Rulebook Notes:** The seekers should assign die numbers to each category before their first roll. For small-sized games, which only include five categories of questions, a six would result in a reroll.

#### 63. Curse of The Strider `[Expansion 1]`
* **Effect:** Walk or run any total distance over the course of 30 minutes. The seekers must travel that same distance together, on foot before asking another question (e.g. the hider runs 3 miles, the seekers must each walk/run 3 miles.)
* **Casting Cost:** Travel a distance on foot.
* **Rulebook Notes:** —

#### 64. Curse of The Strongman `[Expansion 1]`
* **Effect:** One hider completes as many push-ups as they can over the course of 15 minutes. They may use any standard of push-up (i.e. using knees, chest touches ground, chest touches fist, etc.) The seekers must collectively do this many push-ups of the same standard before asking another question.
* **Casting Cost:** Do X push-ups.
* **Rulebook Notes:** —

#### 65. Curse of The Tiny Home `[Expansion 1]`
* **Effect:** All time bonus cards held at the end of this round are worth 50% extra.
* **Casting Cost:** The radius of your hiding zone is halved. This curse cannot be played during the endgame.
* **Rulebook Notes:** This curse cannot be played if the hider would be outside their new zone once the curse takes effect; it must be played within a half radius of the station.

#### 66. Curse of The Trickster `[Expansion 1]`
* **Effect:** You may lie — or provide a false photo — for one of the next three questions that the seekers ask. As always, you must send a photo of this curse when cast.
* **Casting Cost:** Discard a curse.
* **Rulebook Notes:** You are not required to lie after playing this curse; you may choose to answer the next three questions truthfully.

#### 67. Curse of The Unguided Tourist `[Base Game]`
* **Effect:** Send the seekers an unzoomed Google Street View image from a street within 500 ft (150 m) of where they are now. The shot has to be parallel to the horizon and include at least one human-built structure other than a road. Without using the internet for research, they must find what you sent them in real life before they can use transportation or ask another question. They must send a picture to the hiders for verification.
* **Casting Cost:** Seekers must be outside.
* **Rulebook Notes:** The human-built structure in question cannot be any part of a road, including curbs or sidewalks. If you are playing in a country or area with highly limited Google Street View coverage (such as Germany), this curse should be removed from the deck.

#### 68. Curse of The Untethered Spirit `[Expansion 1]`
* **Effect:** You may move freely within your hiding zone during this round's endgame.
* **Casting Cost:** The tracker is reversed.
* **Rulebook Notes:** —

#### 69. Curse of The Urban Explorer `[Base Game]`
* **Effect:** For the rest of the run seekers cannot ask questions when they are on transit or in a train station.
* **Casting Cost:** Discard 2 cards.
* **Rulebook Notes:** Any pending questions that were asked on transit before this curse was played must still be answered. Questions can still be asked outside of transit stations, but seekers cannot be on a platform or in any building associated with the transit station when asking questions.

#### 70. Curse of The U-Turn `[Base Game]`
* **Effect:** The seekers must disembark their current mode of transportation at the next station (as long as that station is served by another form of transit in the next `[S: 0.5 | M: 0.5 | L: 1]` hours.)
* **Casting Cost:** Seekers must be heading the wrong way. (Their next station is further from you than they are.)
* **Rulebook Notes:** "Next station," in this context, refers to the next station that the seekers' current mode of transit will stop at; if there are stops along the line that their current route will skip, those should be disregarded. If you are not sure whether the seekers are on transit, or whether their route will stop at a particular station, you may ask them for that information. If there is any ambiguity, you should tell them what you believe their next station is when this curse is cast to confirm that you didn't misread your tracker. Even if the seekers' current mode of transit would eventually bring them closer to you, this curse may still be played so long as their next station is further; a line that heads in your direction but temporarily curves away is a particularly advantageous situation for this curse.

#### 71. Curse of The Void `[Expansion 1]`
* **Effect:** For the next three questions that the seekers ask, roll a die. If you roll a 1, 2, 3, or 4, that question is automatically vetoed.
* **Casting Cost:** Discard a veto.
* **Rulebook Notes:** —

#### 72. Curse of Water Weight `[Base Game]`
* **Effect:** Seekers must acquire and carry at least 2 liters of liquid per seeker for the rest of your run. They cannot ask another question until they have acquired the liquid. The water may be distributed between seekers as they see fit. If the liquid is lost or abandoned at any point after acquisition, the hider is awarded a `[S: 30 | M: 30 | L: 60]` minute bonus.
* **Casting Cost:** Seekers must be within 1,000 ft (300 m) of a body of water.
* **Rulebook Notes:** Any liquid already traveling with the seekers at the time that this curse is played (e.g. water bottles) does not count. The liquid can be in any number of containers, and can be passed back and forth between seekers at any time. The liquid can be set down when the seekers are stationary or on transit, but it is considered "abandoned" once it is no longer within 3 meters (10 feet) of any seeker. The hider must be informed of their bonus immediately. "Body of water" within this context does not necessarily mean natural, but it cannot be a pool and must be large enough to be marked on the map.

#### 73. Curse of The Zipped Lip `[Expansion 1]`
* **Effect:** Seekers can only communicate to one another through gestures and closed-mouth non-word sounds for the next `[S: 10 | M: 20 | L: 30]` minutes. They can speak to other people, but cannot speak or write any message intended for another seeker.
* **Casting Cost:** Discard a power-up.
* **Rulebook Notes:** Power-ups include veto, randomize, duplicate, discard 1 draw 2, discard 2 draw 3, discard 3 draw 4, expand maximum hand size by 1, and expand maximum hand size by 2.

#### 74. Curse of The Zoologist `[Base Game]`
* **Effect:** Take a photo of a wild fish, bird, mammal, reptile, amphibian, or bug. The seekers must take a picture of a wild animal in the same category before asking another question.
* **Casting Cost:** A photo of an animal.
* **Rulebook Notes:** "Bug" in this context refers to any insect, arachnid, diplopoda, chilopoda, or anything else that would be colloquially and commonly referred to as a "bug." "Wild" in this context means undomesticated and not kept in human captivity, including large-scale outdoor instances of captivity, such as farms or sanctuaries. The photo must include enough of the animal that it is recognizable within its category. If there is any dispute as to an animal's classification, defer to Wikipedia. Animals outside of any of these categories (such as crustaceans) cannot be used for this curse.

---

### 8.3 Appendix: Official Lyrics of *Okaihau Express* by Peter Cape
*(Verbatim from Expansion Pack Vol. 1 Additional Reference Rules, pages 6–7, for **Curse of The Okaihau Express**)*

> She starts out from Otiria, the smallest train you’ve seen
> This is the Okaihau Express
> An engine and a guardsvan with a carriage in between
> This is the Okaihau Express
> The driver doesn’t worry if he takes the journey slow
> Driving the Okaihau Express
> He’s got all day to do it in and 30 miles to go
> Driving the Okaihau Express
>
> She was goin’ round the bend doin’ 10 miles an hour
> The whistle began to shriek
> Well she caught that bull in the middle of the brisket
> And the engine smelled of steak for a week
> There’s puppies in an apple box, pippies in a sack
> Riding the Okaihau Express
> But no-one knows the difference when they’re drippin’ from the rack
> Riding the Okaihau Express
>
> She stops at lake Omapere, to take some water in
> This is the Okaihau Express
> The fireman takes a bucket, the driver takes a swim
> This is the Okaihau Express
> Okaihau to Otiria, it’s just a single track
> This is the Okaihau Express
> You can’t turn it at the terminus, you just reverse her back
> This is the Okaihau Express

---

## 9. Experimental Game Designs & Official Variants

### 9.1 Playing With Two Teams of Seekers
Competing Seeker teams race to find the same Hider. Scores are based on **seeking time** rather than hiding time, using one of two scoring formats:

1. **Points Format (Neutral Hider):**
   * Each round is worth **1 point**; the Seeker team with the fastest seeking time wins the point.
   * Because the Hider is guaranteed not to score, the Hider acts as a **neutral administrator** and splits the Hider Deck between the two Seeker teams.
   * When a Seeker team asks a question, the Hider draws cards and awards them to the **opposing Seeker team**.
   * **Seeker-vs-Seeker Sabotage:** Seeker teams track each other and cast curses on one another; Time Bonuses **subtract time** from the holding team's final seeking time.
   * **Deck Adjustments:** Remove **Veto** and **Randomize** power-ups. Remove/modify curses whose casting costs reference Seekers' distance from the Hider (since the rival Seeker team doesn't know the Hider's location). Custom seeker-oriented curses/power-ups are encouraged.
   * Roles rotate after each round so each team takes a turn as the neutral Hider.

2. **Lowest Overall Seeking Time Format (Active Hider):**
   * Winner is the team with the **single fastest seeking time in any round**.
   * The Hider retains an incentive to pick a hard spot and slow both teams down, keeps full control of the **Hider Deck**, and may cast curses against either Seeker team.
   * Seeker teams **do not interact**, do not track each other, and cannot sabotage each other—purely a head-to-head race.

### 9.2 Playing With Cars (or On Foot)
Designed for hometowns lacking sufficient public transit:
* **Map Setup:** Define hard map borders carefully (ambiguity about valid areas increases without a transit graph).
* **Hiding Zones — Street Terminus Anchor:** Instead of a transit station, choose a **street terminus** (the point where one street ends, either at an intersection with another street or a dead end) to act as the circle's center and substitute for all station-based references (photos taken outside the station, station name length, etc.).
* **Questions:** Most questions work as normal; ignore any questions referencing transit frequency.
* **Curses:** Moving cars count as **"on transit"**—curses forbidden while Seekers are on transit cannot be played while Seekers are in a moving car, and transit-banning/restricting curses apply to cars.

### 9.3 Global Hide and Seek
An experimental/unbalanced "don't actually do this unless you're crazy" global ruleset:
* **Stations:** Define general eligibility parameters rather than listing networks (e.g., *"commercial airports serving ≥100,000 passengers annually"* and *"non-metro train stations"*).
* **Time Scale:** **24-hour hiding period**; all scalable Large-scale time bonuses, penalties, and limits **multiplied by 5×**.
* **Custom Curses & Questions:** Replace small-scale task curses (like *The Cairn*) with global-scale challenges; expand questions to Hemisphere / Continent / Country (Matching), Equator / National Capital (Measuring), larger Radars/Thermometers, and larger Tentacles.

---

## 10. Existing Digital Ecosystem & Companion Tools

| Tool | URL | What It Does | Gaps / Limitations for Friends |
| :--- | :--- | :--- | :--- |
| **lifack.ch** | `https://www.lifack.ch/` | Complete Base Game digital rulebook, clickable Investigation Book checklist (tracks asked questions), and client-side Hider Deck simulator (draw/keep/discard/duplicate/hand limit). | Single-player local browser state (no multiplayer sync, no timers, no GPS/map, no Expansion 1 cards in the simulator, no Q&A messaging/photo verification). |
| **JetLagHideAndSeek Map Generator** | `taibeled.github.io/JetLagHideAndSeek` | Open-source Overpass/OpenStreetMap geospatial solver supporting 48+ questions, Radar/Thermometer/Tentacles/Matching/Measuring polygon shading, **Hider Mode** auto-answering, and shareable game-state URLs. | Focused purely on map elimination—no integrated Hider Deck, no game-phase state machine (Hiding → Seeking → Endgame detection), no live Seeker GPS tracker, no curse timers/dice/hangman. |
| **Everyday Tools Currently Juggled** | Apple Find My, Google Maps, WhatsApp/iMessage, Notes/Paper, Physical Cards & Dice | Players currently bounce across 4–6 separate apps while commuting, causing manual distance-measurement errors, forgotten response timers, delayed GPS updates, and messy group chats. | High cognitive & logistical overhead—the exact friction a unified companion app can eliminate. |

---

## 11. Known Gaps / Unverified Physical Card-Face Details

Because the Scribd rulebook (`https://www.scribd.com/document/937613966/Jet-Lag-Hide-Seek-Rulebook`) was gated behind an anti-bot `Client Challenge`, the following three minor physical card-face details could not be verified verbatim from official print files and should be confirmed (or made configurable) before hard-coding into an app:

1. **Exact `Move` Power-Up Relocation Timers (S / M / L):**
   * Confirmed from `lifack.ch`: Playing `Move` pauses the Hider's clock, freezes Seekers, discards the Hider's entire hand (unless paid with `Discard Me`), reveals the Hider's original station, and grants a size-scaled window to establish a new zone (cannot be used in Endgame).
   * Unverified verbatim: The exact minute numbers printed on the physical card for Small / Medium / Large (community discussions cite up to **60 minutes** for Large, roughly 10 / 20 / 60 min).
2. **Exact `Time Trap` Bonus Formula (S / M / L):**
   * Confirmed from Expansion 1 Official PDF: Placed on any valid game-network transit station (leaves hand immediately), publicly known to Seekers, and awards immediate bonus time if Seekers pass through that station along a rail line or same side of a bus road.
   * Unverified verbatim: The exact bonus values/scaling printed on the card face (community discussions report **+10 minutes per hour** the trap sits untriggered, or 0 if never triggered).
3. **`Nothing` Card Face Wording (Expansion 1):**
   * Confirmed from Sheet 1 & community sources: 5 copies in Expansion 1 acting as deck-dilution duds (`Nothing :(`).
   * Unverified verbatim: Exact printed text regarding whether `Nothing` can be freely discarded or counts as valid discard fodder for curses requiring generic card discards (like `Discard 2 cards`).
4. **Two Minor Cross-Source Discrepancies to Note:**
   * **Measuring Category:** Sheet 1 lists **21** items (including `4th Admin (Borough)`), whereas `lifack.ch` lists **20** items (omitting 4th Admin Border).
   * **Photo — Two Buildings / Tallest Mountain:** `lifack.ch` lists `Two Buildings` as *"Must include bottom and up to four stories"* and `Tallest Mountain` as *"Max 3x zoom"*, whereas Sheet 1 lists `Two Buildings` as *"Must include 5'x5' section with three distinct elements"* and `Tallest Mountain` as *"Must be 3x zoom"*.
