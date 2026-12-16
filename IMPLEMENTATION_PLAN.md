# Jet Lag: Hide + Seek (Lower Mainland Edition) — Stepwise Implementation Plan

> **Permanent Build Blueprint & Progress Tracker**
> **Game Rules Authority:** [JET_LAG_HIDE_AND_SEEK_REFERENCE.md](file:///c:/Project%20Files/hide_and_seek/JET_LAG_HIDE_AND_SEEK_REFERENCE.md) (Base Game 100 cards + Expansion Pack Vol. 1 80 cards, all 74 curses, all 80 questions across 6 categories).
> **Visual Reference Assets:** [Reference Images/](file:///c:/Project%20Files/hide_and_seek/Reference%20Images) (`Style.png`, `Maps.png`, `Seeker Map.png`, `Question Overview.png`, `Question Overview 2.png`, `Timers and Curses.png`, `Hand.png`, `Card Selection.png`, `Curse.png`).
> **Running Changelog & Session Handoff:** [PROJECT_LOG.md](file:///c:/Project%20Files/hide_and_seek/PROJECT_LOG.md) *(updated after every change with version, Pixel install, TestFlight status, and handoff notes)*.

---

## 1. Purpose & How to Use This Plan

This document breaks down the entire **Jet Lag: Hide + Seek** companion app into **22 strictly sequential, single-feature steps** grouped across **6 Milestones (A–F)**.

* **One Feature Per Step:** Every step introduces exactly one testable capability while all unbuilt systems remain explicit **placeholders** (stub widgets, mock data, or disabled toggles).
* **Pick Up Where You Left Off:** Before starting any work session, check the **Master Progress Tracker** below for the first unchecked step (`- [ ]`), read its **User Input Required**, **Active Placeholders**, **Files & Components**, **Implementation Details**, and **Detailed Testing & Verification Protocol**, build it, verify every test passes, and mark it `[x]` before moving on.
* **No Feature Creep Mid-Step:** Do not wire up later-milestone features early—if a step specifies a placeholder, keep the placeholder so each slice stays isolated and easy to test.

### 1.1 Standard Per-Change & Per-Step Execution Loop (Input Gate → Build → Bump → Pixel Push → Log → Backup)
1. **Check User Input Gate First:** Before writing code that depends on external keys, Firebase console settings, Codemagic credentials, or physical device permissions, **stop and ask the user** for every item listed under that step's **User Input Required** section.
2. **Implement Single Feature:** Build only the current step's scope; keep unbuilt systems as clean placeholders.
3. **Bump Version on EVERY Change (`pubspec.yaml`):** Before building or pushing **any** update (whether a full step or a tiny fix), increment `version: 0.<step>.<patch>+<monotonic_build>` (e.g., `0.1.0+1`, `0.1.1+2`, `0.2.0+3`). The `+BUILD` integer **must strictly increase on every change** so Apple TestFlight never rejects an iOS upload. Surface the live version (`vX.Y.Z+N`) in-app (Profile/Settings footer).
4. **Automated Checks:** Run `flutter analyze`, `flutter test`, and any TypeScript Cloud Functions / Python ingest unit tests locally.
5. **Mandatory Push to Attached Pixel 9 Pro XL on EVERY Change:** Confirm the attached **Pixel 9 Pro XL** via `flutter devices`, push/install the newly bumped build directly via USB/ADB (`flutter run` / `flutter build apk` + install), and execute every on-device test case.
6. **Web Test (Where Applicable):** Run `flutter run -d chrome` on Windows to verify Web Curator Studio screens and mobile-play route guards.
7. **Update Running Documentation & Backup to GitHub (Android-First + Deferred iOS TestFlight):** Prepend a versioned changelog entry to [PROJECT_LOG.md](file:///c:/Project%20Files/hide_and_seek/PROJECT_LOG.md), mark `[x]` in **Section 2**, update **Section 2.1 Live Project State Ledger**, and commit/push to **GitHub**. **Android-First Strategy:** Build and validate Steps 1–20 on **Pixel 9 Pro XL** (plus Windows Android Emulator for local 2-player sync + Chrome Web for Curator Studio) first; defer **Codemagic → Apple TestFlight** setup & builds for the **iPhone 17 Pro** until Milestone F (Steps 21–22, once the app is largely functional on Android, or earlier on request), while keeping iOS configs clean and strictly incrementing `+BUILD` on every commit.

### 1.2 Environment Prerequisites, Secret Hygiene & Local 2-Client Dev Strategy
* **Required Local Tooling (Windows):** `Flutter SDK >= 3.24` (with Android SDK & Chrome Web enabled), `Node.js 20 LTS` (for Cloud Functions), `Firebase CLI` (`npm i -g firebase-tools`), `FlutterFire CLI`, `Python 3.11+` (for `tools/gtfs_ingest`), and `ADB` for direct USB deployment to **Pixel 9 Pro XL**.
* **Secret Hygiene & Codemagic Injection:**
  * `.gitignore` MUST exclude `ios/Runner/GoogleService-Info.plist`, `android/app/google-services.json`, `serviceAccountKey.json`, `.env*`, and any raw API keys.
  * For **Codemagic** cloud iOS builds, store base64-encoded `GoogleService-Info.plist`, iOS Google Maps API key, and App Store Connect API credentials inside **Codemagic Environment Variable Groups**; `codemagic.yaml` decodes the plist and passes `--dart-define` keys during the build step so nothing secret is ever committed to GitHub.
* **Local 2-Client Dev Testing Strategy (Fast Multiplayer Iteration):**
  * For 2-player steps before an iPhone 17 Pro TestFlight checkpoint (e.g., Steps 11, 14, 15, 17, 19), run **Pixel 9 Pro XL** (primary Hider/Seeker) alongside a **Windows Android Emulator** (signed into a 2nd Firebase test account, or against the **Firebase Local Emulator Suite**) so 2-device real-time sync, timers, Q&A, and catches can be verified in seconds without waiting on cloud iOS builds.

### 1.3 New Session Resume Prompt
When starting a brand-new AI session, paste this exact instruction so it analyzes the repo, finds where you left off, and follows all version/Pixel/documentation rules automatically:

```text
Analyze this workspace—specifically PROJECT_LOG.md, IMPLEMENTATION_PLAN.md, JET_LAG_HIDE_AND_SEEK_REFERENCE.md, and the Reference Images/ folder—plus the current codebase and git status. Summarize the current version, what is already built, and any open notes. Then look up the next incomplete step in IMPLEMENTATION_PLAN.md, ask me for any required user inputs listed in that step first, and once confirmed, build only that step, bump the version in pubspec.yaml (+BUILD), push and test on my attached Pixel 9 Pro XL, update PROJECT_LOG.md and IMPLEMENTATION_PLAN.md, and commit/push to GitHub.
```

---

## 2. Master Progress Tracker (Steps 1–22)

### Milestone A — Foundation, Visual Shell, Auth & Static Rules
- [x] **Step 1:** Project Scaffolding & Visual App Shell (Mobile Tabs + Web Curator Navigation, All Screens as Placeholders)
- [x] **Step 2:** Firebase Setup, Local Emulators & Required Sign-In (Apple + Google Auth)
- [x] **Step 3:** Static Game Data — All 80 Questions & 180 Cards (Read-Only Reference Browser)
- [x] **Step 4:** Custom Card Pack Builder & Firestore Persistence (Web + Mobile)

### Milestone B — Google Maps, Lower Mainland Data & Area Pack Curator
- [x] **Step 5:** Google Maps Integration & Uncluttered Custom Map Style (Street View Disabled)
- [x] **Step 6:** TransLink GTFS Static Ingestion Pipeline (Tiered Routes + Clustered Station Hubs)
- [x] **Step 7:** Municipality Polygons & Auto-Seeded POI / Landmass Ingestion (Metro Vancouver + Portable OSM Pipeline)
- [x] **Step 8:** Web Area Pack Curator Studio (Municipalities, Borders, Stations & Curated POIs)
- [x] **Step 9:** Live Future Departures (TransLink GTFS-RT Proxy) & Toggleable Point-to-Point Transit ETA (Google Routes API)

### Milestone C — Real-Time Multiplayer, Round Lifecycle & Background GPS
- [x] **Step 10:** Game Lobby, Room Codes, Pack Snapshotting & Role Assignment (1 Hider vs. 1–3 Seekers)
- [x] **Step 11:** Round State Machine, Server-Anchored Timers, Pause/Rest & Hiding Zone Lock-In
- [x] **Step 12:** Background Live GPS Tracking (RTDB), Role-Based Visibility & Offline Breadcrumb Buffering
- [x] **Step 13:** Private Hider-Only Endgame Detection & Push Notifications (FCM)

### Milestone D — Question Workflow, Auto-Answering & Interactive Map Cutdown
- [x] **Step 14:** End-to-End Question & Answer Flow (Manual Mode, Photo Uploads, Pre-Taken Photo Vault & Timers)
- [x] **Step 15:** Automatic & Auto-Suggest Question Evaluation Engine (Cloud Functions + `@turf/turf` + Elevation DEM + Trickster Guard)
- [x] **Step 16:** Interactive Map Cutdown ("Fog of War" `Polygon.holes`, Remaining Stations Counter & "What-If" Split Preview)
- [ ] **Step 16B:** Hunch Marking, Team Scratchpad, Station Triage & Endgame Search Coverage (Options A, B & D)

### Milestone E — Digital Hider Deck, 74-Curse Engine & Scoring
- [ ] **Step 17:** Digital Hider Deck, Draw-and-Keep, Hand Limits, Time Bonuses & All 12 Power-Ups (incl. Move & Time Traps)
- [ ] **Step 18:** Declarative Curse Engine (All 74 Curses), Casting Cost Validator, Single-Blocker Rule & Built-In Mini-Tools
- [ ] **Step 19:** Catch Confirmation, Full Score Breakdown & Multi-Round Rotation

### Milestone F — Saved Game Archive, Animated Replay, Stats & Release
- [ ] **Step 20:** Saved Game History, Scrubbable Breadcrumb/Cutdown Replay & Match/Career Stats (Mobile + Web)
- [ ] **Step 21:** SkyTrain Tunnel Offline Hardening, Battery Optimization & Vancouver Field Dry-Run
- [ ] **Step 22:** Production Deployment, Codemagic TestFlight 90-Day Refresh & Weekly GTFS Automation

### 2.1 Live Project State & Session Handoff Ledger
> *Keep this table updated (non-secret metadata only) after each completed step so any fresh session can pick up with zero context loss.*

| Key | Current Value | Updated At Step |
| :--- | :--- | :--- |
| **GitHub Repository URL** | `https://github.com/PaulMonkey66/hide_and_seek` | Step 1 |
| **iOS Bundle ID / Android App ID** | `com.paulmonkey.hideandseek` (Apple Team ID: `PGGZ473ZY3`) | Step 1 |
| **Firebase Project ID (Blaze)** | `hide-and-seek-van` (Android, iOS & Web registered; debug SHAs attached; Firestore + RTDB `hide-and-seek-van-default-rtdb` rules deployed & `databaseURL` wired) | Step 3 |
| **Default Unit System** | `metric` (Lower Mainland, BC) | Step 1 |
| **Saved Dev Area Pack IDs** | User-scoped via `areaPacks/{packId}` (`North Shore Only`, `Vancouver Only`, `Metro Vancouver` templates live) | Step 8 |
| **Saved Dev Card Pack IDs** | User-scoped via `cardPacks/{packId}` (`Card Pack Builder` live) | Step 4 |
| **Last Completed Step & Commit** | `Step 16.3 (v0.16.3+33)` — Tap-Stop Hiding Zone, 2-Point Therm What-If, 4s Auto-Dismiss Banners, GTFS Hub Fix & 80-Question Cutdown Audit | Step 16.3 |
| **Known Device / Env Notes** | `v0.16.3+33` (`versionCode=33`) installed & launched on both Pixel 9 Pro XL (`4A181FDAS002ED`) and Galaxy Tab S10+ (`R5GYB35AZED`); `questionAction` + `onQuestionTimeout` deployed; `71/71` Flutter tests + `47/47` Vitest + `flutter analyze` clean | Step 16.3 |

---

## 3. Locked-In Product & Technical Decisions

| Decision Area | Locked-In Choice | Rationale / Notes |
| :--- | :--- | :--- |
| **Client Stack** | **Flutter** (single Dart codebase; **Riverpod + GoRouter**) | Reliable iOS/Android background GPS & push notifications, plus shared Flutter Web UI for desktop curation. |
| **Platform Split** | **iOS & Android:** Live gameplay, lobby, replay/stats, light pack selection.<br>**Web:** Curator Studio (Area Packs + Card Packs) & Replay/Stats Viewer (**no live gameplay on Web**). | Curating 21 municipalities, 100+ stations, and 180 cards is painful on a phone; Web makes prep fast while mobile handles field play. |
| **Distribution** | **Pixel 9 Pro XL:** Direct USB/ADB push (`flutter run` / APK).<br>**iOS (iPhone 17 Pro & friends):** **GitHub → Codemagic → Apple TestFlight** *(configured in Milestone F once Android is largely functional)*.<br>**Web:** Firebase Hosting. | Builds on Windows directly to Pixel 9 Pro XL during development; Codemagic iOS TestFlight builds are wired up once core gameplay is working end-to-end on Android. |
| **Testing & Backups** | **Primary:** Pixel 9 Pro XL (every step) + Windows Android Emulator (2-player steps).<br>**Secondary / Multiplayer:** Wife's iPhone 17 Pro (Milestone F TestFlight verification once Android is largely functional).<br>**Backups:** GitHub repo pushed after every step. | Keeps iteration fast on Windows + Android first while keeping iOS configs & `+BUILD` TestFlight-ready. |
| **Map Provider** | **Google Maps SDK** (`google_maps_flutter`) | Uses existing Firebase Blaze / Google Cloud account; custom Map Style JSON hides default Google POI clutter; Street View explicitly disabled. |
| **Transit Data** | **TransLink GTFS Static** + **GTFS-Realtime** (via cached Cloud Function) | **Live future departures & service alerts ALWAYS ON** when tapping a stop. **Past/recent departures are explicitly excluded.** Tiered layers + directional stop clustering. |
| **Point-to-Point ETA** | **Toggleable ON / OFF** via **Google Routes API (`TRANSIT` mode)** | Proxied & short-cached in Cloud Functions so players can tap any stop/point for live transit ETA when enabled. |
| **Area Packs** | **Municipality-based curated packs** (Lower Mainland launch; OSM-portable to Victoria, US, Europe) | Selectable municipalities, custom borders/exclusions, tiered stations, editable POIs & landmasses, auto-suggested game scale. Saved & reusable. |
| **Card Packs** | **100% Digital Deck & Hand** (Base 100 ± Exp 1 80, editable/customizable, saved packs) | No physical cards. Game snapshots chosen pack at launch. Defaults: `Move` = 10/20/60m, `Time Trap` = +10m/hr, `Nothing` = counts toward hand limit & generic discard. |
| **Game Mode** | **Transit-only** (no car mode); **1 Hider vs. 1–3 Seekers** | Standard 2–4 player rotation; single best hiding run wins. |
| **Unit System** | **Metric default** (`km` / `m`) for Lower Mainland, toggleable to **Imperial** (`mi` / `ft`) | Uses the official **Jet Lag Metric Edition** whole-number cutoffs (`500 m / 1 km` zones; `1 / 5 / 15 / 75 km` Thermometer; `500 m – 160 km` Radar; `2 / 25 km` Tentacles; `3 m` path & `2 m` catch rules) rather than raw imperial decimals. |
| **Answering Modes** | **Manual**, **Auto-Suggest + Confirm**, or **Auto-Send (Reaction Window)** | Selectable pre-game globally, per category, or per question. **Option A Reaction Window:** `Auto-Send` computes the answer immediately into `hiderPrivate` and starts a short grace countdown (e.g., `45s` default) showing **`Send Now`**, **`Hold (up to 4:55)`**, **`Veto`**, **`Randomize`**, **`Drained Brain`**, and **`Lie (Trickster)`** before auto-sending cleanly prior to the 5m timeout; Photos are always manual. |
| **Backend** | **Firebase Blaze:** Auth, Cloud Firestore, Realtime Database (RTDB), Cloud Functions (TypeScript), Cloud Storage, FCM | Role-separated `hiderPrivate` docs prevent accidental client spoilers; RTDB handles frequent GPS pings cheaply. |
| **Auth & History** | **Sign-In Required** (Apple + Google Sign-In) + **Persistent Saved Game Instances** | Every run is saved to revisit, review via animated GPS breadcrumb & cutdown replay, inspect match/career stats, or launch a rematch. |
| **Visual Language** | **Jet Lag Broadcast & Cartographic Aesthetic** ([Reference Images/](file:///c:/Project%20Files/hide_and_seek/Reference%20Images)) | High-craft light cartographic map, diagonal-hatched slate-navy Fog of War, 6-color square question tile grid, twilight-purple curse pills, and tabular broadcast timer/standings HUD. |

---

## 4. Visual Language & Design System (Jet Lag Broadcast Aesthetic)

The app's visual identity directly translates the **Jet Lag: The Game** YouTube broadcast graphics and physical card box aesthetic into a crisp, high-contrast outdoor-readable Flutter UI.

### 4.1 Visual Reference Gallery
| Reference File | What It Governs in the App |
| :--- | :--- |
| [Style.png](file:///c:/Project%20Files/hide_and_seek/Reference%20Images/Style.png) | Brand palette (Midnight Navy, Signal Red, Marigold, Sunset Orange, Expansion Purple), bold condensed `HIDE+SEEK` wordmark with colored `+`, geometric circle/triangle card motifs, and retro aviation/transit stripes. |
| [Maps.png](file:///c:/Project%20Files/hide_and_seek/Reference%20Images/Maps.png) | Clean cartographic base map: pale powder-blue water, muted cool-gray out-of-play regions, crisp off-white active play territory, and bold rounded saturated transit line strokes. |
| [Seeker Map.png](file:///c:/Project%20Files/hide_and_seek/Reference%20Images/Seeker%20Map.png) | Eliminated Fog-of-War overlay (deep slate-navy translucent fill with diagonal hatching stripes), delicate warm-tan/gold street lines, dark-navy rectangular station name pills with pushpin anchors, and circular photo avatar teardrop pins with tilted `SEEKERS` ribbons. |
| [Question Overview.png](file:///c:/Project%20Files/hide_and_seek/Reference%20Images/Question%20Overview.png) | Full-width Signal Red `QUESTION MENU` header banner with subtle print grain, off-white tray, and 6 color-coded columns with bold uppercase titles, draw-cost subtitles, and square white-glyph tiles. |
| [Question Overview 2.png](file:///c:/Project%20Files/hide_and_seek/Reference%20Images/Question%20Overview%202.png) | Category-specific full-width colored header bar (e.g., Kelly Green `MEASURING` banner), horizontal category divider lines, and dimmed/muted tile states when questions are asked or unavailable. |
| [Timers and Curses.png](file:///c:/Project%20Files/hide_and_seek/Reference%20Images/Timers%20and%20Curses.png) | On-screen broadcast HUD: top-right floating twilight-purple curse pills with white skull-and-crossbones icons, and bottom-right off-white tabular `HH:MM:SS` clock card with Gold/Silver/Bronze rank badges and square player photo thumbnails. |
| [Hand.png](file:///c:/Project%20Files/hide_and_seek/Reference%20Images/Hand.png) | Hider Hand Tray: textured cool slate-blue/gray mat (`#7A8B9B`), 6-slot grid (expandable to 7/8) with recessed translucent empty slot rectangles (`#5F7080`), sharp-cornered pure white cards (`#FFFFFF`), centered bold navy hexagonal Power-Up icons, and left-aligned Curse cards with `CASTING COST:` footers. |
| [Card Selection.png](file:///c:/Project%20Files/hide_and_seek/Reference%20Images/Card%20Selection.png) | Draw-and-Pick Tray & Deck Stack: warm textured dusty-crimson tray (`#9E5158`) below a thin navy divider, drawn pure white cards (`20 MINUTE BONUS`, `VETO QUESTION`) with bold navy hexagonal line-art icons, and a stacked face-down Midnight Navy deck with white hexagonal transit emblem on the right. |
| [Curse.png](file:///c:/Project%20Files/hide_and_seek/Reference%20Images/Curse.png) | Curse Cast Reveal Modal: dramatic starburst backdrop of Deep Purple (`#4E3B7B`) + Pale Sky-Blue (`#8AB6C9`) stripes and dark-navy motion waves behind a slightly tilted, torn/deckled-edge pure white Curse card. |

### 4.2 Color Palette Tokens (`lib/app/design_tokens.dart`)

| Token Group | Role | Hex Token | Usage Notes |
| :--- | :--- | :--- | :--- |
| **Brand Core** | Midnight Navy | `#1E2B3A` | Primary app bars, card borders, station label pills, primary typography |
| **Brand Core** | Signal / Coral Red | `#D94B43` / `#E53935` | `QUESTION MENU` banner, `+` accent in `HIDE+SEEK`, alert/veto accents |
| **Brand Core** | Warm Marigold | `#F4C343` | Highlights, `1st` / bonus accents, geometric badge stripes |
| **Brand Core** | Sunset Orange | `#E87A35` | Secondary brand stripe / active highlights |
| **Brand Core** | Expansion Deep Purple | `#4E3B7B` | Expansion Pack Vol. 1 badge & card deck accents |
| **Brand Core** | Warm Tray Off-White | `#F2F3F5` | Investigation Book tray, Broadcast HUD card background (`#F4F5F7`) |
| **Category 1** | **Matching** | `#253447` | Deep Navy Slate tiles, divider bar, and header (`DRAW 3, PICK 1`) |
| **Category 2** | **Measuring** | `#46A049` | Vibrant Kelly Green tiles, divider bar, and header (`DRAW 3, PICK 1`) |
| **Category 3** | **Thermometer** | `#F7C948` | Warm Golden Yellow tiles, divider bar, and header (`DRAW 2, PICK 1`) |
| **Category 4** | **Radar** | `#F27935` | Bright Tangerine Orange tiles, divider bar, and header (`DRAW 2, PICK 1`) |
| **Category 5** | **Tentacles** | `#9368B7` | Royal Lavender Purple tiles, divider bar, and header (`DRAW 4, PICK 2`) |
| **Category 6** | **Photos** | `#7FB2D4` | Sky / Powder Blue tiles, divider bar, and header (`DRAW 1`) |
| **Map** | Ocean / Water | `#9EC6DC` | Pale powder-blue water (`Maps.png`) |
| **Map** | Active Play Land | `#F5F7F8` / `#F7F8F9` | Crisp off-white interior for un-eliminated play area |
| **Map** | Out-of-Play Land | `#CDD7DC` | Muted cool-gray land outside curated map borders |
| **Map** | Road Strokes | `#D9C9A3` | Delicate warm-tan/gold roads on active land; zero Google POI icons |
| **Map** | Fog-of-War Mask | `#1E3A52` (`~70%` alpha) | Deep slate-navy translucent `Polygon.holes` fill + diagonal hatch overlay |
| **Map** | Station Pill & Pin | `#1D2D3E` | Dark-navy rectangular station pill with crisp bold white label + pushpin |
| **HUD** | Curse Floating Pill | `#4B3E6E` (`~90%` alpha) | Deep twilight-purple pill with uppercase white text + white skull icon |
| **HUD Ranks** | Gold / Silver / Bronze | `#C59B27` / `#9DA3A8` / `#C28550` | Rank badges (`1st`, `2nd`, `3rd`) with crisp white ordinal superscripts |
| **Time Bonus** | Red / Orange / Yellow / Green / Blue / Black | `#D94B43` / `#F27935` / `#F7C948` / `#46A049` / `#2E7BB4` / `#1A202C` | Matches physical Time Bonus card tiers + `+5%` / `+10%` Expansion variants (badges/tags) |
| **Card Table** | Hand Mat Slate | `#7A8B9B` | Fibrous textured Hider Hand tray backdrop (`Hand.png`) |
| **Card Table** | Empty Hand Slot | `#5F7080` (`~38%` alpha) | Recessed placeholder rectangles showing remaining hand capacity (`Hand.png`) |
| **Card Table** | Draw Tray Dusty Crimson | `#9E5158` | Fibrous textured `Draw N, Pick K` bottom tray backdrop (`Card Selection.png`) |
| **Card Table** | Card Face Pure White | `#FFFFFF` | Sharp-cornered cards with bold Midnight Navy (`#1E2B3A`) ink & hexagonal line-art icons |
| **Curse Reveal** | Burst Sky-Blue Accent | `#8AB6C9` | Outline/accent stripes paired with Deep Purple (`#4E3B7B`) & Navy waves on curse cast (`Curse.png`) |

### 4.3 Typography & Micro-Styling Rules
* **Headings, Banners & Pills:** Bold geometric sans-serif (`Montserrat` or `Plus Jakarta Sans`, weights `700`/`800`) in uppercase with tight tracking (`+0.5` to `+1.0`) for `QUESTION MENU`, category headers, station pills, and curse chips.
* **Timers & Scores:** Mandatory `FontFeature.tabularFigures()` on `HH:MM:SS` clocks and leaderboard rows so digits never jitter as seconds tick.
* **Tactile Print/Broadcast Feel:**
  * Subtle paper/print grain overlay (`~3–5%` opacity) on solid header banners (`QUESTION MENU`, `MEASURING`, etc.) and digital card faces.
  * **Sharp-cornered tiles & pills (`3–4px` radius)** for Question tiles and dark-navy station name tags; **full pill radius (`18–24px`)** reserved for floating Curse chips (`#4B3E6E`).
  * **Clean flat-vector geometry** (no heavy blurry drop shadows except crisp lift shadows on floating HUD cards and teardrop player pins).

### 4.4 Core Component Visual Specs
1. **Cartographic Map & Hatched Fog-of-War (`Maps.png`, `Seeker Map.png`):**
   * Google Maps styled via `uncluttered_transit.json` to match `#9EC6DC` water, `#F5F7F8` land, `#D9C9A3` subtle roads, and zero Google POI labels/icons.
   * Out-of-border regions dimmed in `#CDD7DC`; SkyTrain/SeaBus/RapidBus lines rendered as bold rounded saturated polylines (Expo Blue, Millennium Yellow, Canada Line Teal, SeaBus Orange, RapidBus Green/Purple).
   * Eliminated territory shaded with `#1E3A52` (~70% alpha) via `Polygon.holes` plus an optional client-side Dart `TileProvider` that draws transparent 256×256 diagonal-hatch PNG tiles clipped directly against `activeMaskGeoJson` *(note: a naive static `TileOverlay` would paint over un-eliminated land too, so `Polygon.holes` is the primary reliable mask)*.
2. **Teardrop Photo Avatar Pins (`Seeker Map.png`):**
   * Rendered to `BitmapDescriptor` using player Google/Apple profile photos inside a circular white-and-sky-blue teardrop marker, topped by a tilted dark-navy (`#1D2D3E`) uppercase pill ribbon (`SEEKERS` / `SEEKER 1` / `HIDER`).
3. **6-Color Question Menu & Tile Grid (`Question Overview.png`, `Question Overview 2.png`):**
   * Category-colored full-width top banner (`#E53935` overview or active category color) above a `#F2F3F5` tray.
   * Each category shows its colored horizontal divider, bold title, `DRAW X, PICK Y` subtitle, and a grid of square white-glyph icon tiles (`3–4px` corner radius). Asked, disabled (e.g., Tentacles in Small), or *Drained Brain*-banned tiles render muted/desaturated with a subtle cost/lock badge (`2×`, `3×`, lock).
4. **Broadcast Clock, Standings & Curse HUD (`Timers and Curses.png`):**
   * **Top-Right Overlay:** Stack of floating `#4B3E6E` rounded curse pills (e.g., `LEMON PHYLACTERY 💀`, `URBAN EXPLORER 💀`)—tapping opens full curse details/countdown/clear action.
   * **Bottom-Right / Top-HUD Card:** Crisp `#F4F5F7` broadcast card displaying current Hider tabular `HH:MM:SS` clock (`#1E2B3A`) with vertical accent stripe, plus compact `1st` (`#C59B27`), `2nd` (`#9DA3A8`), `3rd` (`#C28550`) standing rows and square player avatars.
5. **Digital Cards, Hider Hand Tray, Draw Picker & Curse Reveal (`Hand.png`, `Card Selection.png`, `Curse.png`, `Style.png`):**
   * **Card Faces:** Sharp-cornered **pure white (`#FFFFFF`) cards** with crisp subtle drop shadows and bold Midnight Navy (`#1E2B3A`) ink. **Time Bonuses & Power-Ups** feature centered bold navy hexagonal geometric line-art icons (`20 MINUTE BONUS` clock-pie, `VETO QUESTION` slashed card, `DISCARD 2, DRAW 3` stacked cards with `-2`/`+3` badges) above heavy uppercase centered titles. **Curses** use left-aligned heavy uppercase dark-navy titles, crisp readable body text, and a bold `CASTING COST:` footer anchored at the bottom. *(Card Pack editors & summaries pair these with Base Navy `#1E2B3A` / Exp 1 Purple `#4E3B7B` set badges and Time Bonus tier tags.)*
   * **Hider Hand Tray (`Hand.png`):** Fibrous textured cool slate-blue/gray mat (`#7A8B9B`) rendering an exact slot grid matching `maxHandSize` (6 slots default, expanding to 7/8)—filled slots show pure white cards; empty slots appear as darker translucent recessed rectangles (`#5F7080` ~38% alpha).
   * **Draw-and-Pick Tray & Deck (`Card Selection.png`):** Fibrous textured dusty burgundy/crimson bottom tray (`#9E5158`) separated by a thin navy divider rule, presenting drawn pure-white cards on the left/center for tap-to-keep alongside a **stacked face-down Midnight Navy (`#1E2B3A`) deck** with white border and centered white hexagonal transit emblem on the right.
   * **Curse Cast Reveal (`Curse.png`):** Full-screen celebratory/dramatic modal burst on Seeker devices when a curse lands—sweeping Deep Purple (`#4E3B7B`) + Pale Sky-Blue (`#8AB6C9`) starburst bands and wavy dark-navy motion accents behind a **slightly tilted, torn/deckled-edge pure white Curse card**, before settling into the top-right `#4B3E6E` skull pills.

---

## 5. System Architecture & Cost Guardrails

```mermaid
flowchart TD
    Mobile["Flutter Mobile App (iOS TestFlight / Android)"] -->|"Auth + Game State + Packs"| Firestore["Cloud Firestore"]
    Mobile -->|"Throttled Live GPS + Presence"| RTDB["Firebase Realtime DB"]
    Mobile -->|"Photo Uploads"| Storage["Cloud Storage"]
    Web["Flutter Web Curator Studio (No Live Play)"] -->|"Auth + Area Packs + Card Packs + Replays"| Firestore
    Web -->|"Static GTFS & Replay Traces"| Storage

    Firestore -->|"Question / Phase Triggers"| Functions["Cloud Functions (TypeScript + @turf/turf)"]
    Mobile -->|"Callable: Cutdown / Departures / ETA"| Functions
    Functions -->|"Read Private State & Write Public Answer"| Firestore
    Functions -->|"Cache Live Future Departures & Alerts"| RTDB
    Functions -->|"Push Alerts"| FCM["Firebase Cloud Messaging"]
    FCM --> Mobile

    Functions -->|"GTFS-RT Poll (Every 20-30s During Active Games)"| TransLink["TransLink GTFS-RT API"]
    Functions -->|"Point-to-Point Transit ETA (When Toggled ON)"| Routes["Google Routes API"]
    Ingest["Offline / Weekly CLI (tools/gtfs_ingest)"] -->|"Normalized Stations + OSM Municipalities + POIs"| Storage
    Ingest -->|"Region Seed Docs"| Firestore
```

### Blaze Billing & API Key Guardrails
1. **Google Cloud Budget Alerts:** Configure billing alerts at **\$5, \$15, and \$25/month** on the Blaze project before Milestone B.
2. **Restricted API Keys:**
   * Mobile Google Maps SDK keys locked to iOS Bundle ID and Android Package Name + SHA-1.
   * Web Google Maps JS key locked to Firebase Hosting domain (`*.web.app` / custom domain) + `localhost` for dev.
   * TransLink API key & Google Routes server key stored **only in Firebase Secret Manager** (never shipped in the Flutter binary).
3. **RTDB Over Firestore for GPS:** Live location pings (`10–15s` or `25m` movement; `5s` in Endgame) write to RTDB, avoiding high Firestore write costs.
4. **Shared Transit Caching:** All players in a region read from one shared `transitCache/{regionId}` RTDB cache refreshed at most once every `20–30s` *only while at least one game is active*.
5. **Routes API Throttling:** Point-to-point ETA calls cache responses for `2 minutes` keyed by `(originCell ~200m, destinationStopId)` and are only invoked when the player explicitly taps a destination with the ETA toggle ON.

---

## 6. Repository & Folder Structure

```text
hide_and_seek/
├── GEMINI.md                                 # Persistent always-on Antigravity workspace rules
├── JET_LAG_HIDE_AND_SEEK_REFERENCE.md
├── IMPLEMENTATION_PLAN.md
├── PROJECT_LOG.md                            # Running versioned changelog & session handoff
├── README.md
├── Reference Images/                         # Jet Lag broadcast & brand visual references
│   ├── Style.png
│   ├── Maps.png
│   ├── Seeker Map.png
│   ├── Question Overview.png
│   ├── Question Overview 2.png
│   ├── Timers and Curses.png
│   ├── Hand.png
│   ├── Card Selection.png
│   └── Curse.png
├── pubspec.yaml
├── .gitignore                                # Excludes plist, google-services.json, serviceAccountKey.json, .env*
├── codemagic.yaml                            # GitHub -> Codemagic -> Apple TestFlight CI pipeline
├── firebase.json
├── firestore.rules
├── database.rules.json
├── storage.rules
├── assets/
│   ├── map_styles/
│   │   └── uncluttered_transit.json          # Maps.png / Seeker Map.png cartographic palette
│   ├── icons/
│   │   ├── questions/                        # Custom white-glyph SVG icons for 80 questions
│   │   └── cards/                            # Midnight Navy hexagonal line-art SVGs for Time Bonuses & Power-Ups
│   ├── textures/
│   │   ├── print_grain.png                   # Subtle tactile banner/card grain overlay
│   │   └── felt_paper_grain.png              # Fibrous mat grain for Hand (#7A8B9B) & Draw (#9E5158) trays
│   ├── seed/
│   │   ├── base_questions.json               # All 80 questions (6 categories)
│   │   ├── base_and_exp1_cards.json          # All 180 cards + 74 curses + Okaihau lyrics
│   │   └── regions/
│   │       └── lower_mainland_preview.json   # Dev fixture before full GTFS load
├── lib/
│   ├── main.dart
│   ├── firebase_options.dart
│   ├── app/
│   │   ├── router.dart                       # Mobile routes vs Web Curator routes
│   │   ├── design_tokens.dart                # Jet Lag hex palette, typography & tile radii
│   │   ├── theme.dart
│   │   └── platform_guards.dart              # Blocks live play routes on Web
│   ├── core/
│   │   ├── models/                           # Freezed/JSON models (Game, Pack, Card, Question, Replay)
│   │   ├── widgets/
│   │   │   └── jetlag_hud/                   # Broadcast clock card, rank badges, curse pills, avatar pins, card faces & curse reveal overlay
│   │   ├── constants/
│   │   └── utils/                            # Geo helpers, timer formatting, dice RNG
│   ├── features/
│   │   ├── auth/                             # Apple + Google Sign-In, user profile
│   │   ├── home/                             # Lobby list, saved games, join by room code
│   │   ├── reference/                        # Read-only Rulebook, 80 Questions, 180 Cards browser
│   │   ├── card_packs/                       # Card Pack editor, Base±Exp1 toggle, custom cards
│   │   ├── area_packs/                       # Mobile pack picker + Web Curator Studio
│   │   ├── game_lobby/                       # Create/join room, role assignment, pack snapshots
│   │   ├── gameplay/
│   │   │   ├── state/                        # Phase state machine, server-anchored clocks
│   │   │   ├── map/                          # Google Map, Fog-of-War holes, stations, live GPS
│   │   │   ├── transit/                      # Stop sheet (live future departures + ETA toggle)
│   │   │   ├── questions/                    # Investigation book, ask/answer/photo/auto modes
│   │   │   ├── deck/                         # Hider hand, draw/keep, 12 power-ups, Move/TimeTrap
│   │   │   ├── curses/                       # 74-curse engine, validators, dice, Hangman, lyrics
│   │   │   └── endgame/                      # Hider-only Endgame alert, 5-ft catch & score tally
│   │   └── history_replay/                   # Saved game list, breadcrumb timeline, career stats
├── functions/
│   ├── package.json                          # TypeScript, @turf/turf, gtfs-realtime-bindings
│   └── src/
│       ├── index.ts
│       ├── transit/                          # GTFS-RT future departures proxy + Google Routes ETA
│       ├── questions/                        # Auto-evaluate answers, DEM altitude, Trickster guard
│       ├── map_cutdown/                      # @turf/turf polygon clipping + station elimination
│       ├── location/                         # Endgame zone+off-transit detector, FCM triggers
│       ├── deck/                             # Server-authoritative draws, Move, Time Trap, curses
│       └── archive/                          # Compile replay traces & stats on round/game end
└── tools/
    └── gtfs_ingest/                          # Python/Node CLI for GTFS + OSM boundaries/POIs + DEM
```

---

## 7. Firebase Data Model & Security Rules Blueprint

### 7.1 Cloud Firestore Collections
* **`users/{uid}`:** `displayName`, `email`, `photoUrl`, `fcmTokens[]`, `careerStats` (`gamesPlayed`, `roundsHidden`, `bestHidingTimeSec`, `totalQuestionsAnswered`, `totalCursesCast`, `totalDistanceKm`).
* **`regions/{regionId}`** *(e.g. `lower_mainland_bc`)*: `name`, `country`, `gtfsUpdatedAt`, `storagePath` (`regions/lower_mainland_bc/gtfs_normalized.json`), `municipalities[]` (id, name, adminLevel, simplifiedPolygon), `neighborhoods[]` (4th admin division), `landmasses[]`, `defaultPois[]` (categorized, OSM id, coords, name, active).
* **`areaPacks/{packId}`:** `ownerUid`, `sharedWithUids[]`, `name`, `regionId`, `unitSystem` (`metric|imperial`), `suggestedScale` (`small|medium|large`), `selectedMunicipalityIds[]`, `customBoundaryPolygon`, `excludedZones[]`, `enabledTransitTiers[]` (`rail_ferry`, `rapidbus`, `wce`, `ftn_bus`), `stations[]` (clustered logical hubs), `pois[]` (user-edited list), `landmasses[]`, `updatedAt`, `usageCount`.
* **`cardPacks/{packId}`:** `ownerUid`, `sharedWithUids[]`, `name`, `includeBase` (bool), `includeExpansion1` (bool), `cards[]` (each card definition: id, type, title, qty, text, castingCost, notes, s/m/l values, enabled, isCustom), `cardRulesConfig` (`moveMinutes: [10,20,60]`, `timeTrapPerHourMin: 10`), `updatedAt`.
* **`games/{gameId}`:**
  * `roomCode` (6 chars), `hostUid`, `status` (`lobby|active|paused|completed|abandoned`), `scale` (`small|medium|large`), `unitSystem` (`metric|imperial`), `players` (`{uid: {name, photoUrl, orderIndex}}`), `answeringPolicy` (`defaultMode`, `perCategoryOverrides`, `askEachTime`, `autoSendGraceSec` — default `45`), `etaFeatureDefault` (bool), `areaPackSummary` (`packId`, `name`, `stationCount`), `cardPackSummary` (`packId`, `name`, `cardCount`), `snapshotStoragePaths` (`areaPackJsonPath`, `cardPackJsonPath` — stored in Cloud Storage to stay well under Firestore's 1 MiB document limit), `currentRoundIndex`, `createdAt`, `endedAt`.
* **`games/{gameId}/rounds/{roundId}`:**
  * `roundNumber`, `hiderUid`, `seekerUids[]`, `phase` (`prep|hiding|seeking|endgame|found`), `startStationId`, `timers` (`prepStartedAt`, `hidingStartedAt`, `hidingEndsAt`, `seekingStartedAt`, `pausedAt`, `totalPausedSec`, `endedAt`), `zoneRadiusMeters` (modified by *Tiny Home* / *Prosperous Home*), `trackerReversed` (bool, *Untethered Spirit*), `activeMaskGeoJson` (simplified remaining valid GeoJSON), `remainingStationIds[]`, `activeQuestionId`, `askedQuestionCounts` (`{qKey: count}`), `bannedQuestionKeys[]` (*Drained Brain*), `activeTimeTraps[]` (public stationId + placedAt), `finalScoreBreakdown`.
* **`games/{gameId}/rounds/{roundId}/questions/{qId}`:**
  * `category`, `questionKey`, `promptText`, `askedByUid`, `askedAt`, `dueAt`, `autoSendAt`, `isHeldByHider` (bool), `seekerPinStart`, `seekerPinEnd`, `mode` (`manual|auto_suggest|auto_send`), `status` (`pending|suggested|answered|vetoed|randomized|expired`), `suggestedAnswer`, `finalAnswer`, `photoStoragePath`, `answeredAt`, `isLate` (bool), `costMultiplier` (1, 2, 3...), `cardRewardDrawn` (count only).
* **`games/{gameId}/rounds/{roundId}/curses/{cId}`:**
  * `cardId`, `title`, `castByUid`, `castAt`, `status` (`active|cleared|expired`), `isBlocker` (bool), `expiresAt`, `metadata` (Hangman state, Travel Agent destination pin, Plagued Word circle, etc.).
* **`games/{gameId}/rounds/{roundId}/events/{eventId}`:**
  * Unified chronological feed for Question answers, Curse photo/video proofs (*Bird Guide*, *Okaihau Express*, *Luxury Car*, *Mediocre Travel Agent* 3 photos), *Data Leak* route declarations, *U-Turn* confirmations, and Time Trap triggers; feeds both live chat/alerts and Step 20's Replay timeline.
* **`games/{gameId}/rounds/{roundId}/hiderPrivate/state`** *(STRICTLY Hider + Admin SDK only)*:
  * `chosenStationId`, `chosenStationName`, `zoneCenterLatLng`, `endgameTriggeredAt`, `deckOrder[]`, `discardPile[]`, `hand[]`, `maxHandSize`, `preTakenPhotos{}` (`{photoKey: storagePath}`), `pendingDrawChoices[]`, `secretGildedQuestionKey`, `soothsayerPredictionKey`, `tricksterChargesRemaining`.
* **`games/{gameId}/archive/summary`:** Compiled post-game scoreboard, round summaries, MVP question stats, and link to compressed replay trace in Storage.

### 7.2 Firebase Realtime Database (RTDB) Paths
* `liveLocations/{gameId}/seekers/{uid}` → `{lat, lng, speedMps, heading, accuracyM, updatedAt}`
* `liveLocations/{gameId}/hiderPrivate/{uid}` → `{lat, lng, speedMps, updatedAt}` *(readable by Hider UID only; readable by Seekers ONLY if `trackerReversed == true`)*
* `transitCache/{regionId}/departures/{stopId}` → `{fetchedAt, departures: [{routeShortName, headsign, departureEpochSec, delaySec, isRealtime}]}` *(strictly future departures only; no past departures)*
* `transitCache/{regionId}/alerts` → `{fetchedAt, alerts: [...]}`
* `presence/{gameId}/{uid}` → `{online: bool, lastSeen}` (managed via `onDisconnect()`).

### 7.3 Security & Storage Rules Summary (Anti-Spoiler + Clean Auth)
* **Require Auth Everywhere:** `request.auth != null` on all Firestore, RTDB, and Storage paths.
* **No Hider Leaks:** `hiderPrivate/state` in Firestore and `liveLocations/{gameId}/hiderPrivate` in RTDB allow `read` **only** when `request.auth.uid == round.hiderUid` (or `trackerReversed == true` for location during *Untethered Spirit*).
* **Server-Authoritative Deck & Auto-Answers:** `deckOrder`, `discardPile`, `activeMaskGeoJson`, and `auto_send` question evaluations are written by Cloud Functions (Admin SDK) so clients cannot accidentally tamper with or inspect deck order.
* **Cloud Storage Media & Snapshots (`storage.rules`):**
  * `games/{gameId}/snapshots/area_pack.json` and `card_pack.json` written once by Cloud Functions on game start, readable by authenticated game participants.
  * `games/{gameId}/media/{eventId}.jpg|.mp4` restricted to authenticated game participants with strict upload size caps (`<= 10 MB` for photos, `<= 50 MB` for short curse videos).

---

## 8. The 22-Step Sequential Implementation Plan

---

### Milestone A — Foundation, Visual Shell, Auth & Static Rules

#### Step 1: Project Scaffolding & Visual App Shell
* **Goal:** Create the Flutter project with complete mobile & web navigation, themed design system, and placeholder screens for every major view—with zero live backend or map dependencies yet.
* **User Input Required (Ask Before Proceeding):**
  * Provide your **GitHub repository URL** (new or existing) for source backups and Codemagic integration.
  * Confirm your chosen **iOS Bundle ID / Android Application ID** (e.g., `com.<yourname>.hideandseek`) and **Apple Developer Team ID**.
  * Confirm **Pixel 9 Pro XL** has Developer Options + USB Debugging enabled and is plugged into your PC.
  * *(Optional for early TestFlight smoke test)* Provide Codemagic App Store Connect API Key details (`Issuer ID`, `Key ID`, `.p8` key) if you want `codemagic.yaml` wired up in Step 1 rather than Step 2.
* **Active Placeholders:**
  * Auth: Mock "Signed in as Dev Player" banner (skipping real sign-in until Step 2).
  * Map Tab: Static gray card saying `"Google Map Placeholder — Step 5"`.
  * Lobby / Game / History / Curator tabs: Clean wireframe cards with `"Coming in Step X"` badges.
* **Files & Components:**
  * `pubspec.yaml` (initial `version: 0.1.0+1`; add `flutter_riverpod`, `go_router`, `freezed_annotation`, `json_annotation`, `intl`, `google_fonts`, `flutter_svg`, `package_info_plus`).
  * `codemagic.yaml` (initial iOS TestFlight workflow skeleton).
  * `lib/main.dart`, `lib/app/design_tokens.dart`, `lib/app/theme.dart`, `lib/app/router.dart`, `lib/app/platform_guards.dart`.
  * `lib/core/widgets/jetlag_hud/version_badge.dart` (displays live `vX.Y.Z+N` from `package_info_plus` in Profile/Settings footer).
  * `assets/textures/print_grain.png` (subtle print texture overlay).
  * Shell scaffolds: Mobile bottom-navigation shell (`Home/Lobby`, `Live Map`, `Questions`, `Deck/Curses`, `History`) and Web Curator sidebar shell (`Area Packs`, `Card Packs`, `Replays & Stats`, plus guard blocking live play routes on `kIsWeb`).
* **Implementation Details:**
  * Build `design_tokens.dart` and `theme.dart` directly from **Section 4** (`Style.png` palette: Midnight Navy `#1E2B3A`, Signal Red `#D94B43`, Warm Marigold `#F4C343`, Sunset Orange `#E87A35`, Expansion Purple `#4E3B7B`, off-white tray `#F2F3F5`), using bold condensed/geometric uppercase headers (`Montserrat` / `Plus Jakarta Sans`), `HIDE+SEEK` header motif, and tabular figures (`FontFeature.tabularFigures()`).
  * Display the live `pubspec.yaml` version (`v0.1.0+1`) in the Settings/Profile footer via `VersionBadge` so Pixel and TestFlight builds can always be verified on-screen.
  * Configure `GoRouter` so `kIsWeb` redirects `/play/*` to `/curator/areas` with a friendly `"Gameplay is mobile-only (iOS/Android)"` notice.
* **Detailed Testing & Verification Protocol:**
  * **Automated:** Run `flutter analyze` (0 errors) and widget smoke test verifying all 5 mobile tabs + 3 Web routes render and Web blocks `/play/*`.
  * **Pixel 9 Pro XL (Direct USB Push):** Run `flutter run -d <pixel-id>`; tap every bottom navigation tab, verify `HIDE+SEEK` header, Midnight Navy/Signal Red styling, `v0.1.0+1` badge visible, portrait/system bar insets, and zero layout overflows.
  * **Chrome Web:** Run `flutter run -d chrome`; verify Web sidebar navigation (`Area Packs`, `Card Packs`, `Replays & Stats`) and verify manually navigating to `#/play/map` redirects to `/curator/areas` with the mobile-only notice.
  * **iPhone 17 Pro (GitHub → Codemagic → TestFlight):** Optional smoke test here (or wait until Step 2 once Firebase + Apple Sign-In are added).
  * **Running Log & GitHub Backup:** Prepend `v0.1.0+1` entry to `PROJECT_LOG.md`, update Section 2 & Section 2.1, commit Step 1 scaffold, and push to GitHub (`feat(step-1): app shell, version badge, and design tokens`).

#### Step 2: Firebase Setup, Local Emulators & Required Sign-In
* **Goal:** Connect the app to Firebase (Auth, Firestore, RTDB, Functions, Storage) with local Firebase Emulators for dev and mandatory **Sign in with Apple + Google Sign-In**.
* **User Input Required (Ask Before Proceeding):**
  * Provide your **Firebase Project ID** (Blaze account) and confirm Auth providers **Google** and **Apple** are enabled in Firebase Console.
  * Run/provide Android **debug & release SHA-1/SHA-256** fingerprints for Firebase Android app registration (so Google Sign-In works on Pixel 9 Pro XL).
  * Provide **Apple Developer Team ID**, **Sign in with Apple Key / Services ID** (for Web), and **Codemagic App Store Connect API Key** (`Issuer ID`, `Key ID`, `.p8`) + Bundle ID setup so Codemagic can sign & upload the first iOS TestFlight build.
* **Active Placeholders:**
  * User Career Stats show `0` across all fields.
  * Saved Games / Area Packs / Card Packs lists show empty-state cards (`"No saved packs yet"`).
* **Files & Components:**
  * `.gitignore`, `firebase.json`, `firestore.rules`, `database.rules.json`, `storage.rules`, `codemagic.yaml` (completed iOS TestFlight signing, base64 `GoogleService-Info.plist` decode, and upload config).
  * `lib/firebase_options.dart` (via `flutterfire configure`).
  * `lib/features/auth/auth_screen.dart`, `lib/features/auth/auth_provider.dart`, `lib/core/models/user_profile.dart`.
* **Implementation Details:**
  * Require authentication in `GoRouter` redirect: unauthenticated users land on `AuthScreen` (`Sign in with Apple` + `Sign in with Google`).
  * On first sign-in, create/merge `users/{uid}` in Firestore (`displayName`, `email`, `photoUrl`, `createdAt`).
  * Deploy initial `firestore.rules` & `database.rules.json` requiring `request.auth != null`.
  * Add a `--dart-define=USE_FIREBASE_EMULATOR=true` flag for safe local testing without touching Blaze quotas.
* **Detailed Testing & Verification Protocol:**
  * **Automated:** Run `flutter analyze`, auth router redirect unit tests, and Firestore security rules emulator test confirming unauthenticated reads/writes are denied.
  * **Pixel 9 Pro XL (Direct USB Push):** Launch app → confirm redirect to `AuthScreen` → sign in with **Google** → verify `users/{uid}` created in Firestore → force-close & reopen app → verify auto-signed-in → sign out → verify redirect back to `AuthScreen`.
  * **Chrome Web:** Sign in with **Google** on Chrome Web → verify same profile loads cleanly.
  * **iPhone 17 Pro (Codemagic → TestFlight):** Deferred until Milestone F (Android-first strategy) — Firebase iOS app (`com.paulmonkey.hideandseek`), `GoogleService-Info.plist`, and Apple Sign-In provider support are wired in code now and will be signed/shipped via Codemagic once Android is largely functional.
  * **GitHub Backup:** Commit and push Step 2 (`feat(step-2): firebase auth, rules, and android-first strategy`).

#### Step 3: Static Game Data — All 80 Questions & 180 Cards
* **Goal:** Embed the complete official Base Game + Expansion Pack Vol. 1 dataset as typed JSON assets and build a searchable, read-only **Rules, Questions & Cards Reference Browser** inside the app.
* **User Input Required (Ask Before Proceeding):**
  * None — fully autonomous step (confirm Pixel 9 Pro XL is connected via USB for testing).
* **Active Placeholders:**
  * Cards and questions are read-only reference items; no deck shuffling, editing, or live gameplay interactions yet.
* **Files & Components:**
  * `assets/seed/base_questions.json` (all 80 questions across 6 categories with S/M/L tags, costs, time limits, and clarifications from `JET_LAG_HIDE_AND_SEEK_REFERENCE.md`).
  * `assets/seed/base_and_exp1_cards.json` (all 180 cards: 67 Time Bonuses, 39 Power-Ups, 74 Curses with Set, Title, Qty, Effect, Casting Cost, Notes, plus *Okaihau Express* lyrics).
  * `assets/icons/questions/*.svg` (crisp white-glyph vector icons for all question types) and `assets/icons/cards/*.svg` (Midnight Navy hexagonal line-art icons for Time Bonuses & Power-Ups).
  * `lib/core/models/question_def.dart`, `lib/core/models/card_def.dart`.
  * `lib/features/reference/reference_browser_screen.dart`.
* **Implementation Details:**
  * Write a quick validation unit test verifying JSON counts match the reference doc (`20 Matching`, `20/21 Measuring`, `4 Thermometer`, `10 Radar`, `8 Tentacles`, `18 Photos`; `100 Base` + `80 Exp 1` = `180 cards`; `24 Base` + `50 Exp 1` = `74 curses`) and store clean **official Metric Edition whole-number cutoffs** alongside Imperial values (`500 m / 1 km` zones; `1 / 5 / 15 / 75 km` Thermometer; `500 m, 1, 2, 5, 10, 15, 40, 80, 160 km` Radar; `2 / 25 km` Tentacles).
  * Style the Question Browser using the **6-Color Square Icon Tile Grid** (`Question Overview.png` aesthetic: `#253447` Matching, `#46A049` Measuring, `#F7C948` Thermometer, `#F27935` Radar, `#9368B7` Tentacles, `#7FB2D4` Photos) and style Card previews after [Hand.png](file:///c:/Project%20Files/hide_and_seek/Reference%20Images/Hand.png) & [Card Selection.png](file:///c:/Project%20Files/hide_and_seek/Reference%20Images/Card%20Selection.png) (sharp-cornered pure white `#FFFFFF` cards with bold Midnight Navy `#1E2B3A` hexagonal line-art icons for Time Bonuses/Power-Ups, left-aligned uppercase titles + body + bold `CASTING COST:` footers for Curses, paired with Base Navy / Expansion Purple `#4E3B7B` set badges from `Style.png`).
  * Add filter chips (`Base`, `Expansion 1`, `Time Bonus`, `Power-Up`, `Curse`, plus Game Size selector `S / M / L` and `Metric / Imperial` unit toggle highlighting active values).
* **Detailed Testing & Verification Protocol:**
  * **Automated:** Run unit tests asserting exact counts (`80` questions, `180` total card copies, `74` unique curses, `12` power-up types, `8` time-bonus tiers, non-empty *Okaihau Express* lyrics) and `flutter analyze`.
  * **Pixel 9 Pro XL (Direct USB Push):** Open Reference Browser → toggle `S / M / L` and confirm Time Bonus / Curse numbers switch dynamically → search `"Okaihau"`, `"Trickster"`, `"Coastline"` → verify card faces & 6-color question tiles render without text clipping.
  * **Chrome Web:** Verify wide-screen 6-column Question Menu layout renders cleanly.
  * **iPhone 17 Pro (TestFlight):** Pixel-only step (no Codemagic build needed yet).
  * **GitHub Backup:** Commit and push Step 3 (`feat(step-3): static 80 questions and 180 cards browser`).

#### Step 4: Custom Card Pack Builder & Firestore Persistence
* **Goal:** Allow players (on Web & Mobile) to create, customize, save, duplicate, and reload **Card Packs** in Firestore (Base ± Expansion 1, toggle cards on/off, edit text/quantities/S-M-L numbers, add custom cards).
* **User Input Required (Ask Before Proceeding):**
  * None — uses Step 2 Firebase Auth/Firestore (confirm Pixel 9 Pro XL is connected via USB).
* **Active Placeholders:**
  * Card Packs are saved to Firestore but not yet attached to live game rooms (Lobby still placeholder).
* **Files & Components:**
  * `lib/core/models/card_pack.dart`, `lib/features/card_packs/card_pack_repository.dart`.
  * `lib/features/card_packs/card_pack_list_screen.dart`, `lib/features/card_packs/card_pack_editor_screen.dart`.
* **Implementation Details:**
  * Provide preset starter templates: `"Standard Base Game (100)"` and `"Base + Expansion 1 (180)"`.
  * Include toggles for `Include Base`, `Include Expansion 1`, quick-filter presets (e.g., `"Hide money-spending curses"`), per-card enable/disable switch, quantity stepper, inline editor for Title/Effect/Cost/S-M-L values, and `"Add Custom Card"` modal (with live card-face preview using the pure white `#FFFFFF` + `#1E2B3A` `Hand.png` card layout).
  * Display live deck balance pie/bar (`% Time Bonus / % Power-Up / % Curse`) compared against the rulebook's `50% / 25% / 25%` guideline.
  * Support editing configurable rule defaults (`Move` `[10, 20, 60]` min, `Time Trap` `10` min/hr, `Nothing` behavior).
* **Detailed Testing & Verification Protocol:**
  * **Automated:** Unit test serialization round-trip (`CardPack.toJson/fromJson`), total card count calculation, and deck-ratio percentage math.
  * **Chrome Web:** Create `"Casual No-Spend Exp 1"` pack, toggle off money curses, edit `Time Trap` minutes, add 1 custom curse, save → refresh browser → confirm saved pack reloads intact.
  * **Pixel 9 Pro XL (Direct USB Push):** Sign in with same account → confirm `"Casual No-Spend Exp 1"` syncs immediately from Firestore → duplicate it, delete the copy, and verify persistence across app restart.
  * **iPhone 17 Pro (TestFlight):** Pixel-only step (no Codemagic build needed yet).
  * **GitHub Backup:** Commit and push Step 4 (`feat(step-4): custom card pack builder and firestore persistence`).

---

### Milestone B — Google Maps, Lower Mainland Data & Area Pack Curator

#### Step 5: Google Maps Integration & Uncluttered Custom Map Style
* **Goal:** Replace the Map placeholder with a real **Google Map** centered on Metro Vancouver, configured with an uncluttered Map Style JSON and **Street View disabled**.
* **User Input Required (Ask Before Proceeding):**
  * Provide your **3 platform-restricted Google Maps API Keys** from Google Cloud Console (Blaze account):
    1. **Android Maps SDK Key** (restricted to Android package name + Pixel/CI SHA-1).
    2. **iOS Maps SDK Key** (restricted to your iOS Bundle ID).
    3. **Web Maps JS Key** (restricted to `localhost` + `*.web.app`).
  * Confirm **Google Cloud billing budget alerts** (`$5 / $15 / $25`) are configured.
* **Active Placeholders:**
  * Map shows only the base map and current device dot—no curated stations, polygons, or live multiplayer pins yet.
* **Files & Components:**
  * `assets/map_styles/uncluttered_transit.json` (hides default Google business/POI icons while keeping streets, parks, water, and transit lines clear).
  * `ios/Runner/AppDelegate.swift` & `Info.plist`, `android/app/src/main/AndroidManifest.xml`, `web/index.html` (Google Maps API keys with platform restrictions).
  * `lib/features/gameplay/map/game_map_widget.dart`.
* **Implementation Details:**
  * Author `uncluttered_transit.json` to mirror [Maps.png](file:///c:/Project%20Files/hide_and_seek/Reference%20Images/Maps.png) and [Seeker Map.png](file:///c:/Project%20Files/hide_and_seek/Reference%20Images/Seeker%20Map.png): pale powder-blue water (`#9EC6DC`), crisp off-white land (`#F5F7F8`), delicate warm-tan/gold roads (`#D9C9A3`), muted out-of-play regions (`#CDD7DC`), bold rounded transit polylines, and dark-navy rectangular station label pills (`#1D2D3E`) with pushpins.
  * Set `streetViewControl: false` (Web) and ensure no Street View launch links/gestures exist anywhere on mobile, honoring the game's strict anti-Street-View rule.
* **Detailed Testing & Verification Protocol:**
  * **Automated:** `flutter analyze` and JSON syntax validation test for `uncluttered_transit.json`.
  * **Pixel 9 Pro XL (Direct USB Push):** Open Live Map tab → verify map centers on Vancouver (`49.2827, -123.1207`), displays `#9EC6DC` water / `#F5F7F8` land / `#D9C9A3` roads, shows zero Google business/restaurant icons, and panning/zooming is 60fps with zero Street View controls.
  * **Chrome Web:** Open Curator map preview → verify Maps JS key loads without console errors and Street View Pegman is absent.
  * **iPhone 17 Pro (GitHub → Codemagic → TestFlight Checkpoint #2):** Push to GitHub → Codemagic TestFlight → install on wife's **iPhone 17 Pro** → verify iOS Maps SDK key renders the exact uncluttered map without blank tiles or key-restriction errors.
  * **GitHub Backup:** Commit and push Step 5 (`feat(step-5): google maps with jet lag cartographic style`).

#### Step 6: TransLink GTFS Static Ingestion Pipeline
* **Goal:** Build the offline/scheduled ingestion CLI (`tools/gtfs_ingest`) that downloads TransLink's **GTFS Static** bundle, classifies routes into gameplay tiers, clusters opposite-direction bus stops into single logical station hubs, and uploads `gtfs_normalized.json` to Cloud Storage.
* **User Input Required (Ask Before Proceeding):**
  * Confirm agreement with **TransLink GTFS Static** terms of use (no API key needed for static ZIP download) and confirm Firebase Admin / Storage upload credentials (`serviceAccountKey.json` stored outside git, or `gcloud auth application-default login`).
* **Active Placeholders:**
  * Ingestion runs as a standalone CLI script; Area Pack Curator UI does not consume it until Step 8 (previewable via a simple debug station-layer toggle on Step 5's map if helpful).
* **Files & Components:**
  * `tools/gtfs_ingest/ingest_gtfs.py` (or TypeScript), `tools/gtfs_ingest/config_lower_mainland.json`.
  * Output schema in Cloud Storage: `regions/lower_mainland_bc/gtfs_normalized.json`.
* **Implementation Details:**
  * Parse `stops.txt`, `routes.txt`, `trips.txt`, `stop_times.txt`, and `shapes.txt`.
  * Tag routes into 4 gameplay tiers:
    1. `rail_ferry`: SkyTrain (Expo, Millennium, Canada Line) + SeaBus
    2. `rapidbus`: R1–R6 + 99 B-Line
    3. `wce`: West Coast Express (flagged `peakOnly: true`)
    4. `ftn_bus`: Remaining frequent/local bus routes
  * **Directional Stop Clustering:** Merge bus stops within ~60m sharing a base intersection/station name (e.g., EB/WB stops) into one logical hub `{hubId, name, lat, lng, childStopIds[], routeIds[], tiers[]}` so the map avoids duplicate dots while still querying all `childStopIds` for live departures.
  * Map each hub to its official station character length (`name.length`) for *Station Name Length* Matching questions.
* **Detailed Testing & Verification Protocol:**
  * **Automated:** Run `pytest` on `ingest_gtfs.py` verifying: ~56 SkyTrain/SeaBus hubs, R1–R6 + 99 B-Line tagged `rapidbus`, WCE tagged `peakOnly: true`, zero duplicate opposite-direction bus hubs within 60m sharing a normalized name, and valid `name.length` integers.
  * **Pixel 9 Pro XL (Direct USB Push):** Optional quick debug toggle on Map tab showing loaded SkyTrain + SeaBus pins from `gtfs_normalized.json` to visually confirm coordinates align with real Metro Vancouver stations.
  * **iPhone 17 Pro (TestFlight):** Pixel-only / CLI step (no Codemagic build needed).
  * **GitHub Backup:** Commit and push Step 6 (`feat(step-6): translink gtfs static ingestion and hub clustering`, ensuring no `serviceAccountKey.json` is committed).

#### Step 7: Municipality Polygons, Landmasses, Elevation DEM & Auto-Seeded POIs
* **Goal:** Extend `tools/gtfs_ingest` to fetch **OpenStreetMap boundaries** (Metro Vancouver's 21 municipalities + Vancouver's 22 neighborhoods as 4th Admin Division + island Landmasses) and **auto-seeded POI lists** across all game categories, plus ground elevation for Sea Level questions.
* **User Input Required (Ask Before Proceeding):**
  * None — uses open Overpass/OSM and open elevation DEM data (confirm Metro Vancouver seed output looks reasonable when reviewing Step 8).
* **Active Placeholders:**
  * Data populates `regions/lower_mainland_bc` in Firestore; Web Curator UI to edit them is built next in Step 8.
* **Files & Components:**
  * `tools/gtfs_ingest/ingest_osm.py`, `tools/gtfs_ingest/dem_lookup.py`.
  * `lib/core/models/region_data.dart`, `lib/core/models/poi_item.dart`.
* **Implementation Details:**
  * Query Overpass API for Metro Vancouver municipalities (`admin_level=8`), Vancouver neighborhoods (`admin_level=10` / local neighborhood relations), island landmasses (`Lulu Island`, `Sea Island`, `Annacis Island`, `Barnston Island`, `Bowen Island`, `Mainland`), and POIs matching all game categories (`commercial_airport`, `amusement_park`, `zoo`, `aquarium`, `golf_course`, `museum`, `movie_theater`, `hospital`, `library`, `foreign_consulate`, `park`, `mountain`, `body_of_water`, `coastline`, `high_speed_rail`).
  * Attach elevation (meters) to each station hub and sample grid using free open DEM data (or SRTM/Open-Elevation during ingest) so Sea Level comparisons don't depend on noisy phone barometers.
  * Simplify boundary polygons (Douglas-Peucker) so Firestore documents stay lightweight and Google Maps renders smoothly.
  * Design the config file (`config_lower_mainland.json`) generically so future regions (Victoria BC, Seattle, European cities) just supply a bounding box + GTFS URL.
* **Detailed Testing & Verification Protocol:**
  * **Automated:** Run `pytest` on `ingest_osm.py` verifying all 21 Metro Vancouver municipalities, Vancouver's 22 neighborhoods, expected islands (`Lulu Island`, `Sea Island`, etc.), YVR/YXX airports, Vancouver Aquarium, PNE/Playland, non-empty elevation values, and Firestore doc size `< 900 KB` per document.
  * **Pixel 9 Pro XL (Direct USB Push):** Confirm `RegionData` model deserializes `regions/lower_mainland_bc` from Firestore cleanly via a quick debug check or unit/integration test.
  * **iPhone 17 Pro (TestFlight):** Pixel-only / CLI step (no Codemagic build needed).
  * **GitHub Backup:** Commit and push Step 7 (`feat(step-7): osm municipalities, landmasses, elevation, and pois`).

#### Step 8: Web Area Pack Curator Studio (Municipalities, Borders, Stations & POIs)
* **Goal:** Build the desktop/tablet-friendly **Flutter Web Area Pack Curator** where players select municipalities, draw/exclude borders, toggle transit tiers, add/edit/delete stations and POIs, auto-compute suggested game scale, and save reusable Area Packs.
* **User Input Required (Ask Before Proceeding):**
  * Tell me the **first 2–3 Vancouver Area Packs** you want to build and validate during testing (e.g., `"Vancouver Only Small"`, `"North Shore Small"`, `"Metro Van SkyTrain + RapidBus Medium"`).
* **Active Placeholders:**
  * Live multiplayer room creation still uses placeholder pack selection until Step 10; Curator Studio focuses purely on building/saving packs.
* **Files & Components:**
  * `lib/core/models/area_pack.dart`, `lib/features/area_packs/area_pack_repository.dart`.
  * `lib/features/area_packs/curator/area_curator_screen.dart` (split-pane: interactive Google Map on right, tabbed inspector on left).
  * `lib/features/area_packs/curator/municipality_selector.dart`, `border_drawer.dart`, `poi_editor_panel.dart`, `station_filter_panel.dart`.
  * Mobile read-only viewer + quick-clone screen in `lib/features/area_packs/area_pack_picker_screen.dart`.
* **Implementation Details:**
  * **Step-by-step Curator flow inside the Studio:**
    1. Pick Region (`Lower Mainland, BC`) & enter Pack Name (e.g., `"North Shore + Downtown"`).
    2. Toggle **Municipalities** (e.g., North Van City + District + West Van, or Vancouver only, or full Metro Van); map highlights combined boundary immediately and auto-fits (`CameraUpdate.newLatLngBounds`) to center and zoom on the tightest bounds framing the entire playable area.
    3. Optionally draw **Custom Border Override** or **Safety Exclusion Zones** (e.g., industrial ports/unsafe blocks).
    4. Toggle **Transit Tiers** (`SkyTrain + SeaBus`, `RapidBus`, `WCE`, `FTN Buses`) + individually toggle/add/remove stations inside the boundary.
    5. Review **Auto-Seeded POIs** by category (`Zoos`, `Aquariums`, `Museums`, `Hospitals`, `Libraries`, `Airports`, `Consulates`, `Parks`, `Landmasses`, etc.) — click map or list to **toggle, rename, adjust coordinates, add custom POI, or delete**.
    6. Live **Scale Advisor** computes station count & area (sq mi) and suggests `Small` (30–100 stations), `Medium` (100–500), or `Large` (500+), while letting the user override.
    7. Opening a saved Area Pack (and tapping the Recenter button on `GameMapWidget`) auto-fits the camera via `CameraUpdate.newLatLngBounds` at the closest zoom that frames the entire playable zone centered on screen.
* **Detailed Testing & Verification Protocol:**
  * **Automated:** Unit tests for polygon union/exclusion containment, station count filter, and Scale Advisor (`Small`/`Medium`/`Large`) thresholds.
  * **Chrome Web:** Build and save `"North Shore Small"` and `"Metro Van SkyTrain + RapidBus Medium"`; add a custom POI, delete a bogus OSM pin, draw an exclusion polygon, save → hard refresh browser → reload and verify all edits persisted.
  * **Pixel 9 Pro XL (Direct USB Push):** Open Area Packs picker on Pixel → verify both newly saved packs appear, preview their boundary/stations/POI counts on the Pixel map, and test quick-cloning one.
  * **iPhone 17 Pro (TestFlight):** Pixel + Web step (no Codemagic build needed yet).
  * **GitHub Backup:** Commit and push Step 8 (`feat(step-8): web area pack curator studio and mobile picker`).

#### Step 9: Live Future Departures (GTFS-RT) & Toggleable Point-to-Point Transit ETA
* **Goal:** Wire up tapping any transit stop on the map to show **live upcoming departures & service alerts** (always ON, **no past departures**) plus a user-toggleable **Point-to-Point Transit ETA** button powered by Google Routes API.
* **User Input Required (Ask Before Proceeding):**
  * Provide your **TransLink Developer Portal API Key** (free registration on `translink.ca`) so we can store it in **Firebase Secret Manager** (`TRANSLINK_API_KEY`).
  * Confirm **Google Routes API** is enabled in Google Cloud Console and provide a server-restricted **Google Routes API Key** stored in **Firebase Secret Manager** (`GOOGLE_ROUTES_API_KEY`).
* **Active Placeholders:**
  * Stop sheet works standalone on the Map tab; no live game clock or Hiding Zone radius overlays yet.
* **Files & Components:**
  * `functions/src/transit/getStopDepartures.ts` (polls/caches `https://gtfsapi.translink.ca/v3/gtfsrealtime` & `gtfsalerts` into RTDB `transitCache/{regionId}`, filters strictly `departureEpochSec >= nowEpochSec`, falls back to GTFS Static scheduled upcoming departures if RT isn't available for a trip).
  * `functions/src/transit/getTransitEta.ts` (calls Google Routes API `computeRoutes` with `travelMode: TRANSIT` + 2-minute cache).
  * `lib/features/gameplay/transit/stop_details_sheet.dart`, `lib/features/gameplay/transit/eta_toggle_provider.dart`.
* **Implementation Details:**
  * Tapping any station hub opens `StopDetailsSheet` showing upcoming departures sorted chronologically (route badge, headsign, `"In 4 min (RT)"` or scheduled time, service alerts banner).
  * **Past departures are NOT fetched or displayed.**
  * Add an **ETA Toggle (`ON / OFF`)** in the map HUD & stop sheet: when `ON`, tapping `"Transit ETA from Here"` calls `getTransitEta` using the user's current GPS and displays travel time + legs summary.
* **Detailed Testing & Verification Protocol:**
  * **Automated:** TypeScript unit tests for `getStopDepartures` confirming `departureEpochSec < now` is always stripped (zero past departures) and `getTransitEta` 2-minute cache hits avoid duplicate API calls.
  * **Pixel 9 Pro XL (Direct USB Push):** Tap Waterfront Station, Commercial-Broadway, and a RapidBus stop on Pixel → verify upcoming real-time departures & alerts appear within 1–2s and zero past departures show. Toggle **Point-to-Point ETA ON** → tap `"Transit ETA from Here"` on a distant station → verify route legs & ETA display; toggle **ETA OFF** → verify button disappears and Firebase Function logs show zero Routes calls.
  * **iPhone 17 Pro (TestFlight):** Pixel-only step (will be verified on iPhone in Step 10's TestFlight checkpoint).
  * **GitHub Backup:** Commit and push Step 9 (`feat(step-9): live future translink departures and toggleable eta`).

#### Step 10: Game Lobby, Room Codes, Pack Snapshotting & Role Assignment
* **Goal:** Enable authenticated friends to host a game, pick a saved **Area Pack**, **Card Pack**, **Game Scale**, and **Answering Mode Policy**, invite 1–3 friends via a 6-character Room Code, assign roles (`1 Hider` vs. `1–3 Seekers`), and snapshot packs onto the game instance.
* **User Input Required (Ask Before Proceeding):**
  * Have a **second signed-in account** ready on your wife's **iPhone 17 Pro** (different Google/Apple ID from your Pixel 9 Pro XL) so we can run true 2-device multiplayer lobby tests.
* **Active Placeholders:**
  * Clicking `"Start Round"` transitions into a basic Game Shell screen showing players, roles, and chosen packs—timers, GPS, questions, and cards remain placeholders until Steps 11–18.
* **Files & Components:**
  * `lib/core/models/game_session.dart`, `lib/features/home/home_screen.dart` (with `"Resume Active Game"` banner), `lib/features/game_lobby/create_game_screen.dart`, `lib/features/game_lobby/join_game_screen.dart`, `lib/features/game_lobby/lobby_room_screen.dart`.
  * `functions/src/game/createGame.ts` (generates unique 6-char room code, writes immutable `area_pack.json` & `card_pack.json` snapshots to Cloud Storage `games/{gameId}/snapshots/` so `games/{gameId}` stays well under Firestore's 1 MiB limit).
* **Implementation Details:**
  * Enforce **2 to 4 players** (1 Hider + 1–3 Seekers), **Transit-only** ruleset, randomized or host-adjusted hiding rotation order.
  * When launching or opening an active game map, auto-fit the initial camera (`CameraUpdate.newLatLngBounds`) and Recenter button to the active game's **Area Pack playable bounds** (closest zoom framing the whole playable area, centered).
  * Select **`unitSystem`** (`metric` default for Lower Mainland, BC; toggleable to `imperial`).
  * Configure **Answering Mode Policy** (`Manual`, `Auto-Suggest + Confirm`, `Auto-Send (Reaction Window)`, or `Ask Each Question`, plus per-category overrides where Photos are always `Manual`) and **`autoSendGraceSec`** (`30s / 45s / 60s` grace window before auto-send, with `Hold` up to `4:55`).
  * Also allow configuring default **Point-to-Point ETA** toggle (`ON / OFF`).
* **Detailed Testing & Verification Protocol:**
  * **Automated:** Cloud Functions unit test verifying room code uniqueness, 2–4 player bounds, and immutable `areaPackSnapshot`/`cardPackSnapshot` copy.
  * **Pixel 9 Pro XL (Direct USB Push):** Host game on Pixel (`North Shore Small` + `Base + Exp 1` pack), confirm 6-char room code displays and answering mode toggles save.
  * **iPhone 17 Pro (GitHub → Codemagic → TestFlight Checkpoint #3):** Push to GitHub → Codemagic TestFlight → install on wife's **iPhone 17 Pro** → join Pixel's room code → verify live roster updates on both screens, verify Step 9's live stop departures also work on iPhone, randomize roles, and tap `"Start Round"`.
  * **GitHub Backup:** Commit and push Step 10 (`feat(step-10): multiplayer lobby, room codes, and pack snapshotting`).

#### Step 11: Round State Machine, Server-Anchored Timers, Pause/Rest & Hiding Zone Lock-In
* **Goal:** Implement the full round lifecycle (`Prep → Hiding → Seeking → Endgame → Found`) with server-timestamped countdowns/stopwatches, Pause & Rest Period support, and Hiding Zone station lock-in.
* **User Input Required (Ask Before Proceeding):**
  * None — uses existing Pixel 9 Pro XL + iPhone 17 Pro test accounts (confirm both devices are handy for timer sync check).
* **Active Placeholders:**
  * Endgame transition is triggered via a temporary dev button or Step 13's GPS trigger; Questions/Deck tabs still show placeholders.
* **Files & Components:**
  * `lib/features/gameplay/state/round_state_provider.dart`, `lib/features/gameplay/state/round_hud_bar.dart`.
  * `lib/core/widgets/jetlag_hud/broadcast_timer_card.dart` (modeled directly on [Timers and Curses.png](file:///c:/Project%20Files/hide_and_seek/Reference%20Images/Timers%20and%20Curses.png)).
  * `lib/features/gameplay/map/hiding_zone_picker_sheet.dart`.
  * `functions/src/game/roundTransitions.ts`.
* **Implementation Details:**
  * **Broadcast Timer & Standings HUD:** Render the active clock in an off-white `#F4F5F7` broadcast card with tabular bold `#1E2B3A` `HH:MM:SS` digits, vertical right-edge accent stripe, metallic **1st** (`#C59B27`), **2nd** (`#9DA3A8`), **3rd** (`#C28550`) rank rows, and square player photo thumbnails.
  * **Prep (≤10 min):** Shows starting station, role badge (`HIDER` / `SEEKER`), and `"Start Hiding"` button.
  * **Hiding Period (30 / 60 / 180 min):** Countdown synced via `serverTimestamp() + duration` (client computes `now + serverOffset` so device clock skew or tunnels never desync timers). Hider selects their **Center Transit Station** from valid `areaPackSnapshot` stations; if timer hits `0` without picking, auto-locks nearest valid station or prompts immediately.
  * **Hiding Zone Circle:** Drawn **ONLY on the Hider's map** (`500 m` / `¼ mi` S/M, `1 km` / `½ mi` L per `unitSystem`) inside `hiderPrivate/state`.
  * **Pause / Multi-Day Rest Period & Early Abandon:** Any player can pause (records `pausedAt`); resuming accumulates `totalPausedSec` so elapsed hiding time stays exact. Host also has an `"End / Abandon Game Early"` control (`status = 'abandoned'`) so test or aborted runs cleanly stop TransLink GTFS-RT polling.
* **Detailed Testing & Verification Protocol:**
  * **Automated:** Unit tests for server-offset clock math, pause/resume `totalPausedSec` accumulation, and Firestore rule denying Seeker reads on `hiderPrivate/state`.
  * **Pixel 9 Pro XL + Android Emulator (Local 2-Client Sync Check):** Run a shortened 1-minute dev hiding timer across Pixel (Hider) and Android Emulator (Seeker) → verify synchronized clocks within <1s, Hiding Zone circle draws only on Pixel, pause/resume preserves exact elapsed time, Broadcast Timer Card (`HH:MM:SS`) has zero digit jitter, and `"End / Abandon Game"` cleanly exits.
  * **iPhone 17 Pro (TestFlight):** Verified together with Step 12's TestFlight checkpoint.
  * **GitHub Backup:** Commit and push Step 11 (`feat(step-11): round state machine, broadcast timer hud, and zone lock-in`).

#### Step 12: Background Live GPS Tracking (RTDB), Role-Based Visibility & Offline Breadcrumb Buffering
* **Goal:** Stream live background GPS from players to Firebase RTDB with strict role-based visibility (Seekers visible to everyone; Hider strictly private in `hiderPrivate`) and local offline queuing for SkyTrain tunnels.
* **User Input Required (Ask Before Proceeding):**
  * Physically tap **"Allow all the time" / "Always"** background location permission prompts on both **Pixel 9 Pro XL** and **iPhone 17 Pro**, and confirm you can do a short 5-minute walk/drive with screen locked.
* **Active Placeholders:**
  * Breadcrumbs are recorded into a local/RTDB buffer for future replay (Step 20), though the Replay UI isn't built yet.
* **Files & Components:**
  * `pubspec.yaml` (add `geolocator`, plus iOS `UIBackgroundModes: location` & Android Foreground Service notification config).
  * `lib/features/gameplay/location/location_service.dart`, `lib/features/gameplay/location/offline_breadcrumb_queue.dart`.
  * `lib/core/widgets/jetlag_hud/avatar_teardrop_pin.dart` (generates custom Google Maps `BitmapDescriptor` markers styled after [Seeker Map.png](file:///c:/Project%20Files/hide_and_seek/Reference%20Images/Seeker%20Map.png)).
  * `database.rules.json` (enforce `hiderPrivate` read rule unless `trackerReversed == true`).
* **Implementation Details:**
  * **iOS & Android Background Location Config:** Configure `AppleSettings(allowBackgroundLocationUpdates: true, pauseLocationUpdatesAutomatically: false, showBackgroundLocationIndicator: true, activityType: ActivityType.otherNavigation)` plus `NSLocationAlwaysAndWhenInUseUsageDescription` + `UIBackgroundModes: location` in `Info.plist`, and an Android Foreground Service notification on Pixel.
  * Throttle live RTDB updates (`10–15s` or `25m` movement; `5s` when Hider is in Endgame) and record timestamped breadcrumbs locally (`sqflite` or Hive/JSON ring buffer) whenever cellular signal drops in tunnels, flushing automatically on reconnect.
  * **Role Visibility & Pin Styling:**
    * Render moving players as circular white-and-sky-blue teardrop photo avatar pins topped with a slightly tilted dark-navy (`#1D2D3E`) uppercase pill (`SEEKERS` / player label).
    * Hider sees all Seekers' moving pins + heading + last-updated badge.
    * Seekers see each other's pins (if 2–3 Seekers) + their own pin—**never** the Hider's pin (unless *Curse of the Untethered Spirit* flips `trackerReversed`).
* **Detailed Testing & Verification Protocol:**
  * **Automated:** RTDB rules emulator test confirming Seekers receive `PERMISSION_DENIED` on `liveLocations/{gameId}/hiderPrivate` unless `trackerReversed == true`; unit test verifying offline queue flushes breadcrumbs in timestamp order on reconnect.
  * **Pixel 9 Pro XL (Direct USB Push):** Join test room as Seeker → lock Pixel screen for 5 minutes while walking outside → confirm persistent foreground location notification stays active and RTDB coordinates update continuously; briefly toggle Airplane Mode for 60s then reconnect and verify buffered breadcrumbs backfill.
  * **iPhone 17 Pro (GitHub → Codemagic → TestFlight Checkpoint #4):** Push to GitHub → Codemagic TestFlight → install on wife's **iPhone 17 Pro** → test Pixel (Hider) vs. iPhone (Seeker) with iPhone screen locked/switched to Apple Maps for 5 minutes → confirm teardrop `SEEKERS` avatar pin keeps updating smoothly on Pixel's map, and confirm iPhone Seeker cannot see Pixel Hider's pin.
  * **GitHub Backup:** Commit and push Step 12 (`feat(step-12): background gps tracking, teardrop pins, and offline buffer`).

#### Step 13: Private Hider-Only Endgame Detection & Push Notifications (FCM)
* **Goal:** Automatically detect when Seekers enter the Hider's Hiding Zone **off-transit**, privately transition the round to `Endgame` for the Hider (alerting *only* the Hider to freeze), and deliver reliable FCM push notifications for all phase/timer events.
* **User Input Required (Ask Before Proceeding):**
  * Upload your **Apple Push Notification service (APNs) `.p8` key, Key ID, and Team ID** into **Firebase Console → Project Settings → Cloud Messaging (Apple app config)** so background FCM pushes wake up your wife's **iPhone 17 Pro**.
  * Approve Push Notification permission prompts on both **Pixel 9 Pro XL** and **iPhone 17 Pro**.
* **Active Placeholders:**
  * Question/Curse push triggers are wired to Step 14/18 events once built; Step 13 verifies Endgame + Pause/Resume notifications.
* **Files & Components:**
  * `functions/src/location/checkEndgame.ts` (scheduled/RTDB-triggered distance + off-transit speed heuristic check against `hiderPrivate.zoneCenterLatLng` and `zoneRadiusMeters`).
  * `functions/src/notifications/sendPush.ts`.
  * `lib/core/services/push_notification_service.dart`.
* **Implementation Details:**
  * **Off-Transit Check:** Seekers are inside `zoneRadiusMeters` AND sustained speed is walking-pace (e.g., `< 2.5 m/s` for ≥20s or Seekers confirm/stop at station) so passing through at 70 km/h on SkyTrain does *not* falsely trigger Endgame. Also allow a manual `"Seekers Entered Zone (Start Endgame)"` override for the Hider.
  * **Spoiler-Free Alerting:** Send high-priority FCM push **only to `hiderUid`**: `"Seekers are in your zone off-transit — Endgame started! Freeze in your hiding spot."` Seekers' UI remains unchanged (`Seeking`) so they get zero leak.
* **Detailed Testing & Verification Protocol:**
  * **Automated:** Cloud Functions unit test for `checkEndgame` verifying `speed = 18 m/s` inside zone does NOT trigger Endgame, while `speed = 1.2 m/s` for ≥20s inside zone DOES trigger `endgameTriggeredAt` and targets ONLY `hiderUid` tokens.
  * **Pixel 9 Pro XL (Direct USB Push):** Run as Hider on Pixel → simulate/walk Seeker into zone → verify Pixel receives background FCM notification + sound/vibration even with screen locked; also test driving past at transit speed to confirm zero false Endgame trigger.
  * **iPhone 17 Pro (GitHub → Codemagic → TestFlight Checkpoint #5):** Push to GitHub → Codemagic TestFlight → install on **iPhone 17 Pro** → swap roles so iPhone is Hider (screen locked) and Pixel walks into zone → verify iPhone wakes with APNs/FCM Endgame alert while Pixel Seeker UI shows **zero** Endgame spoiler.
  * **GitHub Backup:** Commit and push Step 13 (`feat(step-13): hider-only endgame detection and fcm/apns push`).

---

### Milestone D — Question Workflow, Auto-Answering & Interactive Map Cutdown

#### Step 14: End-to-End Question & Answer Flow (Manual Mode, Photos & Timers)
* **Goal:** Build the Investigation Book UI and complete 1-question-at-a-time Q&A pipeline in **Manual Mode**, including 5m/10m/20m server-anchored timers, late-answer clock-pause penalty, 2×/3× re-ask tracking, Photo uploads, and the Hider's **Pre-Taken Photo Vault**.
* **User Input Required (Ask Before Proceeding):**
  * Approve **Camera** and **Photo Library** permissions on **Pixel 9 Pro XL** (and **iPhone 17 Pro** when tested in Step 16/18).
* **Active Placeholders:**
  * Auto-Suggest / Auto-Send modes are mocked as `"Manual Fallback"` until Step 15.
  * Answering a question updates the Investigation Book log, but does **not** yet carve the map (Step 16) or deal cards (Step 17).
* **Files & Components:**
  * `lib/features/gameplay/questions/investigation_book_screen.dart` (modeled after [Question Overview.png](file:///c:/Project%20Files/hide_and_seek/Reference%20Images/Question%20Overview.png) & [Question Overview 2.png](file:///c:/Project%20Files/hide_and_seek/Reference%20Images/Question%20Overview%202.png): full-width Signal Red `QUESTION MENU` / category-colored header banners with subtle print grain, `#F2F3F5` tray, 6 color-coded columns/tabs of square white-glyph tiles with `DRAW X, PICK Y` subtitles, asked-count badges `1× / 2×`, dimmed asked/unavailable states, and banned-question locks).
  * `lib/features/gameplay/questions/ask_question_sheet.dart` (handles Thermometer Start Pin → Travel → End Pin flow, Radar custom distance input, Transit Line screenshot attachment, ambiguity clarification note).
  * `lib/features/gameplay/questions/hider_answer_sheet.dart` (countdown bar, `"I cannot answer"` option during Endgame/out-of-bounds, camera/gallery upload, Pre-Taken Photo Vault picker).
  * `functions/src/questions/onQuestionTimeout.ts`.
* **Implementation Details:**
  * Enforce **1 active question at a time** (matching official rules).
  * Compress uploaded photos client-side before pushing to Cloud Storage (`games/{gameId}/media/{eventId}.jpg`) and log the answer into both `questions/{qId}` and the unified `events/{eventId}` feed.
  * If `now > dueAt` without an answer, automatically pause the Hider's hiding clock (`isLate = true`) until answered, and flag `cardRewardDrawn = 0`.
  * Allow the Hider to pre-shoot station/street/park photos during the Seeking phase and store them in `Pre-Taken Photo Vault` for instant 1-tap submission later.
* **Detailed Testing & Verification Protocol:**
  * **Automated:** Unit/Functions tests for 1-active-question lock, 2×/3× re-ask multiplier increments, and timeout clock-pause flag (`isLate = true`, `cardRewardDrawn = 0`).
  * **Pixel 9 Pro XL + Android Emulator (Local 2-Client Sync Check):** Test all 6 category tiles (`Question Overview.png` grid), verify `Tentacles` dims out in `Small` games, ask a 2-step Thermometer question from Emulator Seeker, upload a compressed Photo from Pixel camera + Pre-Taken Photo Vault, re-ask same question (`2×` badge), and let one question expire to confirm Hider clock pauses automatically until answered.
  * **iPhone 17 Pro (TestFlight):** Pixel-only step (2-device Q&A verified alongside Step 16's TestFlight checkpoint).
  * **GitHub Backup:** Commit and push Step 14 (`feat(step-14): manual q&a, photo vault, and response timers`).

#### Step 15: Automatic & Auto-Suggest Question Evaluation Engine
* **Goal:** Implement server-side spatial/data calculation in Cloud Functions for **Matching, Measuring, Thermometer, Radar, and Tentacles**, supporting **Manual**, **Auto-Suggest + Hider Confirm**, and **Auto-Send** modes (respecting *Curse of the Trickster*).
* **User Input Required (Ask Before Proceeding):**
  * None — server-side Cloud Functions logic (confirm Pixel 9 Pro XL connected via USB for testing).
* **Active Placeholders:**
  * Answered questions record exact computed results and target geometry, while visual map shading arrives in Step 16.
* **Files & Components:**
  * `functions/src/questions/evaluateQuestion.ts` (uses `@turf/turf` + `areaPackSnapshot` POIs, municipalities, neighborhoods, landmasses, stations, and elevation DEM).
  * `lib/features/gameplay/questions/answer_mode_selector.dart` (global / per-category / per-question toggle).
* **Implementation Details:**
  * Read `hiderPrivate.zoneCenterLatLng`, `chosenStationId`, and latest `liveLocations/{gameId}/hiderPrivate` server-side—never exposing Hider coords to Seekers.
  * Evaluate:
    * **Radar:** Exact distance from Seeker pin to Hider current GPS (`<= radius`).
    * **Thermometer:** Compare straight-line distance from Hider GPS to `seekerPinStart` vs. `seekerPinEnd`.
    * **Matching:** Compare nearest POI / station name length / 1st–4th admin polygon / landmass polygon between Seeker and Hider. *(For `Transit Line`, check live/static route stop list against `chosenStationId`. For `Street or Path`, perform server-side reverse geocoding via Google Geocoding API / OSM Nominatim with automatic `Auto-Suggest / Manual` fallback if ambiguous.)*
    * **Measuring:** Compare straight-line distance to nearest airport / HSR / rail station / admin border / coastline / body of water / POI / elevation DEM. *(Note: Metro Vancouver has no true High-Speed Rail ≥200 km/h, so `high_speed_rail` cleanly returns `Null` while still awarding cards unless custom-populated.)*
    * **Tentacles:** Check if Hider is within `2 km` (`1 mi`) or `25 km` (`15 mi`) of Seeker pin per `unitSystem`; if yes, return nearest POI name from `areaPackSnapshot`.
  * **Option A — Auto-Send Reaction Window Flow:**
    * Cloud Function evaluates the question immediately into `hiderPrivate` and schedules `autoSendAt = now + autoSendGraceSec` (e.g. `45s`, capped before the 5-minute `dueAt` deadline).
    * Hider UI displays `"Calculated: [Answer] — Auto-sending in 0:45"` with 1-tap **`Send Now`**, **`Hold (4:55)`**, **`Veto`**, **`Randomize`**, **`Drained Brain`**, and (when active) **`Lie (Trickster)`** buttons.
    * Tapping **`Hold (4:55)`** sets `isHeldByHider = true` and extends `autoSendAt` to `4:55` so the Hider can legally use their full 5-minute window (e.g., walking inside their 500 m zone before Radar resolves—for Radar/Thermometer, the Cloud Function re-evaluates against latest GPS right at send time) and still auto-sends before `5:00` so they never time out accidentally.
  * **Trickster Safety Guard:** If `tricksterChargesRemaining > 0`, **Auto-Send** cancels its auto-commit countdown and waits for explicit Hider `Confirm` or `Lie` (capped before `4:55`)!
  * Photos always remain **Manual**.
* **Detailed Testing & Verification Protocol:**
  * **Automated:** Comprehensive TypeScript test suite for `evaluateQuestion.ts` covering all 5 auto-evaluable categories against known Metro Vancouver fixtures (e.g., Commercial-Broadway vs. YVR Airport, Lulu Island vs. Mainland, Sea Level elevation, out-of-bounds `null` handling, `autoSendAt` grace scheduling, `Hold (4:55)` re-evaluation on moved Hider GPS, and `Trickster` auto-downgrade).
  * **Pixel 9 Pro XL + Android Emulator (Local 2-Client Sync Check):** Test `Auto-Suggest` (verify Hider sees computed distance/POI math + `Confirm / Override`); test `Auto-Send (Reaction Window)` for: (1) tapping `Send Now`, (2) letting the `45s` grace countdown expire and auto-send cleanly without leaking Hider coords, and (3) tapping `Hold (4:55)` + moving mock GPS inside zone; and verify `"Ask Each Time"` prompt behavior.
  * **iPhone 17 Pro (TestFlight):** Pixel-only step (2-device live auto-answer verified in Step 16).
  * **GitHub Backup:** Commit and push Step 15 (`feat(step-15): auto-suggest and auto-send question engine`).

#### Step 16: Interactive Map Cutdown ("Fog of War", Remaining Stations & "What-If" Preview)
* **Goal:** Automatically compute and render the **"Fog of War" elimination mask** on Google Maps (`Polygon.holes`) after every answered question, update the live **Remaining Possible Stations** list/counter, and give Seekers a **"What-If" Split Preview** before asking.
* **User Input Required (Ask Before Proceeding):**
  * None — uses existing Pixel 9 Pro XL and iPhone 17 Pro test setup.
* **Active Placeholders:**
  * Cutdowns update the map visually; card rewards for answering still wait for Step 17.
* **Files & Components:**
  * `functions/src/map_cutdown/recomputeMask.ts` (`@turf/turf` `difference` / `intersect` / Voronoi cells / half-planes + `simplify` tolerance tuned for smooth Google Maps rendering).
  * `lib/features/gameplay/map/fog_of_war_layer.dart`, `lib/features/gameplay/map/remaining_stations_drawer.dart`, `lib/features/gameplay/map/what_if_preview_overlay.dart`.
* **Implementation Details:**
  * Outer polygon covers a padded bounding box around `areaPackSnapshot.boundary`; `holes` represent the remaining valid GeoJSON rings (`activeMaskGeoJson`).
  * **Fog-of-War Visual Styling (`Seeker Map.png`):** Fill eliminated areas with translucent deep slate-navy (`#1E3A52` ~70% opacity) via `Polygon.holes` as the reliable primary mask, plus an optional client-side Dart `TileProvider` rendering transparent 256×256 diagonal-hatch PNG tiles clipped against `activeMaskGeoJson` so un-eliminated areas pop cleanly in crisp off-white (`#F7F8F9`). Render out-of-border land in muted `#CDD7DC`.
  * Support geometric cuts for:
    * **Radar:** Circle inclusion (`intersect`) or exclusion (`difference`).
    * **Thermometer:** Perpendicular bisector half-plane (`Hotter` vs. `Colder`).
    * **Matching / Tentacles:** Precomputed or dynamic **Voronoi cells** over the curated POIs / municipality / landmass polygons!
    * **Measuring:** Iso-distance buffer comparison around target features.
  * Filter `areaPackSnapshot.stations` against `activeMaskGeoJson` (point-in-polygon) to show `"19 of 114 Stations Remaining"` and dim eliminated station markers.
  * **"What-If" Preview:** Seekers can preview a proposed Radar or Thermometer cut locally before spending cards to see how evenly it splits remaining stations (e.g., `"Splits 19 stations -> 10 Yes / 9 No"`).
  * Also allow manual Seeker polygon/station strikethrough notes for Photo clue deductions.
* **Detailed Testing & Verification Protocol:**
  * **Automated:** TypeScript `@turf/turf` tests confirming sequential cuts (Radar → Thermometer → Matching Voronoi → Measuring) never produce self-intersecting rings, vertex counts stay bounded after simplification, and point-in-polygon station filtering matches expected stations.
  * **Pixel 9 Pro XL (Direct USB Push):** Chain 6+ mixed questions against a simulated/secondary Hider → inspect hatched `#1E3A52` Fog-of-War mask at zoom levels `10–16`, confirm Remaining Stations counter shrinks accurately, and test `"What-If"` split preview before asking a Radar.
  * **iPhone 17 Pro (GitHub → Codemagic → TestFlight Checkpoint #6):** Push to GitHub → Codemagic TestFlight → install on **iPhone 17 Pro** → play a 2-device Q&A + Cutdown test (Pixel Hider, iPhone Seeker) → specifically verify `google_maps_flutter` on iOS renders `Polygon.holes` + diagonal-hatch `TileOverlay` smoothly without Apple Maps/iOS Google Maps polygon flickering or frame drops, and verify Steps 14–15 Q&A + Photo upload work on iPhone.
  * **GitHub Backup:** Commit and push Step 16 (`feat(step-16): fog of war polygon cutdown and what-if preview`).

#### Step 16B: Hunch Marking, Team Scratchpad, Station Triage & Endgame Search Coverage
* **Goal:** Give Seekers (shared across their 1–3 player team) and the Hider (strictly private) fast, reversible tools for soft human deduction — map hunch pins, team scratchpad notes, station suspect/strikethrough triage, and Endgame street-sweep trails — without ever mutating the official Fog-of-War math or leaking hunches across roles.
* **User Input Required (Ask Before Proceeding):**
  * None — uses existing multi-client Android setup (**Pixel 9 Pro XL** + **SM_X820 tablet** or Solo Dev Mode role preview).
* **Active Placeholders:**
  * Saved hunch pins & station triage live in role-scoped round documents during active gameplay; post-game **Replay Cameo** integration arrives in Step 20.
* **Files & Components:**
  * `firestore.rules` (add `games/{gameId}/rounds/{roundId}/seekerPrivate/{docId}` readable/writable ONLY by current round Seekers `request.auth.uid != hiderUid`, completely blocked from the Hider; Hider uses `hiderPrivate/notes`).
  * `lib/features/gameplay/hunches/hunch_repository.dart` & `hunch_models.dart`.
  * `lib/features/gameplay/hunches/hunch_pins_layer.dart` & `team_scratchpad_drawer.dart`.
  * Updates to `remaining_stations_drawer.dart`, `stop_details_sheet.dart`, and `active_game_shell_screen.dart` (`Hunches: ON/OFF` + `Search Trails: ON/OFF` map toggles).
* **Implementation Details:**
  * **Role-Isolated Sync:** Seekers share `seekerPrivate/notes` in real time across 1–3 phones (invisible to Hider); Hider writes to `hiderPrivate/notes` (invisible to Seekers, useful for tracking candidate spots or pre-taken vault locations).
  * **Option A — Quick Map Pins & Team Scratchpad:** Long-press anywhere on the map to drop a typed pin with a quick label/note (`Suspect / Hunch` 🟡, `Checked / Cleared` 🟢, `Plan / Target` 🔵), paired with a collapsible real-time **Team Scratchpad** drawer.
  * **Option B — Station Triage & Soft Strikethrough:** Inside Step 16's Remaining Stations list and stop popups, tag surviving stations as ⭐ **Prime Suspect** (gold highlight + pinned to top), ❓ **Possible** (default), or ❌ **Soft-Eliminated** (reversible strikethrough with optional reason like *"Wrong street grid"* or *"Unreachable in 30m"*) without altering the mathematical Fog of War.
  * **Option D — Endgame Search Coverage (`Search Trails: ON/OFF`):** Render faint translucent green GPS breadcrumb trails behind each Seeker's recent walking movement (e.g., last 15–30 min) during final foot searches so multi-Seeker teams don't re-search already-cleared blocks or parks.
* **Detailed Testing & Verification Protocol:**
  * **Automated:** Firestore rules unit check confirming `seekerPrivate/notes` denies Hider reads/writes (`hiderUid`) while allowing all `seekerUids`; Flutter unit/widget test verifying `Suspect`/`Cleared`/`Plan` pins, station triage pinning/sorting (`Prime Suspect` sorted first), and `Hunches: ON/OFF` toggle leaving mathematical Fog-of-War mask untouched.
  * **Pixel 9 Pro XL + Tablet (`SM_X820`):** Sign in with 2 Seeker accounts or swap roles in Dev Mode → long-press map to drop a 🟡 Suspect pin & ⭐ Prime Suspect tag on a station → confirm instant sync on second Seeker while Hider sees zero pins/notes → toggle `Search Trails` while walking to verify faint green foot-sweep trail renders cleanly.
  * **GitHub Backup:** Commit and push Step 16B (`feat(step-16b): hunch pins, station triage, and endgame walk trails`).

---

### Milestone E — Digital Hider Deck, 74-Curse Engine & Scoring

#### Step 17: Digital Hider Deck, Draw-and-Keep, Hand Limits, Time Bonuses & All 12 Power-Ups
* **Goal:** Activate the **100% digital Hider Deck** stored securely in `hiderPrivate/state`, awarding automatic draws when questions are answered, enforcing the 6-card hand limit, and executing all Time Bonuses and all **12 Power-Up types** (including **Move** and **Time Traps**).
* **User Input Required (Ask Before Proceeding):**
  * Confirm whether you want to keep default unverified card values (`Move = [10, 20, 60] min`, `Time Trap = +10 min/hr`, `Nothing = counts toward hand limit & generic discard`) or supply custom physical-box numbers before seeding.
* **Active Placeholders:**
  * Curse cards drawn into hand can be viewed and discarded for hand limits, but `"Cast Curse"` shows `"Curse engine coming in Step 18"`.
* **Files & Components:**
  * `functions/src/deck/deckEngine.ts` (Fisher-Yates shuffle on round start, draw $N$ keep $K$, sequential 2×/3× re-ask draws, hand overflow check, `Veto`, `Randomize`, `Duplicate`, `Discard X Draw Y`, `Expand Hand`, `Discard Me`, `Move`, `Time Trap`, `Nothing`).
  * `lib/features/gameplay/deck/hider_hand_screen.dart` (styled directly after [Hand.png](file:///c:/Project%20Files/hide_and_seek/Reference%20Images/Hand.png): fibrous slate `#7A8B9B` mat, exact `maxHandSize` slot grid showing sharp pure white `#FFFFFF` cards and recessed translucent `#5F7080` empty slots), `draw_pick_modal.dart` (styled after [Card Selection.png](file:///c:/Project%20Files/hide_and_seek/Reference%20Images/Card%20Selection.png): fibrous dusty crimson `#9E5158` tray with drawn white hexagonal-icon cards on left/center and stacked face-down Midnight Navy `#1E2B3A` hex-emblem deck on the right), and `time_trap_picker_sheet.dart`.
  * `assets/textures/felt_paper_grain.png` (fibrous texture overlay for Hand and Draw trays).
* **Implementation Details:**
  * **Sequential Re-Ask Rule:** 2× Matching draws 3→pick 1, *then* draws 3→pick 1 (never 6→pick 2).
  * **Power-Up Mechanics & Auto-Send Reaction Window Integration:**
    * `Veto`: Cancels pending question (callable directly from the Auto-Send Reaction Window before `autoSendAt` fires), marks it asked, gives 0 draws.
    * `Randomize`: Picks random unasked question in same category (callable directly from the Auto-Send Reaction Window); original stays unasked.
    * `Duplicate`: Targets any card in hand (or copies best Time Bonus at round end).
    * `Move`: Blocked in Endgame; discards hand (unless `Discard Me` used), reveals `chosenStationId`, freezes Seekers for `[10/20/60]`m (from `cardPackSnapshot.cardRulesConfig`), pauses hiding clock, lets Hider pick a new station.
    * `Time Trap`: Picks any valid station in `areaPackSnapshot`, posts publicly to `activeTimeTraps[]`, and checks Seeker RTDB proximity/route pass-through to award `+10m/hr` (configurable) immediately when triggered.
* **Detailed Testing & Verification Protocol:**
  * **Automated:** TypeScript unit tests for deck shuffle, sequential 2× draws, 6-card hand overflow enforcement, `Expand Hand` (`6 → 7 → 8`), `Discard Me` paying `Move`, `Veto` vs. `Randomize` question-asked state, `Duplicate`, and `Time Trap` trigger math.
  * **Pixel 9 Pro XL (Direct USB Push):** Play as Hider on Pixel → answer questions → verify `Card Selection.png` crimson draw tray + face-down stacked deck renders cleanly → fill all 6 slots on the `Hand.png` slate mat + trigger 7th draw overflow prompt → test `Veto`, `Randomize`, `Move` (station reveal + freeze), `Time Trap` placement, and `Discard Me`.
  * **iPhone 17 Pro (TestFlight):** Pixel-only step (2-device deck + curses tested together in Step 18).
  * **GitHub Backup:** Commit and push Step 17 (`feat(step-17): digital hider deck, hand tray, and 12 power-ups`).

#### Step 18: Declarative Curse Engine (All 74 Curses), Validators & Built-In Mini-Tools
* **Goal:** Implement the full **74-curse engine** with live **casting-cost eligibility checking**, **single question/transit-blocker concurrency enforcement**, whole-card time-bonus discard math, active curse HUD banners, and built-in mini-tools.
* **User Input Required (Ask Before Proceeding):**
  * None — uses Pixel 9 Pro XL + iPhone 17 Pro 2-device setup for casting curses and clearing challenges.
* **Active Placeholders:**
  * Penalty bonus triggers (e.g., broken Egg / dropped Lemon / Water Weight abandoned) add instant minutes to the round ledger, with full end-of-round score aggregation completed in Step 19.
* **Files & Components:**
  * `lib/features/gameplay/curses/curse_engine.dart`, `curse_cast_sheet.dart`, `active_curses_banner.dart` (floating top-right twilight-purple `#4B3E6E` rounded pills with bold uppercase text and white skull-and-crossbones icons, matching [Timers and Curses.png](file:///c:/Project%20Files/hide_and_seek/Reference%20Images/Timers%20and%20Curses.png)), and `lib/core/widgets/jetlag_hud/curse_reveal_overlay.dart` (dramatic modal reveal styled after [Curse.png](file:///c:/Project%20Files/hide_and_seek/Reference%20Images/Curse.png): tilted deckled-edge pure white `#FFFFFF` curse card bursting over Deep Purple `#4E3B7B` + Sky-Blue `#8AB6C9` starburst bands and dark-navy wavy motion accents shown to Seekers when a curse lands before collapsing into the top-right skull pill).
  * `lib/features/gameplay/curses/tools/dice_roller_sheet.dart` (used by *Gambler's Feet*, *Jammed Door*, *Impenetrable Fog*, *Spotty Memory*, *Chasm*, *Void*, *Endless Tumble*, *Pong Champion*).
  * `lib/features/gameplay/curses/tools/hidden_hangman_widget.dart` (30-second Hider response timer + 5-letter dictionary check + 7-wrong-guess tracker).
  * `lib/features/gameplay/curses/tools/okaihau_express_lyrics_sheet.dart` (Hider verification sheet with full Peter Cape lyrics from Reference Doc Section 8.3).
  * `functions/src/deck/castCurse.ts` (validates casting costs, enforces max 1 active question/transit blocker, handles `Seventh Seal`, `Tiny Home` half-radius check, `Prosperous Home`, `Untethered Spirit`, `Drained Brain`, `Open Mind`, `Divine Blessing`, `Empty Mind`, `5-Minute King`, `Prophet`, `Plagued Word`, `Gilded Inquiry`, `Soothsayer`, `Overflowing Chalice`, `Trickster`, `Rewind`).
* **Implementation Details:**
  * **Live Eligibility Badges:** In the Hider's hand, each Curse shows green `"Ready to Cast"` or red reason (e.g., `"Need Seekers ≥ 3 mi away"`, `"Need Seekers off-transit within 0.5 mi of a museum"`, `"Another question-blocking curse is active"`).
  * **Whole-Card Discard Solver:** For time-bonus discard costs (*Data Leak*, *Express Route*, *Prosperous Home*, *Runner*), UI lets the Hider select whole Time Bonus cards totaling `>= requiredMinutes`.
  * **Photo/Video Proof & Transit Notice Curses:** Built-in camera/short-video upload flow (`games/{gameId}/media/{eventId}.jpg|.mp4`, logged to `events/{eventId}`) for *Archaeologist*, *Bargain Hunter*, *Luxury Car*, *Pomologist*, *Clone*, *Sniper*, *Bird Guide*, *Okaihau Express*, *Mediocre Travel Agent* (3 photos), *Quill*, plus *Data Leak* / *U-Turn* transit route notices.
* **Detailed Testing & Verification Protocol:**
  * **Automated:** TypeScript unit tests covering all 74 curse definitions from `base_and_exp1_cards.json` (confirming every curse parses cleanly, single-blocker rule blocks casting a 2nd blocker while 1 is active, whole-card discard solver handles exact/overpay minutes, and `Tiny Home` half-radius guard works).
  * **Pixel 9 Pro XL (Direct USB Push):** Test Hider eligibility badges, cast a whole-card discard curse, trigger `Spotty Memory` / `Jammed Door` dice roller, `Hidden Hangman` 30s countdown, and `Okaihau Express` lyrics sheet.
  * **iPhone 17 Pro (GitHub → Codemagic → TestFlight Checkpoint #7):** Push to GitHub → Codemagic TestFlight → install on **iPhone 17 Pro** → cast a curse from Pixel Hider to iPhone Seeker → verify `Curse.png` starburst modal fires on iPhone, collapses into top-right `#4B3E6E` skull pill, blocks asking next question until cleared, and test `Untethered Spirit` flipping Hider GPS visibility onto iPhone.
  * **GitHub Backup:** Commit and push Step 18 (`feat(step-18): 74-curse engine, reveal overlay, and mini-tools`).

#### Step 19: Catch Confirmation, Full Score Breakdown & Multi-Round Rotation
* **Goal:** Implement the **5-foot Catch confirmation**, itemized **Final Score Breakdown** (Clock + Flat Time Bonuses + Duplicate + Tiny Home +50% + Non-Compounding % Bonuses + Instant Trap/Curse Bonuses + Seventh Seal), and seamless **Multi-Round Rotation**.
* **User Input Required (Ask Before Proceeding):**
  * None — uses existing Pixel 9 Pro XL + iPhone 17 Pro 2-device setup.
* **Active Placeholders:**
  * Completed rounds are saved in `games/{gameId}`, while the scrubbable Replay & Career Stats UI arrives in Step 20.
* **Files & Components:**
  * `lib/features/gameplay/endgame/catch_confirm_sheet.dart`, `round_summary_screen.dart`.
  * `functions/src/game/completeRound.ts` (computes authoritative score per official rules, advances `currentRoundIndex` or marks `games/{gameId}.status = 'completed'`, determines winner by **single best hiding run**).
* **Implementation Details:**
  * Require mutual confirmation (or Seeker `"Found Hider"` + Hider `"Confirm Caught"`) to stop the clock cleanly.
  * Automatically calculate non-compounding Percentage Time Bonuses (`+5%`, `+10%` of base hiding clock excluding other bonuses) and `Curse of the Tiny Home` (`+50%` on held Time Bonus cards).
  * `"Start Next Round"` resets the deck, swaps roles per `players.orderIndex`, sets `startStationId` to the previous Hider's final hiding spot, flips RTDB tracker visibility, and starts the ≤10-minute Prep phase.
* **Detailed Testing & Verification Protocol:**
  * **Automated:** TypeScript unit tests verifying exact score math (non-compounding `+5%` + `+10%` = `+15%` of base clock, `Duplicate` doubling best held Time Bonus, `Tiny Home` `+50%` on held Time Bonuses, `Seventh Seal` doubling pre-cast time only, and multi-round winner = longest single run, NOT cumulative).
  * **Pixel 9 Pro XL + Android Emulator (Local 2-Client Verification):** Run Round 1 (Pixel Hider, Emulator Seeker) → confirm 5-ft catch on both screens → inspect itemized score breakdown → tap `"Start Next Round"` → verify roles flip (Emulator becomes Hider, deck reshuffles, Round 2 starts from Round 1's hiding spot) → complete Round 2 and confirm winner banner.
  * **iPhone 17 Pro (TestFlight):** Step 19's new Catch & Score Breakdown UI is shipped and verified on iPhone 17 Pro in Step 20's TestFlight Checkpoint #8 (or push an optional Codemagic TestFlight build here if testing Step 19 directly with your wife).
  * **GitHub Backup:** Commit and push Step 19 (`feat(step-19): catch confirmation, scoring engine, and round rotation`).

---

### Milestone F — Saved Game Archive, Animated Replay, Stats & Release

#### Step 20: Saved Game History, Scrubbable Breadcrumb Replay & Match/Career Stats
* **Goal:** Turn every completed (or archived) game into a rich, revisit-able record on both **Mobile & Web**, featuring an **animated GPS breadcrumb & step-by-step map-cutdown replay** plus **Match & Career Stats** and `"Rematch with Same Settings"`.
* **User Input Required (Ask Before Proceeding):**
  * None — uses completed test game from Step 19 (confirm Pixel 9 Pro XL + Chrome + iPhone 17 Pro handy).
* **Active Placeholders:** None — all core features are now active.
* **Files & Components:**
  * `functions/src/archive/compileArchive.ts` (promotes `hiderPrivate` breadcrumbs, hand log, and question timeline into `games/{gameId}/archive/summary` and compressed `replays/{roundId}_traces.json.gz` in Storage once the game ends).
  * `lib/features/history_replay/saved_games_screen.dart`.
  * `lib/features/history_replay/replay_viewer_screen.dart` (Google Map + play/pause/speed `1x / 5x / 20x` scrubber showing Seeker & Hider GPS paths, Hiding Zone circle, Time Traps, and Fog-of-War mask snapping dynamically as each question timestamp passes).
  * `lib/features/history_replay/stats_dashboard_screen.dart`.
* **Implementation Details:**
  * **Replay Visual Fidelity:** Reuse the exact `Maps.png` / `Seeker Map.png` cartographic style, bold colored route trails, hatched `#1E3A52` Fog-of-War cuts, teardrop photo avatar pins, twilight-purple active curse pills, and bottom-right broadcast clock card so replays look like an episode of *Jet Lag: The Game*.
  * **Optional Hunch & Suspect Replay Cameo:** When compiling `archive`, also promote timestamped Seeker `seekerPrivate/notes` Hunch Pins & Prime Suspects so post-game replays include an optional `"Show Seeker Hunches"` toggle (*"You thought I was at Capilano Mall for 40 minutes!"*).
  * **Match & Round Stats:** Base clock vs. bonus minutes breakdown, total distance traveled (km) per player, questions asked by category, average Hider response time, **"MVP Question"** (question that eliminated the largest % of remaining area/stations), curses cast & cleared, and Time Traps triggered.
  * **Career Stats & Friends Leaderboard:** Aggregated in `users/{uid}.careerStats` (best hiding run, total games, win rate, favorite station, total km ridden).
  * **"New Game from This Setup"** button pre-fills Lobby with the exact Area Pack, Card Pack, Scale, and Answering Policy.
* **Detailed Testing & Verification Protocol:**
  * **Automated:** Cloud Functions unit test for `compileArchive.ts` verifying Hider trace promotion, distance km math, MVP question calculation, and Career Stats aggregation.
  * **Pixel 9 Pro XL (Direct USB Push):** Open History tab → open completed test game → scrub timeline at `1x / 5x / 20x` confirming GPS breadcrumb trails, Fog-of-War cutdowns, curse pills, and broadcast clock animate in sync → tap `"New Game from This Setup"` and confirm Lobby pre-fills.
  * **Chrome Web:** Open `Replays & Stats` in Web Curator Studio → verify desktop widescreen replay & stats dashboard work cleanly.
  * **iPhone 17 Pro (GitHub → Codemagic → TestFlight Checkpoint #8):** Push to GitHub → Codemagic TestFlight → install on **iPhone 17 Pro** → confirm wife sees the same saved game archive, replay animation, and her updated Career Stats.
  * **GitHub Backup:** Commit and push Step 20 (`feat(step-20): saved game archive, animated replay, and stats`).

#### Step 21: SkyTrain Tunnel Offline Hardening, Battery Optimization & Vancouver Field Dry-Run
* **Goal:** Stress-test and harden the app for real-world Metro Vancouver transit conditions (tunnel dead zones, switching apps, bright sun, battery drain across a 4–8 hour session).
* **User Input Required (Ask Before Proceeding):**
  * Schedule a **1–2 hour real-world Metro Vancouver field dry-run** with both **Pixel 9 Pro XL** and **iPhone 17 Pro** riding SkyTrain (including underground tunnel segments) + SeaBus or RapidBus.
* **Active Placeholders:** None.
* **Files & Components:**
  * Updates across `location_service.dart`, `offline_breadcrumb_queue.dart`, `round_state_provider.dart`, `push_notification_service.dart`, `MainActivity.kt`, and Firestore offline persistence settings.
  * `lib/features/settings/app_settings_screen.dart` & `lib/core/services/app_preferences_provider.dart` (persisted via `SharedPreferences`).
  * `docs/FIELD_TEST_CHECKLIST.md` (short checklist for a real SkyTrain + SeaBus + RapidBus test run).
* **Implementation Details:**
  * Test entering **Canada Line / Dunsmuir / Evergreen tunnels** (airplane mode simulation for 3 minutes): verify timers stay exact, GPS breadcrumbs queue locally and backfill on reconnect, and queued manual actions resolve cleanly.
  * **General App Settings (Global Device Preferences — outside New Game Setup, accessible anytime via Profile / Settings gear & in-game header):**
    * **Notification Sound** toggle (mute/unmute push & foreground alert chimes — critical when hiding quietly nearby).
    * **Vibration & Haptics** toggle (disable push vibration & in-app haptic pulses).
    * **Foreground Heads-Up Banners** toggle (switch between system heads-up notifications + banner vs. silent in-app pinned banner only, routing muted notifications through a silent `hide_and_seek_alerts_silent` Android channel).
    * **Hider Stealth Mode (Silent Visual Alerts)** quick preset that suppresses sound & vibration while hiding so an Endgame or question alert never audibly gives away your spot.
    * **GPS Battery Saver Mode** toggle:
      * **Real-Time Mode (Default):** Streams live map pins every `2 seconds` or `3 meters` moved (`1s / 2m` in Endgame) while keeping historical replay breadcrumbs at `10s / 25m` (`5s / 10m` in Endgame).
      * **Battery Saver Mode (Toggle):** Relaxes Prep/Hiding/Seeking cadence to **`12–15 seconds` or `25 meters` moved** with a lower OS polling frequency to stretch long game-day battery life, while automatically stepping back up to high-accuracy real-time tracking (`1s / 2m`) during Endgame so final-search tracking stays crisp.
    * **Default Unit System** (`Metric` / `Imperial`) global preference.
  * Verify `uncluttered_transit.json` map contrast and font legibility outdoors.
* **Detailed Testing & Verification Protocol:**
  * **Automated:** Automated offline-queue stress test (500 queued GPS pings flushed cleanly without duplicates or OOM) and unit tests verifying Real-Time vs. Battery Saver throttle thresholds + automatic Endgame step-up + `AppPreferencesController` persistence and silent notification channel routing.
  * **Pixel 9 Pro XL + iPhone 17 Pro (Live Metro Vancouver Field Dry-Run via TestFlight Checkpoint #9):**
    1. Push any tuning fixes to GitHub → Codemagic TestFlight → update **iPhone 17 Pro** & direct-push **Pixel 9 Pro XL**.
    2. Play a mini 1-round live game across SkyTrain (passing through Dunsmuir or Canada Line tunnel) + SeaBus/RapidBus.
    3. Verify: timers experience 0s drift after tunnel reconnections, buffered GPS trails stitch seamlessly in the post-game replay, live TransLink future departures work at stations, FCM pushes wake locked phones, and battery drain projects `< 12%/hr`.
  * **GitHub Backup:** Commit and push Step 21 (`chore(step-21): tunnel offline hardening and vancouver field dry-run`).

#### Step 22: Production Deployment, Codemagic TestFlight 90-Day Refresh & Weekly GTFS Automation
* **Goal:** Finalize production distribution via **direct USB/APK push** (Pixel 9 Pro XL / Android friends), **GitHub → Codemagic → Apple TestFlight** (iPhone 17 Pro / iOS friends, with effortless 90-day refresh), and **Firebase Hosting** (Web Curator Studio), plus weekly TransLink GTFS automation.
* **User Input Required (Ask Before Proceeding):**
  * Confirm **Codemagic** automatic build-number increment (`LATEST_TESTFLIGHT_BUILD_NUMBER + 1`) and App Store Connect test-group auto-distribution settings so your wife (and iOS friends) get TestFlight updates seamlessly.
  * Provide/confirm **Firebase Hosting** site name and add `FIREBASE_SERVICE_ACCOUNT` secret to GitHub repo settings if enabling automated weekly Saturday GTFS refresh via GitHub Actions.
* **Active Placeholders:** None.
* **Files & Components:**
  * `codemagic.yaml` (final production workflow triggered on `main` / release tag `v*`, auto-bumping TestFlight build number, building IPA, uploading to TestFlight, plus optional Android APK artifact for friends).
  * `.github/workflows/weekly_gtfs_refresh.yml` (runs `tools/gtfs_ingest` every Saturday morning after TransLink's Friday GTFS release and updates `regions/lower_mainland_bc`).
  * `.github/workflows/deploy_firebase.yml` (deploys Firebase Hosting Web Curator Studio, Cloud Functions, and `firestore.rules` / `database.rules.json` / `storage.rules`).
  * `README.md` (setup, secret management, Pixel USB push command, and 1-click/1-push 90-day TestFlight refresh instructions).
* **Implementation Details:**
  * Verify production Blaze budget alerts (`$5 / $15 / $25`), API key restrictions, and production Firestore/RTDB/Storage rules.
  * Document the **90-Day TestFlight Refresh Workflow** (`git tag refresh-YYYYMMDD && git push origin --tags` → Codemagic auto-bumps build number and ships fresh 90-day TestFlight build to iPhone 17 Pro).
* **Detailed Testing & Verification Protocol:**
  * **Automated:** Trigger `weekly_gtfs_refresh.yml` manually (`workflow_dispatch`) and verify `regions/lower_mainland_bc` updates cleanly; verify `firebase deploy --only firestore:rules,database,storage` succeeds.
  * **Pixel 9 Pro XL (Direct USB Push):** Install release-mode build directly on Pixel (`flutter run --release` / release APK) and verify production Firebase project connection.
  * **Chrome Web:** Open live `https://<project>.web.app` Hosting URL, sign in, and verify Area Pack + Card Pack creation and Replay viewer.
  * **iPhone 17 Pro (GitHub → Codemagic → TestFlight Final Checkpoint #10):** Push release tag to GitHub → verify Codemagic uploads new TestFlight build → install on wife's **iPhone 17 Pro** → complete a quick end-to-end production sanity check (Lobby → Hiding → Question → Cutdown → Deck/Curse → Catch → Replay).
  * **GitHub Backup:** Final v1.0 commit & tag pushed to GitHub (`chore(step-22): production deploy, codemagic testflight, and gtfs cron`).

---

## 9. Future Expansion Backlog (Post-V1)

Intentionally deferred out of Steps 1–22 to keep V1 crisp and shippable:
1. **Additional Regions:** Pre-packaged region configs for **Victoria, BC (BC Transit)**, **Seattle / Puget Sound**, and **European / US cities** using the exact same `tools/gtfs_ingest` GTFS + OSM pipeline.
2. **Hiding-Period Reachability Isochrone (Optional Cutdown):** Timetable-based RAPTOR solver showing which stations were physically reachable from `startStationId` within `30 / 60 / 180` minutes at round start.
3. **Two Teams of Seekers Mode:** Supporting the official experimental variant (Points mode with neutral deck-splitting Hider, or Lowest Seeking Time race).
4. **Apple Live Activities / Android Ongoing Timer Widget:** Lock-screen countdown for active question timers and hiding clock.
