# Jet Lag: Hide + Seek (Lower Mainland Edition) — Running Project Log & Handoff

> **Permanent Running Changelog & Cold-Start Status File**
> Updated after **every code change** alongside a `pubspec.yaml` version bump (`+BUILD`), direct install onto the attached **Pixel 9 Pro XL**, and **GitHub** backup push.

---

## Current Project Snapshot

| Field | Current Value |
| :--- | :--- |
| **Current App Version** | `0.16.4+34` |
| **Last Completed Step** | **Step 16.4 (`v0.16.4+34`):** Responsive Tablet Icon Scaling & Return Seeker to Map After Asking Question |
| **Next Step to Build** | **Step 16B:** Hunch Marking, Team Scratchpad, Station Triage & Endgame Search Coverage (Options A, B & D) |
| **Last Installed on Pixel 9 Pro XL** | `v0.16.4+34` (`com.paulmonkey.hideandseek`) installed in-place (`adb install -r`) & launched on both Pixel 9 Pro XL (`4A181FDAS002ED`) and Galaxy Tab S10+ (`R5GYB35AZED`) (`versionCode=34`) |
| **Last Uploaded to TestFlight (iPhone 17 Pro)** | Deferred until Milestone F (Android-first strategy; iOS configs & `+34` build monotonic) |
| **Last GitHub Commit** | `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek` (v0.16.4+34 Responsive Tablet Icons & Seeker Return to Map) |
| **Open Blockers / Pending User Inputs** | None — verify compact tablet icon grid sizing across Question Menu, Reference Browser, and Photo Vault, plus automatic return to main map screen after Seeker asks a question; Step 16B ready next. |

---

## Copy-Pasteable New Session Resume Prompt

Paste this exact prompt when opening a new chat/instance so it picks up seamlessly from the latest state:

```text
Analyze this workspace—specifically PROJECT_LOG.md, IMPLEMENTATION_PLAN.md, JET_LAG_HIDE_AND_SEEK_REFERENCE.md, and the Reference Images/ folder—plus the current codebase and git status. Summarize the current version, what is already built, and any open notes. Then look up the next incomplete step in IMPLEMENTATION_PLAN.md, ask me for any required user inputs listed in that step first, and once confirmed, build only that step, bump the version in pubspec.yaml (+BUILD), push and test on my attached Pixel 9 Pro XL, update PROJECT_LOG.md and IMPLEMENTATION_PLAN.md, and commit/push to GitHub.
```

---

## Mandatory Per-Change Release & Documentation Rules

Every single code change (whether a full step or a small bugfix) **must** follow this 4-step wrap-up before ending:

1. **Bump App Version (`pubspec.yaml`):**
   * Format: `0.<step>.<patch>+<monotonic_build>` pre-1.0 (e.g., `0.1.0+1`, `0.1.1+2`, `0.2.0+3`).
   * The `+BUILD` integer **must strictly increase on every change** so Apple TestFlight never rejects an upload for a duplicate build number.
   * Surface the active version string (`vX.Y.Z+N`) inside the app (Profile/Settings footer) for instant visual confirmation on both Pixel and TestFlight.
2. **Push to Attached Pixel 9 Pro XL:**
   * Verify `flutter devices` detects the USB-connected Pixel 9 Pro XL, run `flutter analyze` + `flutter test`, and push/install the newly bumped build directly onto the Pixel (`flutter run` / `flutter build apk` + `adb install`).
3. **Update `PROJECT_LOG.md` & `IMPLEMENTATION_PLAN.md`:**
   * Update the **Current Project Snapshot** table above.
   * Prepend a new entry under **Version History** (newest first) using the template below.
   * Update **Section 2** checkboxes and **Section 2.1 Live Project State Ledger** in `IMPLEMENTATION_PLAN.md`.
4. **Backup to GitHub (+ Codemagic TestFlight on Checkpoints):**
   * Commit and push to **GitHub**. On iOS checkpoints (or whenever requested), confirm **Codemagic** picks up the bumped `+BUILD` and uploads to **Apple TestFlight** for the **iPhone 17 Pro**.

---

## Changelog Entry Template

```markdown
### v0.X.Y+N — YYYY-MM-DD — Step X: <Short Title>
* **Summary of Changes:**
  * ...
* **Files Added / Modified:**
  * ...
* **Tests & Device Verification:**
  * Automated: `flutter analyze` / `flutter test` result
  * Pixel 9 Pro XL: Installed `v0.X.Y+N` via USB; verified ...
  * Chrome Web: (if applicable)
  * iPhone 17 Pro (TestFlight): `Not triggered (Pixel-only)` OR `Codemagic build #N uploaded & verified`
* **GitHub Backup:** `<branch> @ <short-commit-hash>`
* **Next Up / Notes for Next Session:** ...
```

---

## Version History (Newest First)

### v0.16.4+34 — 2026-12-16 — Responsive Tablet Question Icon Scaling & Return Seeker to Map
* **Summary of Changes:**
  * **Dynamic Responsive Grids on Phone & Tablet ([investigation_book_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/questions/investigation_book_screen.dart), [reference_browser_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/reference/reference_browser_screen.dart), [photo_vault_sheet.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/questions/photo_vault_sheet.dart)):**
    * Replaced fixed `crossAxisCount: 4` in `InvestigationBookScreen` with `SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 108, crossAxisSpacing: 8, mainAxisSpacing: 8, childAspectRatio: 0.78)` so phones stay 4 columns while tablets dynamically render compact ~8-column portrait / ~12–13-column landscape tiles.
    * Wrapped `_LiveQuestionTile` in a `LayoutBuilder` to dynamically scale SVG icon dimensions (`24.0–34.0dp`) and title font size (`8.5–10.5sp`) proportionally to tile width.
    * Updated `ReferenceBrowserScreen` search & scrollable category grids and `PhotoVaultSheet` thumbnails (`maxCrossAxisExtent: 190`) to use responsive max-extent grids while keeping the compact Web 5-column tray intact.
  * **Return Seeker to Main Map After Asking ([investigation_book_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/questions/investigation_book_screen.dart)):** Changed post-ask handling from `_tabController.animateTo(1)` (`ASKED LOG`) to `Navigator.of(context).pop()` (guarded by `context.mounted`), returning the Seeker directly to `ActiveGameShellScreen` where the pinned active question banner displays live status and timer.
* **Files Modified:**
  * Flutter: `lib/features/gameplay/questions/investigation_book_screen.dart`, `lib/features/reference/reference_browser_screen.dart`, `lib/features/gameplay/questions/photo_vault_sheet.dart`, `lib/core/widgets/jetlag_hud/version_badge.dart`, `pubspec.yaml`.
  * Tests & Docs: `test/question_flow_test.dart`, `test/app_shell_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`.
* **Tests & Device Verification:**
  * Automated: `flutter analyze` (**0 issues**); `flutter test` (**73/73 passed**, including new tablet responsive scaling and return-to-map widget tests).
  * Pixel 9 Pro XL (`4A181FDAS002ED`) & Galaxy Tab S10+ (`R5GYB35AZED`): Built `build\app\outputs\flutter-apk\app-debug.apk`, installed in-place (`adb install -r`), launched, and verified `versionCode=34` / `versionName=0.16.4`.
  * iPhone 17 Pro (TestFlight): `Not triggered (Pixel-only)` — build `+34` kept strictly increasing.
* **GitHub Backup:** `main` (`v0.16.4+34` committed & pushed)
* **Next Up / Notes for Next Session:** Proceed to **Step 16B** (Hunch Marking, Team Scratchpad, Station Triage & Endgame Search Coverage).

### v0.16.3+33 — 2026-12-16 — Gameplay & Full 80-Question Map Cutdown Fixes
* **Summary of Changes:**
  * **Tap-a-Stop Hiding Zone Lock ([stop_details_sheet.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/transit/stop_details_sheet.dart), [active_game_shell_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/game_lobby/active_game_shell_screen.dart)):** Added `primaryActionLabel` / `onPrimaryAction` to `StopDetailsSheet` so tapping any transit stop on the map during `Hiding` offers a top-of-sheet `Lock as Hiding Zone` / `Move Hiding Zone Here` button (and `Set as Shared Start Hub` during `Prep`), alongside live departures & ETA.
  * **2-Point Map Tap for Thermometer What-If ([what_if_preview_overlay.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/map/what_if_preview_overlay.dart), [active_game_shell_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/game_lobby/active_game_shell_screen.dart)):** Tapping `Therm` inside What-If collapses the dock and reveals a live top HUD (`_WhatIfThermMapBanner`); Seekers tap any two points on the map (or stations) to drop Start (`A`) and End (`B`), view exact `A↔B` travel distance, draw the dashed perpendicular bisector, and inspect the `Hotter / Colder` remaining-station split.
  * **Auto-Dismiss Informational Banners ([push_notification_service.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/services/push_notification_service.dart)):** Added a `4s` (`infoAutoDismissDuration`) timer for `phase`, `test`, and `question_answered` foreground banners (such as `"Seeking Started!"` and `"Hiding Period Started"`) while keeping actionable `endgame`, `question_asked`, and `question_timed_out` banners sticky.
  * **Station Name & GTFS Loading Fix ([evaluateQuestion.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/questions/evaluateQuestion.ts)):** Fixed `loadGtfsHubs()` reading `parsed.hubs ?? parsed.stations` (previously checking only `.stations`, which always returned `[]` for `gtfs_normalized.json`'s `"hubs"` key and broke Station Name Length, Transit Line, Measuring Rail Station, Tentacles Metro Lines, and Remaining Stations).
  * **Complete 80-Question Cutdown Audit & Seeker Pin Fallback ([recomputeMask.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/map_cutdown/recomputeMask.ts), [questionActions.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/questions/questionActions.ts), [ask_question_sheet.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/questions/ask_question_sheet.dart)):**
    * Fixed `buildHalfPlanePolygon` `-px` → `-py` typo so all East–West / diagonal Thermometer bisector polygons form valid half-planes.
    * Implemented cutdowns for `matching_02_transit_line`, `matching_04_street_or_path` (OSM Overpass street corridor lookup + `street_match` `targetGeometry` persistence), `matching_05_1st_admin_division`, `matching_06_2nd_admin_division`, `measuring_06_2nd_admin_border`, Tentacles `matchedPoiId` lookup, single-POI Matching summaries, and visual Hiding Zone circle fog carving when station filters narrow to `<= 120` surviving stops.
    * Added `_fallbackPin()` fallback in `ask_question_sheet.dart` so `seekerLat`/`seekerLng` are always persisted on every question even if no live GPS fix was active yet.
* **Files Modified:**
  * Backend: `functions/src/questions/evaluateQuestion.ts`, `functions/src/questions/questionActions.ts`, `functions/src/map_cutdown/recomputeMask.ts`, `functions/src/map_cutdown/recomputeMask.test.ts`.
  * Flutter: `lib/core/services/push_notification_service.dart`, `lib/features/gameplay/transit/stop_details_sheet.dart`, `lib/features/gameplay/map/what_if_preview_overlay.dart`, `lib/features/game_lobby/active_game_shell_screen.dart`, `lib/features/gameplay/questions/ask_question_sheet.dart`, `lib/core/widgets/jetlag_hud/version_badge.dart`, `pubspec.yaml`.
  * Tests & Docs: `test/app_shell_test.dart`, `test/map_cutdown_test.dart`, `test/transit_live_test.dart`, `test/active_shell_ux_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`.
* **Tests & Device Verification:**
  * Automated: `npm --prefix functions run build && npm --prefix functions test` (**47/47 Vitest passed**, 8/8 files); `flutter analyze` (**0 issues**); `flutter test` (**71/71 passed**).
  * Firebase Deployment: `questionAction` & `onQuestionTimeout` Cloud Functions v2 deployed to `hide-and-seek-van`.
  * Pixel 9 Pro XL (`4A181FDAS002ED`) & Galaxy Tab S10+ (`R5GYB35AZED`): Built `build\app\outputs\flutter-apk\app-debug.apk`, installed in-place (`adb install -r`), launched, and verified `versionCode=33` / `versionName=0.16.3`.
  * iPhone 17 Pro (TestFlight): `Not triggered (Pixel-only)` — build `+33` kept strictly increasing.
* **GitHub Backup:** Pending commit/push (`main`).
* **Next Up / Notes for Next Session:** Build **Step 16B** — Hunch Marking, Team Scratchpad, Station Triage & Endgame Search Coverage (Options A, B & D).

### v0.16.2+32 — 2026-12-16 — Bugfix: Stop Post-Found Question Notifications & Fix Tablet Bottom System Bar Overlap
* **Summary of Changes:**
  * **Stop Post-Found / Post-End Question Notifications ([roundLogic.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/roundLogic.ts), [roundTransitions.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/roundTransitions.ts), [createGame.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/createGame.ts), [questionLogic.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/questions/questionLogic.ts), [questionActions.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/questions/questionActions.ts), [onQuestionTimeout.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/questions/onQuestionTimeout.ts), [checkEndgame.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/location/checkEndgame.ts)):**
    * Added `'cancelled'` wire status (`RoundQuestionStatus.cancelled` / `HiderEvalStatus.cancelled`) and shared transaction helpers (`readPendingQuestionsToCancelInTx` + `writeCancelledQuestionsInTx`) to immediately cancel any open `pending` question and strip `autoSendAtEpochMs` from `hiderPrivate/eval_*` docs on `mark_found`, `abandon_game`, `leave_game` (host), `dev_reset_round`, and `dev_set_phase` (`prep` / `hiding` / `found`).
    * Hardened `onQuestionTimeout`, `executeCommitAutoSend`, `questionAction`, `applyQuestionTimeout`, and `checkEndgame` to verify inside their Firestore transactions that the game is active/paused, current round ID matches, and `round.phase` is strictly `'seeking'` or `'endgame'` before touching state or sending pushes.
    * Updated [push_notification_service.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/services/push_notification_service.dart), [active_game_shell_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/game_lobby/active_game_shell_screen.dart), [investigation_book_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/questions/investigation_book_screen.dart), and [hider_answer_sheet.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/questions/hider_answer_sheet.dart) to gate active questions strictly to live `seeking`/`endgame` rounds, hide stale question/endgame banners, clear Android notification tray alerts (`clearAlerts` / `clearAlertsForGame`), skip overdue `checkTimeout` RPCs when ended, and show a closed notice if viewing a cancelled/answered question.
  * **Fix Android Tablet & Phone Bottom System Bar Overlap ([MainActivity.kt](file:///c:/Project%20Files/hide_and_seek/android/app/src/main/kotlin/com/paulmonkey/hide_and_seek/MainActivity.kt), [main.dart](file:///c:/Project%20Files/hide_and_seek/lib/main.dart), modal sheets):**
    * Added `applyBottomSystemBarInsets()` in `MainActivity.kt` (Android API 30+) measuring `max(navigationBars().bottom, tappableElement().bottom)` so Samsung One UI `TaskbarWindow` (`96px` / `48dp` even when `navigationBars` reports `visible=false`) and Pixel navigation bars cleanly pad `android.R.id.content` in `#1D263B` Midnight Navy (with light nav icons and `ime` keyboard handoff) and zero consumed bottom insets to avoid double-padding.
    * Wrapped `MaterialApp.router` in a bottom `SafeArea` (`main.dart`) plus added `SafeArea` + `math.max(viewInsets.bottom, padding.bottom)` across `hider_answer_sheet.dart`, `ask_question_sheet.dart`, `dev_tools_sheet.dart`, `remaining_stations_drawer.dart`, `stop_details_sheet.dart`, `hiding_zone_picker_sheet.dart`, and `photo_vault_sheet.dart`.
* **Files Added / Modified:**
  * Modified Backend: `functions/src/game/roundLogic.ts`, `functions/src/game/roundTransitions.ts`, `functions/src/game/createGame.ts`, `functions/src/questions/questionLogic.ts`, `functions/src/questions/evaluateQuestion.ts`, `functions/src/questions/questionActions.ts`, `functions/src/questions/onQuestionTimeout.ts`, `functions/src/location/checkEndgame.ts`, `functions/src/questions/questionLogic.test.ts`.
  * Modified Android & Flutter: `android/app/src/main/kotlin/com/paulmonkey/hide_and_seek/MainActivity.kt`, `lib/main.dart`, `lib/core/models/round_question.dart`, `lib/core/services/push_notification_service.dart`, `lib/features/game_lobby/active_game_shell_screen.dart`, `lib/features/gameplay/questions/investigation_book_screen.dart`, `lib/features/gameplay/questions/hider_answer_sheet.dart`, `lib/features/gameplay/questions/ask_question_sheet.dart`, `lib/features/gameplay/questions/photo_vault_sheet.dart`, `lib/features/gameplay/state/dev_tools_sheet.dart`, `lib/features/gameplay/map/remaining_stations_drawer.dart`, `lib/features/gameplay/map/hiding_zone_picker_sheet.dart`, `lib/features/gameplay/transit/stop_details_sheet.dart`, `lib/core/widgets/jetlag_hud/version_badge.dart`, `pubspec.yaml`.
  * Modified Tests & Docs: `test/app_shell_test.dart`, `test/endgame_push_test.dart`, `test/active_shell_ux_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`.
* **Tests & Device Verification:**
  * Automated: `npm --prefix functions run build && npm --prefix functions test` (**46/46 Vitest passed**, 8/8 files); `flutter analyze` (**0 issues**); `flutter test` (**68/68 passed**).
  * Firebase Deployment: `roundTransition`, `questionAction`, `onQuestionTimeout`, `updateLobbyAndStart`, and `checkEndgame` Cloud Functions v2 deployed to `hide-and-seek-van`.
  * Pixel 9 Pro XL (`4A181FDAS002ED`) & Galaxy Tab S10+ (`R5GYB35AZED`): Built `build\app\outputs\flutter-apk\app-debug.apk`, installed in-place (`adb install -r`), launched, and verified `versionCode=32` / `versionName=0.16.2`.
  * iPhone 17 Pro (TestFlight): `Not triggered (Pixel-only)` — build `+32` kept strictly increasing.
* **GitHub Backup:** Pending commit/push (`main`).
* **Next Up / Notes for Next Session:** Build **Step 16B** — Hunch Marking, Team Scratchpad, Station Triage & Endgame Search Coverage (Options A, B & D).

### v0.16.1+31 — 2026-12-16 — Active Game UX Optimization (Expandable Dock, Clickable Question/Push Banners & Clean AppBar Pills)
* **Summary of Changes:**
  * **1A + Expandable Dock ([active_game_shell_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/game_lobby/active_game_shell_screen.dart), [game_map_widget.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/map/game_map_widget.dart)):** Converted `ActiveGameShellScreen` into a full-screen map (~78% visible) with `bottomOverlayOffset: 114.0` so the Recenter FAB and status overlays clear a compact `114px` bottom action dock (up to 3 role/phase primary buttons, zero scrolling). Dragging up or tapping `Key('dock_expand_toggle')` expands the dock up to 58% viewport height to reveal `WhatIfPreviewCard`, `RoundHudBar`, Fog/Hatch & GPS tracking controls, Roster, and Host Abandon.
  * **2A Pinned Clickable Question & Push Banners + Deep-Linking ([push_notification_service.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/services/push_notification_service.dart), [investigation_book_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/questions/investigation_book_screen.dart)):** Added a persistent pinned clickable `_ActiveQuestionBannerCard` (`Key('pinned_active_question_banner')`) and clickable `_ForegroundPushBanner` (`Key('clickable_foreground_push_banner')`) right beneath the AppBar so 1 tap opens the active `HiderAnswerSheetBody` directly (or `InvestigationBookScreen` `History` tab via `initialTabIndex: 1`), plus `pendingOpenAlertType` / `pendingOpenQuestionId` OS notification tap routing.
  * **3A Clean AppBar Phase Pill ([round_hud_bar.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/state/round_hud_bar.dart)):** Removed the confusing 5-step progress strip (`STEP X/5`) and replaced it with a single compact AppBar Phase Pill (`PREP`, `HIDING`, `SEEKING`, `PAUSED`, `ENDGAME`, `FOUND`), moving `RoundHudBar` controls cleanly inside the expandable dock.
  * **4A Quiet GPS AppBar Badge & Attention-Only Banner:** Replaced the static telemetry strip with a tiny AppBar `GPS ●` badge (`_GpsAppBarBadge`, tap expands dock) and an `_AttentionBanner` that appears only when GPS/Push permissions need action.
* **Files Added / Modified:**
  * Added `test/active_shell_ux_test.dart`.
  * Modified `lib/features/game_lobby/active_game_shell_screen.dart`, `lib/features/gameplay/state/round_hud_bar.dart`, `lib/features/gameplay/map/game_map_widget.dart`, `lib/features/gameplay/questions/investigation_book_screen.dart`, `lib/core/services/push_notification_service.dart`, `lib/core/widgets/jetlag_hud/version_badge.dart`, `pubspec.yaml`, `test/app_shell_test.dart`, `test/round_state_test.dart`, `test/endgame_push_test.dart`, `test/game_lobby_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`.
* **Tests & Device Verification:**
  * Automated: `flutter analyze` (**0 issues**); `flutter test` (**66/66 passed**, including new `test/active_shell_ux_test.dart`).
  * Pixel 9 Pro XL (`4A181FDAS002ED`) & Galaxy Tab S10+ (`R5GYB35AZED`): Built `build\app\outputs\flutter-apk\app-debug.apk`, installed in-place (`adb install -r`), launched, and verified `versionCode=31` / `versionName=0.16.1`.
  * iPhone 17 Pro (TestFlight): `Not triggered (Pixel-only)` — build `+31` kept strictly increasing.
* **GitHub Backup:** Pending commit/push (`main`).
* **Next Up / Notes for Next Session:** Build **Step 16B** — Hunch Marking, Team Scratchpad, Station Triage & Endgame Search Coverage (Options A, B & D).

### v0.16.0+30 — 2026-12-16 — Step 16: Interactive Map Cutdown ("Fog of War", Remaining Stations & "What-If" Split Preview)
* **Summary of Changes:**
  * Implemented deterministic server-side cutdown engine ([recomputeMask.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/map_cutdown/recomputeMask.ts)) powered by `@turf/turf` v7 (`intersect`, `difference`, `union`, `circle`, `voronoi`, `buffer`, `simplify`, `area`), supporting **Radar** inclusion/exclusion circles (with interior hole preservation), **Thermometer** metric perpendicular bisector half-planes, **Matching** Voronoi cells + 3rd/4th admin polygons + landmass unions + station name length filtering, **Tentacles** reach circles + Voronoi match filtering, and **Measuring** POI/rail/border iso-distance buffers + Sea Level DEM station filtering.
  * Added `RoundCutdownState` onto `RoundDocWire` ([roundLogic.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/roundLogic.ts)) & [round_state.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/models/round_state.dart) and wired automatic `recomputeAndPersistRoundCutdown` into `answer_question`, `executeCommitAutoSend` (including `onQuestionTimeout`), and `lie_trickster_answer`, plus an on-demand `recompute_cutdown` action in [questionActions.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/questions/questionActions.ts) & [question_repository.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/questions/question_repository.dart).
  * Built [fog_of_war_layer.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/map/fog_of_war_layer.dart) rendering translucent `#1E3A52` inverted `Polygon.holes`, Radar-No interior excluded holes, crisp Midnight Navy perimeters, and an optional 256×256 transparent PNG `DiagonalHatchTileProvider` overlay (`HATCH: ON/OFF` toggle).
  * Updated [station_viewport_filter.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/map/station_viewport_filter.dart) & [game_map_widget.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/map/game_map_widget.dart) to dim eliminated/struck stations (`alpha: 0.25`) and render `TileOverlay` sets.
  * Built [remaining_stations_drawer.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/map/remaining_stations_drawer.dart) (`X of Y Stations Remaining`, search, `Possible / Eliminated / Manual Strikethrough` tabs, tap-to-zoom, and persistent `SharedPreferences` reversible strikethroughs for Photo deductions).
  * Built [what_if_preview_overlay.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/map/what_if_preview_overlay.dart) with live Radar & Thermometer bisector map previews and exact remaining-station split ratios, wired into [active_game_shell_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/game_lobby/active_game_shell_screen.dart), [investigation_book_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/questions/investigation_book_screen.dart), and [ask_question_sheet.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/questions/ask_question_sheet.dart).
* **Files Added / Modified:**
  * Added `functions/src/map_cutdown/recomputeMask.ts`, `functions/src/map_cutdown/recomputeMask.test.ts`, `lib/features/gameplay/map/fog_of_war_layer.dart`, `lib/features/gameplay/map/remaining_stations_drawer.dart`, `lib/features/gameplay/map/what_if_preview_overlay.dart`, `test/map_cutdown_test.dart`.
  * Modified `functions/src/game/roundLogic.ts`, `functions/src/questions/evaluateQuestion.ts`, `functions/src/questions/questionActions.ts`, `lib/core/models/round_state.dart`, `lib/features/gameplay/map/game_map_widget.dart`, `lib/features/gameplay/map/station_viewport_filter.dart`, `lib/features/gameplay/questions/question_repository.dart`, `lib/features/gameplay/questions/ask_question_sheet.dart`, `lib/features/gameplay/questions/investigation_book_screen.dart`, `lib/features/game_lobby/active_game_shell_screen.dart`, `lib/core/widgets/jetlag_hud/version_badge.dart`, `pubspec.yaml`, `test/app_shell_test.dart`, `test/question_flow_test.dart`, `test/auto_eval_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`.
* **Tests & Device Verification:**
  * Automated: `npm --prefix functions run build && npm --prefix functions test` (**45/45 Vitest passed**, 8/8 files); `flutter analyze` (**0 issues**); `flutter test` (**65/65 passed**).
  * Firebase Deployment: `questionAction` & `onQuestionTimeout` Cloud Functions v2 deployed to `hide-and-seek-van`.
  * Pixel 9 Pro XL (`4A181FDAS002ED`) & Galaxy Tab S10+ (`R5GYB35AZED`): Installed `v0.16.0+30` (`adb install -r`) & launched.
  * iPhone 17 Pro (TestFlight): `Not triggered (Pixel-only)` — Codemagic integration deferred until Milestone F while keeping `+30` build monotonic.
* **GitHub Backup:** Pending commit/push (`main`).
* **Next Up / Notes for Next Session:** Build **Step 16B** — Hunch Marking, Team Scratchpad, Station Triage & Endgame Search Coverage (Options A, B & D).

### v0.15.0+29 — 2026-12-16 — Step 15: Automatic & Auto-Suggest Question Evaluation Engine + Trickster Guard
* **Summary of Changes:**
  * Installed `@turf/turf` in `functions/` and implemented [evaluateQuestion.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/questions/evaluateQuestion.ts) covering all **62 auto-evaluable questions** across **Radar** (official Metric & Imperial cutoffs + Custom units), **Thermometer** (`Hotter` / `Colder`), **Matching** (nearest active POIs, GTFS route check, station name length, OSM Nominatim reverse-geocode street match with `fallback_manual`, 1st–4th admin divisions, island vs Mainland landmasses), **Measuring** (bilinear `ElevationGrid` DEM for Sea Level, empty `high_speed_rail` returning `Null` cleanly, BC–WA 49th parallel International Border, municipality borders, SkyTrain/WCE rail hubs, and POI distances), and **Tentacles** (`2 km` / `1 mi` POI and `25 km` / `15 mi` metro line reach) using strictly server-side Hider GPS (`liveLocations` + `hiderPrivate/state`) with zero coordinate leakage.
  * Wired Step 15 actions & lifecycle in [questionActions.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/questions/questionActions.ts), [onQuestionTimeout.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/questions/onQuestionTimeout.ts), [roundLogic.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/roundLogic.ts), and [questionLogic.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/questions/questionLogic.ts):
    * Pre-commit evaluation stored exclusively in Hider-only `rounds/{roundId}/hiderPrivate/eval_{questionId}` with Option A Auto-Send reaction scheduling (`45s` grace default), `Hold (4:55)` extension, live RTDB Hider GPS re-evaluation right at commit time for Radar/Thermometer/Held questions, background `onQuestionTimeout` auto-commit, `Ask Each Question` (`evaluate_question_now`), and **Curse of the Trickster Safety Guard** (`trickster_paused` + `lie_trickster_answer` + `dev_set_trickster` in Dev Mode).
  * Updated Flutter client: fixed `'photo'` & `'photos'` lock in [game_session.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/models/game_session.dart), added `HiderQuestionEval` & `HiderEvalStatus` in [round_question.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/models/round_question.dart), added Step 15 repository methods/provider in [question_repository.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/questions/question_repository.dart), built [answer_mode_selector.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/questions/answer_mode_selector.dart), wired Option A Reaction Window / Trickster Lie / Ask Each cards into [hider_answer_sheet.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/questions/hider_answer_sheet.dart), wired background auto-commit & inline Send Now / Hold pills in [active_game_shell_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/game_lobby/active_game_shell_screen.dart), and added Dev Trickster toggle in [dev_tools_sheet.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/state/dev_tools_sheet.dart).
* **Files Added / Modified:**
  * Added `functions/src/questions/evaluateQuestion.ts`, `functions/src/questions/evaluateQuestion.test.ts`, `lib/features/gameplay/questions/answer_mode_selector.dart`, `test/auto_eval_test.dart`.
  * Modified `functions/package.json`, `functions/package-lock.json`, `functions/src/game/roundLogic.ts`, `functions/src/questions/questionLogic.ts`, `functions/src/questions/questionActions.ts`, `functions/src/questions/onQuestionTimeout.ts`, `lib/core/models/game_session.dart`, `lib/core/models/round_state.dart`, `lib/core/models/round_question.dart`, `lib/features/gameplay/questions/question_repository.dart`, `lib/features/gameplay/questions/ask_question_sheet.dart`, `lib/features/gameplay/questions/hider_answer_sheet.dart`, `lib/features/gameplay/state/dev_tools_sheet.dart`, `lib/features/game_lobby/active_game_shell_screen.dart`, `lib/core/widgets/jetlag_hud/version_badge.dart`, `pubspec.yaml`, `test/app_shell_test.dart`, `test/question_flow_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`.
* **Tests & Device Verification:**
  * Automated: `npm --prefix functions run build && npm --prefix functions test` (**41/41 Vitest passed**, 7/7 files); `flutter analyze` (**0 issues**); `flutter test` (**62/62 passed**).
  * Firebase Deployment: `questionAction` & `onQuestionTimeout` Cloud Functions v2 deployed to `hide-and-seek-van`.
  * Pixel 9 Pro XL (`4A181FDAS002ED`) & Galaxy Tab S10+ (`R5GYB35AZED`): Installed `v0.15.0+29` (`adb install -r`) & launched.
  * iPhone 17 Pro (TestFlight): `Not triggered (Pixel-only)` — build `+29` kept strictly increasing.
* **GitHub Backup:** Pending commit/push (`main`).
* **Next Up / Notes for Next Session:** Build **Step 16** — Interactive Map Cutdown ("Fog of War" `Polygon.holes`, Remaining Stations Counter & "What-If" Split Preview) consuming `targetGeometry`.

### v0.14.0+28 — 2026-12-16 — Step 14: End-to-End Question & Answer Flow, Photo Uploads, Pre-Taken Photo Vault & Timers
* **Summary of Changes:**
  * Added read-only `rounds/{roundId}/questions/{questionId}` & `events/{eventId}` rules to [firestore.rules](file:///c:/Project%20Files/hide_and_seek/firestore.rules) while keeping `hiderPrivate/vault` Hider-only.
  * Built server-authoritative Q&A engine ([questionLogic.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/questions/questionLogic.ts), [questionActions.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/questions/questionActions.ts), [onQuestionTimeout.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/questions/onQuestionTimeout.ts)) enforcing 1 active pending question at a time, `1× / 2× / 3×` re-ask counts, scale availability (`Tentacles` locked in `Small`, etc.), server-anchored 5m/10m/20m timers (`Quick 15s Dev Timer` in Dev Mode), automatic overdue Hider clock pause (`isLate = true`, 0 card draws) + auto-resume on late answer, and FCM notifications.
  * Added `image_picker: ^1.1.2` compressed capture (`maxWidth: 1440`, JPEG q=78), iOS privacy strings ([Info.plist](file:///c:/Project%20Files/hide_and_seek/ios/Runner/Info.plist)), [round_question.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/models/round_question.dart), [photo_picker_service.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/questions/photo_picker_service.dart), and [question_repository.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/questions/question_repository.dart).
  * Built Jet Lag Broadcast Q&A UI: [investigation_book_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/questions/investigation_book_screen.dart) (`QUESTION MENU` 6-category dock + Asked Log), [ask_question_sheet.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/questions/ask_question_sheet.dart) (2-step Thermometer Start/End pins, Custom Radar numeric distance, Transit Line optional screenshot, clarification notes), [hider_answer_sheet.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/questions/hider_answer_sheet.dart) (live countdown bar, Camera/Gallery/Vault reply, `"I Cannot Answer"`), and Hider-only [photo_vault_sheet.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/questions/photo_vault_sheet.dart), wired into [active_game_shell_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/game_lobby/active_game_shell_screen.dart).
* **Files Added / Modified:**
  * Added `functions/src/questions/questionLogic.ts`, `functions/src/questions/questionActions.ts`, `functions/src/questions/onQuestionTimeout.ts`, `functions/src/questions/questionLogic.test.ts`, `lib/core/models/round_question.dart`, `lib/features/gameplay/questions/photo_picker_service.dart`, `lib/features/gameplay/questions/question_repository.dart`, `lib/features/gameplay/questions/photo_vault_sheet.dart`, `lib/features/gameplay/questions/hider_answer_sheet.dart`, `lib/features/gameplay/questions/ask_question_sheet.dart`, `lib/features/gameplay/questions/investigation_book_screen.dart`, `test/question_flow_test.dart`.
  * Modified `firestore.rules`, `functions/src/index.ts`, `functions/src/game/roundLogic.ts`, `pubspec.yaml`, `ios/Runner/Info.plist`, `lib/core/widgets/jetlag_hud/version_badge.dart`, `lib/core/models/round_state.dart`, `lib/features/game_lobby/active_game_shell_screen.dart`, `test/app_shell_test.dart`, `test/game_lobby_test.dart`, `test/location_tracking_test.dart`, `test/round_state_test.dart`, `test/endgame_push_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`.
* **Tests & Verification:**
  * Backend: `npm --prefix functions run build` clean; **33/33** Vitest tests passed (`questionLogic.test.ts` + all existing suites).
  * Flutter: `flutter analyze` **0 issues**; **57/57** Flutter tests passed (`question_flow_test.dart` + all existing suites).
  * Firebase: `firestore.rules` + all 10 Cloud Functions (`questionAction`, `onQuestionTimeout`, + 8 existing) deployed cleanly.
  * Android (`R5GYB35AZED` Galaxy Tab S10+): `adb install -r` installed & launched `v0.14.0+28` (`versionCode=28`) cleanly; Pixel 9 Pro XL pending USB re-plug.
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`.
* **Next Up / Notes for Next Session:** Flash `v0.14.0+28` onto Pixel 9 Pro XL when plugged in, then proceed to **Step 15** (Auto-Evaluation & Option A Auto-Send Reaction Window).

### v0.13.1+27 — 2026-12-15 — Step 13 Patch: Android Foreground Heads-Up Alert & Pinned Push Banner
* **Summary of Changes:**
  * Diagnosed via Cloud Functions logs & Pixel logcat (`FLTFireMsgReceiver: broadcast received for message`) that Android suppressed system heads-up notifications while the app was open in foreground, and `_ForegroundPushBanner` was hidden above the scrolled bottom fold.
  * Added `com.paulmonkey.hideandseek/alerts` `MethodChannel` (`showForegroundAlert`) in [MainActivity.kt](file:///c:/Project%20Files/hide_and_seek/android/app/src/main/kotlin/com/paulmonkey/hide_and_seek/MainActivity.kt) posting a high-importance heads-up notification + sound/vibration on `hide_and_seek_alerts` even when the app is active in foreground.
  * Wired `displayForegroundHeadsUp` into [PushMessagingGateway](file:///c:/Project%20Files/hide_and_seek/lib/core/services/push_notification_service.dart) + [PushNotificationController](file:///c:/Project%20Files/hide_and_seek/lib/core/services/push_notification_service.dart), and moved `_ForegroundPushBanner` above the map & scrollable bottom sheet in [active_game_shell_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/game_lobby/active_game_shell_screen.dart) so Endgame push banners stay pinned in view.
  * Added heads-up & pinned banner assertions in [endgame_push_test.dart](file:///c:/Project%20Files/hide_and_seek/test/endgame_push_test.dart) and bumped version to `0.13.1+27` in [pubspec.yaml](file:///c:/Project%20Files/hide_and_seek/pubspec.yaml), [version_badge.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/widgets/jetlag_hud/version_badge.dart), and [app_shell_test.dart](file:///c:/Project%20Files/hide_and_seek/test/app_shell_test.dart).
* **Files Modified:**
  * `android/app/src/main/kotlin/com/paulmonkey/hide_and_seek/MainActivity.kt`, `lib/core/services/push_notification_service.dart`, `lib/features/game_lobby/active_game_shell_screen.dart`, `pubspec.yaml`, `lib/core/widgets/jetlag_hud/version_badge.dart`, `test/app_shell_test.dart`, `test/endgame_push_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`.
* **Verification / Tests Run:**
  * `flutter analyze`: **0 issues**; `flutter test`: **54/54 passed**.
  * Pixel 9 Pro XL (`4A181FDAS002ED`): `adb install -r` installed `v0.13.1+27` (`versionCode=27`), `POST_NOTIFICATIONS: granted=true`, `ACCESS_BACKGROUND_LOCATION: granted=true`.
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`.
* **Next Up / Notes for Next Session:** Ready for **Step 14** (End-to-End Question & Answer Flow, Photo Uploads & Pre-Taken Photo Vault).

### v0.13.0+26 — 2026-12-15 — Step 13: Private Hider-Only Endgame Detection & Push Notifications (FCM)
* **Summary of Changes:**
  * Built RTDB off-transit Endgame detection ([endgameLogic.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/location/endgameLogic.ts) + [checkEndgame.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/location/checkEndgame.ts)) watching `/liveLocations/{gameId}/seekers/{seekerUid}`: checks Haversine zone radius + off-transit walking speed (`<= 2.5 m/s` sustained `>= 20s` with implied teleport-spike rejection), writing `endgameTriggeredAtEpochMs` **strictly inside `rounds/{roundId}/hiderPrivate/state`** while keeping public `round.phase === 'seeking'` so Seekers see zero leak.
  * Built reusable high-priority FCM push sender ([sendPush.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/notifications/sendPush.ts)) reading owner-only `users/{uid}/private/pushTokens` ([firestore.rules](file:///c:/Project%20Files/hide_and_seek/firestore.rules)) with `hide_and_seek_alerts` Android channel (`IMPORTANCE_HIGH`), APNs `apns-priority: 10` headers, and automatic dead-token pruning.
  * Wired [roundLogic.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/roundLogic.ts) & [roundTransitions.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/roundTransitions.ts) so Hider-only private Endgame (`trigger_endgame` / `checkEndgame`) targets only `hiderUid`, while `start_hiding`, `begin_seeking`, `pause_round`, `resume_round`, `mark_found`, and Host Dev `dev_test_push` dispatch high-priority alerts cleanly.
  * Added `firebase_messaging: ^15.2.5`, Android `hide_and_seek_alerts` notification channel ([MainActivity.kt](file:///c:/Project%20Files/hide_and_seek/android/app/src/main/kotlin/com/paulmonkey/hide_and_seek/MainActivity.kt), [AndroidManifest.xml](file:///c:/Project%20Files/hide_and_seek/android/app/src/main/AndroidManifest.xml)), iOS `UIBackgroundModes: remote-notification` ([Info.plist](file:///c:/Project%20Files/hide_and_seek/ios/Runner/Info.plist)), [push_notification_service.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/services/push_notification_service.dart), [main.dart](file:///c:/Project%20Files/hide_and_seek/lib/main.dart) listeners, `RoundState.forViewer` ([round_state.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/models/round_state.dart)), private Endgame UI ([round_hud_bar.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/state/round_hud_bar.dart), [active_game_shell_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/game_lobby/active_game_shell_screen.dart)), and Step 13 Host Dev test shortcuts ([dev_tools_sheet.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/state/dev_tools_sheet.dart)).
* **Files Added / Modified:**
  * Added `functions/src/notifications/sendPush.ts`, `functions/src/location/endgameLogic.ts`, `functions/src/location/checkEndgame.ts`, `functions/src/location/checkEndgame.test.ts`, `lib/core/services/push_notification_service.dart`, `test/endgame_push_test.dart`.
  * Modified `firestore.rules`, `functions/src/index.ts`, `functions/src/game/roundLogic.ts`, `functions/src/game/roundTransitions.ts`, `functions/src/game/roundTransitions.test.ts`, `pubspec.yaml`, `lib/core/widgets/jetlag_hud/version_badge.dart`, `android/app/src/main/kotlin/com/paulmonkey/hide_and_seek/MainActivity.kt`, `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist`, `lib/main.dart`, `lib/core/models/round_state.dart`, `lib/features/gameplay/state/round_state_provider.dart`, `lib/features/gameplay/state/round_hud_bar.dart`, `lib/features/gameplay/state/dev_tools_sheet.dart`, `lib/features/game_lobby/active_game_shell_screen.dart`, `test/app_shell_test.dart`, `test/game_lobby_test.dart`, `test/location_tracking_test.dart`, `test/round_state_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`.
* **Tests & Verification:**
  * Backend: `npm --prefix functions run build` clean; **28/28** Vitest tests passed (`checkEndgame.test.ts`, `roundTransitions.test.ts`, etc.).
  * Flutter: `flutter analyze` **0 issues**; **54/54** Flutter tests passed (including `endgame_push_test.dart`).
  * Firebase: `firestore.rules` + all 8 Cloud Functions (`checkEndgame` RTDB trigger + 7 callables) deployed cleanly to `hide-and-seek-van`.
  * Pixel 9 Pro XL (`4A181FDAS002ED`): `adb install -r` installed `v0.13.0+26` (`versionCode=26`) with `ACCESS_BACKGROUND_LOCATION: granted=true` preserved, launched cleanly.
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`.
* **Next Up / Notes for Next Session:** Ready for **Step 14** (End-to-End Question & Answer Flow, Photo Uploads & Pre-Taken Photo Vault).

### v0.12.3+25 — 2026-12-15 — Step 12 Patch v3: Fix Sticky "Allow All The Time" Banner & Decoupled Real-Time GPS Cadence
* **Summary of Changes:**
  * Added `WidgetsBindingObserver` + `didChangeAppLifecycleState(AppLifecycleState.resumed)` to [active_game_shell_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/game_lobby/active_game_shell_screen.dart) so returning from Android App Settings immediately calls `refreshPermissionStatus()` (and resets auto-start if GPS wasn't running yet).
  * Fixed `requestBackgroundUpgrade()` in [location_service.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/location/location_service.dart) to check `Geolocator.checkPermission()` first and open Android App Settings directly when `whileInUse`, avoiding `geolocator_android-4.6.2`'s `requestPermission()` quirk that omitted `ACCESS_BACKGROUND_LOCATION` and falsely overwrote `always` with `whileInUse`.
  * Decoupled real-time live map pin updates from historical replay breadcrumbs: updated `AndroidSettings` (`intervalDuration: 1s`, `distanceFilter: 2m`) + `shouldPublishLocationPing` (**`2s / 3m`** normal, **`1s / 2m`** Endgame) vs. new `shouldRecordBreadcrumb` (**`10s / 25m`** normal, **`5s / 10m`** Endgame) + optional `writeBreadcrumb` flag on `LiveLocationRepository.publishLiveLocation`.
  * Updated tests in [location_tracking_test.dart](file:///c:/Project%20Files/hide_and_seek/test/location_tracking_test.dart), [game_lobby_test.dart](file:///c:/Project%20Files/hide_and_seek/test/game_lobby_test.dart), [round_state_test.dart](file:///c:/Project%20Files/hide_and_seek/test/round_state_test.dart), and bumped version to `0.12.3+25` in [pubspec.yaml](file:///c:/Project%20Files/hide_and_seek/pubspec.yaml), [version_badge.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/widgets/jetlag_hud/version_badge.dart), and [app_shell_test.dart](file:///c:/Project%20Files/hide_and_seek/test/app_shell_test.dart).
* **Files Modified:**
  * `lib/features/gameplay/location/location_service.dart`, `lib/features/game_lobby/active_game_shell_screen.dart`, `pubspec.yaml`, `lib/core/widgets/jetlag_hud/version_badge.dart`, `test/app_shell_test.dart`, `test/location_tracking_test.dart`, `test/game_lobby_test.dart`, `test/round_state_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`.
* **Verification / Tests Run:**
  * `flutter analyze`: **0 issues**; `flutter test`: **52/52 passed**.
  * Pixel 9 Pro XL (`4A181FDAS002ED`): `adb install -r` preserved `ACCESS_BACKGROUND_LOCATION: granted=true`, launched `v0.12.3+25` cleanly.
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`.
* **Next Up / Notes for Next Session:** Ready for **Step 13** (Private Hider-Only Endgame Detection & Push Notifications / FCM).

### v0.12.2+24 — 2026-12-15 — Step 12 Patch v2: Auto-Start Live GPS, Direct Child RTDB Writes & Dual Dev GPS Simulators
* **Summary of Changes:**
  * Added `startTrackingIfPermitted(...)` auto-start in [location_service.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/location/location_service.dart) + [active_game_shell_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/game_lobby/active_game_shell_screen.dart) so opening an active game automatically streams GPS when permission was already accepted, with a `getCurrentPosition` fallback when OS location cache is cold and optimistic `lastPublished` own-pin rendering.
  * Switched [FirebaseLiveLocationRepository](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/location/location_service.dart) `publishLiveLocation` and `flushBreadcrumbs` from root `.update(...)` to direct child `.set(...)` / `.update(...)` under `liveLocations/$gameId/$bucket/$uid` and `liveBreadcrumbs/$gameId/$roundId/$bucket/$uid`, surfacing any RTDB error concisely on the GPS banner.
  * Replaced the single `Simulate GPS Ping` chip with **`Simulate Hider GPS`** & **`Simulate Seeker GPS`** in [dev_tools_sheet.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/state/dev_tools_sheet.dart) + `pushSimulatedFix(..., targetUid: ...)` so both Hider and `dev_mock_seeker` pins can be tested on 1 phone alongside `Preview as Seeker`.
  * Added regression test for `pushSimulatedFix(targetUid: 'dev_mock_seeker')` in [location_tracking_test.dart](file:///c:/Project%20Files/hide_and_seek/test/location_tracking_test.dart) and bumped version to `0.12.2+24` in [pubspec.yaml](file:///c:/Project%20Files/hide_and_seek/pubspec.yaml), [version_badge.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/widgets/jetlag_hud/version_badge.dart), and [app_shell_test.dart](file:///c:/Project%20Files/hide_and_seek/test/app_shell_test.dart).
* **Files Modified:**
  * `lib/features/gameplay/location/location_service.dart`, `lib/features/gameplay/state/dev_tools_sheet.dart`, `lib/features/game_lobby/active_game_shell_screen.dart`, `pubspec.yaml`, `lib/core/widgets/jetlag_hud/version_badge.dart`, `test/app_shell_test.dart`, `test/location_tracking_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`.
* **Verification / Tests Run:**
  * `flutter analyze`: **0 issues**; `flutter test`: **52/52 passed**.
  * `flutter build apk --debug` + USB install/launch on attached Android device(s).
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`.
* **Next Up / Notes for Next Session:** Ready for **Step 13** (Private Hider-Only Endgame Detection & Push Notifications / FCM).

### v0.12.1+23 — 2026-12-15 — Step 12 Patch: Fix RTDB `seekers` Parent-Node `.read` Cascade
* **Summary of Changes:**
  * Added parent-level `.read` participant checks directly on `liveLocations/$gameId/seekers`, `liveBreadcrumbs/$gameId/$roundId/seekers`, and `presence/$gameId` in [database.rules.json](file:///c:/Project%20Files/hide_and_seek/database.rules.json) so querying `liveLocations/{gameId}/seekers` streams Seeker teardrop avatar pins cleanly to both Seekers and the Hider, while keeping `hiderPrivate/$uid` strictly Hider-only.
  * Added regression assertions in [liveMetaSync.test.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/liveMetaSync.test.ts) and bumped app version to `0.12.1+23` in [pubspec.yaml](file:///c:/Project%20Files/hide_and_seek/pubspec.yaml), [version_badge.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/widgets/jetlag_hud/version_badge.dart), and [app_shell_test.dart](file:///c:/Project%20Files/hide_and_seek/test/app_shell_test.dart).
* **Files Modified:**
  * `database.rules.json`, `functions/src/game/liveMetaSync.test.ts`, `pubspec.yaml`, `lib/core/widgets/jetlag_hud/version_badge.dart`, `test/app_shell_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`.
* **Verification / Tests Run:**
  * `npm --prefix functions test`: **21/21 Vitest passed**; `firebase deploy --only database --force`: **RTDB rules released cleanly**.
  * `flutter analyze`: **0 issues**; `flutter test`: **51/51 passed**.
  * `flutter build apk --debug` + USB install/launch on attached Android device(s).
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`.
* **Next Up / Notes for Next Session:** Ready for **Step 13** (Private Hider-Only Endgame Detection & Push Notifications / FCM).

### v0.12.0+22 — 2026-12-15 — Step 12: Background Live GPS Tracking (RTDB), Role-Based Visibility & Offline Breadcrumb Buffering
* **Summary of Changes:**
  * Hardened RTDB rules in [database.rules.json](file:///c:/Project%20Files/hide_and_seek/database.rules.json) with participant-scoped `liveLocations/$gameId/seekers/$uid` and `liveBreadcrumbs/$gameId/$roundId/seekers/$uid`, strict Hider-only `hiderPrivate/$uid` isolation (`trackerReversed == true` override reserved for *Untethered Spirit*), admin-only `liveMeta/$gameId` & `transitCache`, and `presence/$gameId/$uid`; synced `liveMeta` across [liveMetaSync.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/liveMetaSync.ts), [createGame.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/createGame.ts), and [roundTransitions.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/roundTransitions.ts).
  * Configured Android Foreground Service + background location & notification permissions ([AndroidManifest.xml](file:///c:/Project%20Files/hide_and_seek/android/app/src/main/AndroidManifest.xml)), iOS `UIBackgroundModes: location` + usage strings ([Info.plist](file:///c:/Project%20Files/hide_and_seek/ios/Runner/Info.plist)), and added `shared_preferences` in [pubspec.yaml](file:///c:/Project%20Files/hide_and_seek/pubspec.yaml).
  * Implemented persistent tunnel ring-buffer queue ([offline_breadcrumb_queue.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/location/offline_breadcrumb_queue.dart)) and throttled RTDB GPS streaming controller ([location_service.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/location/location_service.dart): `12s/25m` normal vs. `5s/10m` Endgame, `.info/connected` auto-flush, `onDisconnect()` presence, and `Allow all the time` upgrade prompt).
  * Built Jet Lag teardrop player avatar map pins modeled on `Seeker Map.png` ([avatar_teardrop_pin.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/widgets/jetlag_hud/avatar_teardrop_pin.dart)) and wired live role-based GPS markers, `_LiveGpsStatusStrip`, and Host Dev Tools `Simulate GPS Ping` into [active_game_shell_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/game_lobby/active_game_shell_screen.dart) & [dev_tools_sheet.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/state/dev_tools_sheet.dart).
  * Added RTDB rules & `liveMeta` tests ([liveMetaSync.test.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/liveMetaSync.test.ts)), Flutter Step 12 throttle/offline-queue/role-isolation tests ([location_tracking_test.dart](file:///c:/Project%20Files/hide_and_seek/test/location_tracking_test.dart)), updated [game_lobby_test.dart](file:///c:/Project%20Files/hide_and_seek/test/game_lobby_test.dart), [round_state_test.dart](file:///c:/Project%20Files/hide_and_seek/test/round_state_test.dart), [app_shell_test.dart](file:///c:/Project%20Files/hide_and_seek/test/app_shell_test.dart), and bumped version to `0.12.0+22`.
* **Files Added / Modified:**
  * Added: `functions/src/game/liveMetaSync.ts`, `functions/src/game/liveMetaSync.test.ts`, `lib/features/gameplay/location/offline_breadcrumb_queue.dart`, `lib/features/gameplay/location/location_service.dart`, `lib/core/widgets/jetlag_hud/avatar_teardrop_pin.dart`, `test/location_tracking_test.dart`.
  * Modified: `database.rules.json`, `functions/src/game/createGame.ts`, `functions/src/game/roundTransitions.ts`, `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist`, `pubspec.yaml`, `pubspec.lock`, `lib/core/widgets/jetlag_hud/version_badge.dart`, `lib/features/gameplay/state/dev_tools_sheet.dart`, `lib/features/game_lobby/active_game_shell_screen.dart`, `test/app_shell_test.dart`, `test/game_lobby_test.dart`, `test/round_state_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`.
* **Verification / Tests Run:**
  * `npm --prefix functions test`: **21/21 Vitest passed**; `npm --prefix functions run build`: **`tsc` clean**.
  * `flutter analyze`: **0 issues** (`No issues found!`).
  * `flutter test`: **51/51 passed**.
  * `firebase deploy --only "database,functions" --force`: **RTDB rules + 7 Cloud Functions live**.
  * `flutter build apk --debug` + USB install/launch on attached Android device(s).
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`.
* **Next Up / Notes for Next Session:** Test live background GPS + simulated tunnel reconnect on Pixel (`v0.12.0+22`) + Tablet, then proceed to **Step 13** (Private Hider-Only Endgame Detection & Push Notifications / FCM).

### v0.11.2+21 — 2026-12-15 — Option 1B Game Clean-Up + Option 2A Host-Only Developer Test Mode
* **Summary of Changes:**
  * Implemented **Option 1B (Game Clean-Up)**: added Cloud Function `deleteGame` ([createGame.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/createGame.ts), exported in [index.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/index.ts)) to recursively delete Host-owned `games/{gameId}` + `rounds/` + `hiderPrivate/` subcollections and Cloud Storage snapshots (up to 25 per batch), added `isVisibleOnHome()` 24-hour stale lobby auto-hide in [game_session.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/models/game_session.dart), fixed `paused` routing on Home `Open`, and added `⋮` (`Archive` / `Delete Permanently` / `Leave Room`) + `Clean Up` (`Delete All Dev Games` / `Archive All Hosted`) menus in [mobile_shell_screens.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/home/mobile_shell_screens.dart) & [game_repository.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/game_lobby/game_repository.dart).
  * Implemented **Option 2A (Host-Only Developer Test Mode)**: added `isDevMode` switch on [create_game_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/game_lobby/create_game_screen.dart), solo 1-player dev start support in [gameLobbyLogic.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/gameLobbyLogic.ts) & [lobby_room_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/game_lobby/lobby_room_screen.dart), pure dev transitions (`applyDevSetPhase`, `applyDevExpireTimer`, `applyDevClearHidingZone`, `applyDevSwapHider`) in [roundLogic.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/roundLogic.ts) and Host-only `dev_set_phase`, `dev_swap_role`, `dev_expire_timer`, `dev_clear_zone`, `dev_reset_round` guards in [roundTransitions.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/roundTransitions.ts).
  * Built collapsible Host-only `Dev Tools` drawer ([dev_tools_sheet.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/state/dev_tools_sheet.dart)) and tappable 5-step phase jumper pills in [round_hud_bar.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/state/round_hud_bar.dart) + [active_game_shell_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/game_lobby/active_game_shell_screen.dart) with local `Preview as Seeker` toggle (`PREVIEWING AS SEEKER` banner), live server Hider reassignment, step rewind/jump, timer expiry shortcut, and round reset.
  * Updated [gameLobby.test.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/gameLobby.test.ts), [roundTransitions.test.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/roundTransitions.test.ts), [round_state_test.dart](file:///c:/Project%20Files/hide_and_seek/test/round_state_test.dart), [game_lobby_test.dart](file:///c:/Project%20Files/hide_and_seek/test/game_lobby_test.dart), [app_shell_test.dart](file:///c:/Project%20Files/hide_and_seek/test/app_shell_test.dart), and bumped app version to `0.11.2+21`.
* **Files Added / Modified:**
  * Added: `lib/features/gameplay/state/dev_tools_sheet.dart`.
  * Modified: `functions/src/game/gameLobbyLogic.ts`, `functions/src/game/roundLogic.ts`, `functions/src/game/createGame.ts`, `functions/src/game/roundTransitions.ts`, `functions/src/index.ts`, `functions/src/game/gameLobby.test.ts`, `functions/src/game/roundTransitions.test.ts`, `lib/core/models/game_session.dart`, `lib/features/game_lobby/game_repository.dart`, `lib/features/home/mobile_shell_screens.dart`, `lib/features/game_lobby/create_game_screen.dart`, `lib/features/game_lobby/lobby_room_screen.dart`, `lib/features/gameplay/state/round_state_provider.dart`, `lib/features/gameplay/state/round_hud_bar.dart`, `lib/features/game_lobby/active_game_shell_screen.dart`, `pubspec.yaml`, `lib/core/widgets/jetlag_hud/version_badge.dart`, `test/app_shell_test.dart`, `test/game_lobby_test.dart`, `test/round_state_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`.
* **Verification / Tests Run:**
  * `npm --prefix functions test`: **19/19 Vitest passed**; `npm --prefix functions run build`: **`tsc` clean**.
  * `flutter analyze`: **0 issues**; `flutter test`: **48/48 passed**.
  * `firebase deploy --only functions --force`: **`deleteGame`, `createGame`, `updateLobbyAndStart`, `roundTransition` live**.
  * `flutter build apk --debug` + USB install/launch on attached Android device(s).
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`.
* **Next Up / Notes for Next Session:** Ready for **Step 12** (Background Live GPS Tracking in RTDB, Role-Based Visibility & Offline Breadcrumb Buffering).

### v0.11.1+20 — 2026-12-15 — Step 11 Polish: Fix `hiderPrivate` Rule Race, Single Clock, Zone Zoom & 5-Step Workflow UX
* **Summary of Changes:**
  * Updated [firestore.rules](file:///c:/Project%20Files/hide_and_seek/firestore.rules) `rounds/{roundId}/hiderPrivate/{docId}` rule with a safe `exists(...)` check on `rounds/{roundId}` (falling back to `games/{gameId}.currentHiderUid` before the round subdoc exists) and guarded the listener in [active_game_shell_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/game_lobby/active_game_shell_screen.dart) (`isHider && round != null` + cache invalidation on `lockHidingZone`/`beginSeeking`) plus concise `FirebaseFunctionsException` SnackBar messages.
  * Fixed duplicate on-screen clocks in [broadcast_timer_card.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/widgets/jetlag_hud/broadcast_timer_card.dart) (only other players' completed rounds stack below the active clock; never duplicates the live Hider row underneath itself) and [round_hud_bar.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/state/round_hud_bar.dart) (replaced redundant right-hand timer with `STEP X/5` indicator).
  * Added a 5-step phase progress strip (`1 Prep` → `5 Found`), role-specific step guidance, `Zoom to Zone` / auto-pan-and-zoom map camera support (`focusTarget` / `focusRequestNonce` in [game_map_widget.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/map/game_map_widget.dart)), shared Starting Hub Azure pin, thicker high-alert Endgame circle (`strokeWidth: 5`, `#E53935` + floating `ENDGAME — STAY INSIDE ZONE` map banner).
  * Updated [roundTransitions.test.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/roundTransitions.test.ts), [round_state_test.dart](file:///c:/Project%20Files/hide_and_seek/test/round_state_test.dart), and [app_shell_test.dart](file:///c:/Project%20Files/hide_and_seek/test/app_shell_test.dart), and bumped version to `0.11.1+20`.
* **Files Modified:**
  * `firestore.rules`, `functions/src/game/roundTransitions.test.ts`, `lib/core/widgets/jetlag_hud/broadcast_timer_card.dart`, `lib/features/gameplay/map/game_map_widget.dart`, `lib/features/gameplay/state/round_hud_bar.dart`, `lib/features/game_lobby/active_game_shell_screen.dart`, `pubspec.yaml`, `lib/core/widgets/jetlag_hud/version_badge.dart`, `test/app_shell_test.dart`, `test/round_state_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`.
* **Verification / Tests Run:**
  * `npm --prefix functions test`: **18/18 Vitest passed**; `firebase deploy --only firestore:rules --force`: **released cleanly**.
  * `flutter analyze`: **0 issues**; `flutter test`: **46/46 passed**.
  * `flutter build apk --debug` + USB install/launch on attached Android device(s).
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`.
* **Next Up / Notes for Next Session:** Test `v0.11.1+20` on Pixel + tablet, then proceed to **Step 12**.

### v0.11.0+19 — 2026-12-15 — Step 11: Round State Machine, Server-Anchored Timers, Pause/Rest & Hiding Zone Lock-In
* **Summary of Changes:**
  * Hardened [firestore.rules](file:///c:/Project%20Files/hide_and_seek/firestore.rules) with `rounds/{roundId}` participant read access (server-only writes) and strict `rounds/{roundId}/hiderPrivate/{docId}` isolation readable only by `round.hiderUid`, and released rules to Firebase.
  * Implemented the pure TypeScript round state machine ([roundLogic.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/roundLogic.ts)) and Cloud Functions v2 callable ([roundTransitions.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/roundTransitions.ts), exported in [index.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/index.ts)) supporting `prep -> hiding -> seeking -> endgame -> found`, server-anchored timestamps, Pause/Rest accumulation (`totalPausedSec`, `seekingPausedSec`), Hider-private Hiding Zone lock-in (`500 m / 1 km` metric, `402 m / 805 m` imperial), and host early game abandon; updated [createGame.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/createGame.ts) (`updateLobbyAndStart`) to initialize `rounds/round_1` + `hiderPrivate/state` on round launch.
  * Added Flutter Step 11 models, server-offset clock math, and streams in [round_state.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/models/round_state.dart), [round_state_provider.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/state/round_state_provider.dart), [game_session.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/models/game_session.dart) (`GameStatus.paused`, `CompletedRoundScore`), and [game_repository.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/game_lobby/game_repository.dart).
  * Built the Jet Lag Broadcast Clock & Standings HUD ([broadcast_timer_card.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/widgets/jetlag_hud/broadcast_timer_card.dart), modeled on `Timers and Curses.png` with tabular `HH:MM:SS` digits and Gold/Silver/Bronze `1st`/`2nd`/`3rd` badges), searchable Hiding Zone & Starting Hub picker ([hiding_zone_picker_sheet.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/map/hiding_zone_picker_sheet.dart)), and round controls ([round_hud_bar.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/state/round_hud_bar.dart)), wired into [active_game_shell_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/game_lobby/active_game_shell_screen.dart) & [game_map_widget.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/map/game_map_widget.dart) (drawing the private `hider_zone_circle` exclusively for the Hider plus auto-lock fallback on hiding timer expiry).
  * Added 6 Vitest tests ([roundTransitions.test.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/roundTransitions.test.ts)), Flutter clock/HUD/Hider-vs-Seeker isolation widget tests ([round_state_test.dart](file:///c:/Project%20Files/hide_and_seek/test/round_state_test.dart)), updated [game_lobby_test.dart](file:///c:/Project%20Files/hide_and_seek/test/game_lobby_test.dart) & [app_shell_test.dart](file:///c:/Project%20Files/hide_and_seek/test/app_shell_test.dart), and bumped app version to `0.11.0+19`.
* **Files Added / Modified:**
  * Added: `functions/src/game/roundLogic.ts`, `functions/src/game/roundTransitions.ts`, `functions/src/game/roundTransitions.test.ts`, `lib/core/models/round_state.dart`, `lib/features/gameplay/state/round_state_provider.dart`, `lib/core/widgets/jetlag_hud/broadcast_timer_card.dart`, `lib/features/gameplay/map/hiding_zone_picker_sheet.dart`, `lib/features/gameplay/state/round_hud_bar.dart`, `test/round_state_test.dart`.
  * Modified: `firestore.rules`, `functions/src/game/createGame.ts`, `functions/src/index.ts`, `lib/core/models/game_session.dart`, `lib/features/game_lobby/game_repository.dart`, `lib/features/gameplay/map/game_map_widget.dart`, `lib/features/game_lobby/active_game_shell_screen.dart`, `pubspec.yaml`, `lib/core/widgets/jetlag_hud/version_badge.dart`, `test/app_shell_test.dart`, `test/game_lobby_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`.
* **Verification / Tests Run:**
  * `npm --prefix functions test`: **18/18 Vitest passed**; `npm --prefix functions run build`: **`tsc` clean**.
  * `firebase deploy --only "functions,firestore:rules" --force`: **`roundTransition` created + 5 existing functions & `firestore.rules` updated & live**.
  * `flutter analyze`: **0 issues** (`No issues found!`).
  * `flutter test`: **45/45 passed**.
  * `flutter build apk --debug` + `flutter install --debug -d 4A181FDAS002ED` + `adb shell am start`: Built and launched `v0.11.0+19` on attached Pixel 9 Pro XL (`4A181FDAS002ED`). *(Connect Android tablet `SM_X820` via USB to push `app-debug.apk` to the second device for 2-player sync test.)*
* **Pixel 9 Pro XL Verification:** Installed and launched `v0.11.0+19` via USB (`4A181FDAS002ED`).
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`.
* **Next Up / Notes for Next Session:** Ready for **Step 12** (Background Live GPS Tracking in RTDB, Role-Based Teardrop Avatar Visibility & Offline Breadcrumb Buffering).

### v0.10.0+18 — 2026-12-15 — Step 10: Multiplayer Game Lobby, 6-Char Room Codes, Pack Snapshotting & Role Assignment
* **Summary of Changes:**
  * Added an indoor GPS timeout fallback in [transit_live_service.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/transit/transit_live_service.dart) (`getLastKnownPosition()` within 2 min fast-path + fallback on `TimeoutException`).
  * Updated [firestore.rules](file:///c:/Project%20Files/hide_and_seek/firestore.rules) with `games/{gameId}` lobby/participant security rules and strict Hider-only `hiderPrivate/{docId}` subcollection isolation, and released rules to Firebase.
  * Implemented Cloud Functions v2 game lobby domain logic ([gameLobbyLogic.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/gameLobbyLogic.ts)) and 3 callables ([createGame.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/createGame.ts)): `createGame` (unique 6-char room code + immutable `area_pack.json` & `card_pack.json` Cloud Storage snapshots under `games/{gameId}/snapshots/`), `joinGame` (transactional join enforcing 4-player cap), and `updateLobbyAndStart` (Hider assignment, role randomization, rotation reordering, 2–4 player validation, `Start Round` / `Leave` / `Abandon`), exported from [index.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/index.ts).
  * Built Flutter Step 10 models, repository & UI: [game_session.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/models/game_session.dart), [game_repository.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/game_lobby/game_repository.dart), [create_game_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/game_lobby/create_game_screen.dart), [join_game_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/game_lobby/join_game_screen.dart), [lobby_room_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/game_lobby/lobby_room_screen.dart), and [active_game_shell_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/game_lobby/active_game_shell_screen.dart) wired into [router.dart](file:///c:/Project%20Files/hide_and_seek/lib/app/router.dart) and [mobile_shell_screens.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/home/mobile_shell_screens.dart) (with live `RESUME LOBBY/ACTIVE` banners + Host / Join by Code controls).
  * Added 5 Vitest lobby unit tests ([gameLobby.test.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/game/gameLobby.test.ts)), Flutter lobby/join/start widget tests ([game_lobby_test.dart](file:///c:/Project%20Files/hide_and_seek/test/game_lobby_test.dart)), updated [app_shell_test.dart](file:///c:/Project%20Files/hide_and_seek/test/app_shell_test.dart), and bumped version to `0.10.0+18`.
* **Files Added / Modified:**
  * Added: `functions/src/game/gameLobbyLogic.ts`, `functions/src/game/createGame.ts`, `functions/src/game/gameLobby.test.ts`, `lib/core/models/game_session.dart`, `lib/features/game_lobby/game_repository.dart`, `lib/features/game_lobby/create_game_screen.dart`, `lib/features/game_lobby/join_game_screen.dart`, `lib/features/game_lobby/lobby_room_screen.dart`, `lib/features/game_lobby/active_game_shell_screen.dart`, `test/game_lobby_test.dart`.
  * Modified: `lib/features/gameplay/transit/transit_live_service.dart`, `firestore.rules`, `functions/src/index.ts`, `lib/app/router.dart`, `lib/features/home/mobile_shell_screens.dart`, `pubspec.yaml`, `lib/core/widgets/jetlag_hud/version_badge.dart`, `test/app_shell_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`.
* **Verification / Tests Run:**
  * `npm --prefix functions test`: **12/12 Vitest passed**; `npm --prefix functions run build`: **`tsc` clean**.
  * `firebase deploy --only "functions,firestore:rules" --force` + `firebase deploy --only functions:createGame --force`: **`createGame`, `joinGame`, `updateLobbyAndStart`, `getStopDepartures`, `getTransitEta` & `firestore.rules` live**.
  * `flutter analyze`: **0 issues** (`No issues found!`).
  * `flutter test`: **38/38 passed**.
  * `flutter build apk --debug` + `flutter install --debug -d 4A181FDAS002ED` + `adb shell am start`: Built and launched `v0.10.0+18` on attached Pixel 9 Pro XL (`4A181FDAS002ED`).
* **Pixel 9 Pro XL Verification:** Installed and launched `v0.10.0+18` via USB (`4A181FDAS002ED`).
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`.
* **Next Up / Notes for Next Session:** Ready for **Step 11** (Round State Machine, Broadcast Timers HUD, Pause/Rest & Hiding Zone Lock-In); Android Emulator (`Pixel_9_Pro_XL`) is available locally for 2-player live testing alongside your Pixel 9 Pro XL.

### v0.9.2+17 — 2026-12-15 — Step 9 Polish v2: Strip `undefined` Fields Before RTDB Cache Writes
* **Summary of Changes:**
  * Deleted and re-created `getTransitEta(us-central1)` with `invoker: 'public'` so Cloud Run cleanly attached the public HTTP transport invoker binding while Firebase `request.auth` checks remain enforced.
  * Fixed the `Error: set failed: value argument contains undefined in property '...lineColorHex'` crash seen in live `getTransitEta` logs by only attaching optional keys on `TransitEtaLeg` when defined/non-empty in [getTransitEta.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/transit/getTransitEta.ts) and sanitizing RTDB `set(...)` payloads via `JSON.parse(JSON.stringify(...))` across both [getTransitEta.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/transit/getTransitEta.ts) and [getStopDepartures.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/transit/getStopDepartures.ts).
  * Added an RTDB-safe regression test (`produces zero undefined values in parsed Routes API legs`) in [transit.test.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/transit/transit.test.ts).
  * Bumped app version to `0.9.2+17` in [pubspec.yaml](file:///c:/Project%20Files/hide_and_seek/pubspec.yaml), [version_badge.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/widgets/jetlag_hud/version_badge.dart), and [app_shell_test.dart](file:///c:/Project%20Files/hide_and_seek/test/app_shell_test.dart).
* **Files Added / Modified:**
  * Modified: `functions/src/transit/getTransitEta.ts`, `functions/src/transit/getStopDepartures.ts`, `functions/src/transit/transit.test.ts`, `pubspec.yaml`, `lib/core/widgets/jetlag_hud/version_badge.dart`, `test/app_shell_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`.
* **Verification / Tests Run:**
  * `npm --prefix functions test`: **7/7 Vitest passed**; `npm --prefix functions run build`: **`tsc` clean**.
  * `firebase deploy --only functions --force`: **`getTransitEta(us-central1)` & `getStopDepartures(us-central1)` updated & live**.
  * `flutter analyze`: **0 issues** (`No issues found!`).
  * `flutter test`: **36/36 passed**.
  * `flutter build apk --debug` + `flutter install --debug -d 4A181FDAS002ED` + `adb shell am start`: Built and launched `v0.9.2+17` on attached Pixel 9 Pro XL (`4A181FDAS002ED`).
* **Pixel 9 Pro XL Verification:** Installed and launched `v0.9.2+17` via USB (`4A181FDAS002ED`).
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`.
* **Next Up / Notes for Next Session:** Verify live **`Transit ETA from Here`** on Pixel (`v0.9.2+17`), then proceed to **Step 10** (Game Lobby, Room Codes, Pack Snapshotting & Role Assignment).

### v0.9.1+16 — 2026-12-15 — Step 9 Polish: Jet Lag Fog-of-War Mask, ETA Invoker Fix & Clickable Alert Badge
* **Summary of Changes:**
  * Fixed the `401 / UNAUTHENTICATED` Cloud Run transport error on `getTransitEta` by adding `invoker: 'public'` to `onCall(...)` options in both [getTransitEta.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/transit/getTransitEta.ts) and [getStopDepartures.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/transit/getStopDepartures.ts) (keeping Firebase `request.auth` checks enforced inside both callables) and re-deploying Functions (`firebase deploy --only functions --force`).
  * Replaced the full-area green polygon shading with **Option A — Jet Lag Inverted Fog-of-War Mask + Subtle Municipality Borders**: added `dart_jts` (`0.3.0+1`) + `unionPlayableRings` & `buildFogOfWarOuterRing` in [geo_polygon_utils.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/utils/geo_polygon_utils.dart), and updated `buildAreaPackMapOverlays` in [station_viewport_filter.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/map/station_viewport_filter.dart) so the playable area stays completely crisp/untinted, out-of-play areas are dimmed by `pack_fog_mask` (`fogOfWarSlate` at `0.30` alpha using unioned `Polygon.holes`), outer perimeter uses a `2 px` Navy `Polyline`, and individual municipalities render subtle `1 px` transparent-fill borders.
  * Updated [stop_details_sheet.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/transit/stop_details_sheet.dart) to extract concise readable error messages (`FirebaseFunctionsException.message`, no stack traces) and replaced the always-expanded alerts block with a compact clickable **`N Alert(s)`** pill badge next to `"UPCOMING DEPARTURES"` that opens an alert details modal when tapped.
  * Updated tests in [area_pack_test.dart](file:///c:/Project%20Files/hide_and_seek/test/area_pack_test.dart), [transit_live_test.dart](file:///c:/Project%20Files/hide_and_seek/test/transit_live_test.dart), and [app_shell_test.dart](file:///c:/Project%20Files/hide_and_seek/test/app_shell_test.dart), and bumped app version to `0.9.1+16`.
* **Files Added / Modified:**
  * Modified: `functions/src/transit/getTransitEta.ts`, `functions/src/transit/getStopDepartures.ts`, `pubspec.yaml`, `pubspec.lock`, `lib/core/widgets/jetlag_hud/version_badge.dart`, `lib/core/utils/geo_polygon_utils.dart`, `lib/features/gameplay/map/station_viewport_filter.dart`, `lib/features/gameplay/transit/stop_details_sheet.dart`, `test/area_pack_test.dart`, `test/transit_live_test.dart`, `test/app_shell_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`.
* **Verification / Tests Run:**
  * `npm --prefix functions test`: **6/6 Vitest passed**; `npm --prefix functions run build`: **`tsc` clean**.
  * `firebase deploy --only functions --force`: **`getStopDepartures(us-central1)` & `getTransitEta(us-central1)` updated & live**.
  * `flutter analyze`: **0 issues** (`No issues found!`).
  * `flutter test`: **36/36 passed**.
  * `flutter build apk --debug` + `flutter install --debug -d 4A181FDAS002ED` + `adb shell am start`: Built and launched `v0.9.1+16` on attached Pixel 9 Pro XL (`4A181FDAS002ED`).
* **Pixel 9 Pro XL Verification:** Installed and launched `v0.9.1+16` via USB (`4A181FDAS002ED`).
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`.
* **Next Up / Notes for Next Session:** Ready for **Step 10** (Game Lobby, Room Codes, Pack Snapshotting & Role Assignment) once Pixel verification of ETA + Fog-of-War + clickable alert badge is confirmed.

### v0.9.0+15 — 2026-12-15 — Step 9: Live Future TransLink Departures (GTFS-RT + Scheduled Fallback) & Toggleable Point-to-Point Transit ETA
* **Summary of Changes:**
  * Extended [ingest_gtfs.py](file:///c:/Project%20Files/hide_and_seek/tools/gtfs_ingest/ingest_gtfs.py) with `build_schedule_bundle` to generate and upload `regions/lower_mainland_bc/gtfs_schedules.json` (**750.9 KB**, `237` route metadata entries + `325` SkyTrain/SeaBus/WCE/RapidBus stop schedules in `America/Vancouver`) so stops without GTFS-RT trips (SkyTrain & WCE) always show accurate upcoming scheduled departures.
  * Scaffolded Node 22 / TypeScript Cloud Functions v2 in `functions/` (`package.json`, `tsconfig.json`, [firebase.json](file:///c:/Project%20Files/hide_and_seek/firebase.json), [.gitignore](file:///c:/Project%20Files/hide_and_seek/.gitignore)) and implemented [getStopDepartures.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/transit/getStopDepartures.ts) and [getTransitEta.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/transit/getTransitEta.ts) exported from [index.ts](file:///c:/Project%20Files/hide_and_seek/functions/src/index.ts).
  * Enforced strict future-only departure filtering (`departureEpochSec >= nowEpochSec`), Azure WAF `User-Agent` headers on TransLink GTFS-RT v3 feeds, hybrid RTDB/Cloud Storage caching with adaptive daily TTL (`60s` → `90s` → `120s` → static-only at `>=950` calls) staying comfortably under TransLink's `1,000` calls/day limit, and a `2-minute` shared RTDB cache for Google Routes API (`computeRoutes` `TRANSIT`). Stored `TRANSLINK_API_KEY` and `GOOGLE_ROUTES_API_KEY` strictly in Firebase Secret Manager and deployed both functions to `us-central1`.
  * Added Flutter models, state, callable/GPS service, interactive HUD toggle pill (`ETA: OFF` / `ETA: ON`), and [stop_details_sheet.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/transit/stop_details_sheet.dart) wired onto station markers across both [game_map_widget.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/map/game_map_widget.dart) and [area_pack_picker_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/area_packs/area_pack_picker_screen.dart).
* **Files Added / Modified:**
  * Added: `functions/package.json`, `functions/package-lock.json`, `functions/tsconfig.json`, `functions/src/index.ts`, `functions/src/transit/getStopDepartures.ts`, `functions/src/transit/getTransitEta.ts`, `functions/src/transit/transit.test.ts`, `lib/features/gameplay/transit/transit_live_models.dart`, `lib/features/gameplay/transit/eta_toggle_provider.dart`, `lib/features/gameplay/transit/transit_live_service.dart`, `lib/features/gameplay/transit/stop_details_sheet.dart`, `test/transit_live_test.dart`.
  * Modified: `tools/gtfs_ingest/ingest_gtfs.py`, `tools/gtfs_ingest/test_ingest_gtfs.py`, `.gitignore`, `firebase.json`, `pubspec.yaml`, `pubspec.lock`, `lib/core/widgets/jetlag_hud/version_badge.dart`, `lib/features/gameplay/map/station_viewport_filter.dart`, `lib/features/gameplay/map/game_map_widget.dart`, `lib/features/area_packs/area_pack_picker_screen.dart`, `test/app_shell_test.dart`, `test/map_style_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`.
* **Verification / Tests Run:**
  * `py -m pytest tools/gtfs_ingest/ -v`: **9/9 passed**.
  * `npm --prefix functions test`: **6/6 Vitest tests passed**; `npm --prefix functions run build`: **`tsc` clean**.
  * `firebase deploy --only functions --force`: **`getStopDepartures(us-central1)` & `getTransitEta(us-central1)` live**.
  * `flutter analyze`: **0 issues** (`No issues found!`).
  * `flutter test`: **35/35 passed**.
  * `flutter build apk --debug` + `flutter install --debug -d 4A181FDAS002ED` + `adb shell am start`: Built and launched `v0.9.0+15` on Pixel 9 Pro XL (`4A181FDAS002ED`).
* **Pixel 9 Pro XL Verification:** Installed and launched `v0.9.0+15` via USB (`4A181FDAS002ED`).
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`.
* **Next Up / Notes for Next Session:** **Step 10** (Game Lobby, Room Codes, Pack Snapshotting & Role Assignment). Notice `functions/package-lock.json` and zero secrets/build outputs committed; all Step 9 user input verified.

### v0.8.4+14 — 2026-12-15 — Step 8 Polish v4: Uniform Green Playable Shading & Subtle Municipality Borders
* **Summary of Changes:**
  * Confirmed Metro Vancouver municipality outer rings in `regions/lower_mainland_bc` already enclose `Capilano 5`, `Mission 1`, `Burrard Inlet 3`, `Seymour Creek 2`, and the remaining reserves cleanly; the stark white patches came from Google Maps' unstyled built-in `#FFFFFF` land-parcel/reserve/landcover basemap fills combined with default `zIndex: 0`.
  * Unified Google Maps basemap geometry fills in [uncluttered_transit.json](file:///c:/Project%20Files/hide_and_seek/assets/map_styles/uncluttered_transit.json) (`all` `geometry.fill`, `landscape.natural.landcover`, `poi` `geometry.fill`, and `administrative` `geometry.fill` / `administrative.land_parcel` `visibility: "off"`) while keeping all Jet Lag water, park, landscape, and road styling intact.
  * Updated `buildAreaPackMapOverlays` in [station_viewport_filter.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/map/station_viewport_filter.dart) with **Option 1** subtle `1 px` `0.45`-alpha green municipality borders, `0.20`-alpha uniform green playable fill at `zIndex: 1`, exclusion zones at `zIndex: 2`, and transit route lines at `zIndex: 3`.
  * Added targeted unit assertions in [map_style_test.dart](file:///c:/Project%20Files/hide_and_seek/test/map_style_test.dart) and [area_pack_test.dart](file:///c:/Project%20Files/hide_and_seek/test/area_pack_test.dart), and bumped app version to `0.8.4+14` in [pubspec.yaml](file:///c:/Project%20Files/hide_and_seek/pubspec.yaml), [version_badge.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/widgets/jetlag_hud/version_badge.dart), and [app_shell_test.dart](file:///c:/Project%20Files/hide_and_seek/test/app_shell_test.dart).
* **Files Added / Modified:**
  * Modified: `assets/map_styles/uncluttered_transit.json`, `lib/features/gameplay/map/station_viewport_filter.dart`, `test/map_style_test.dart`, `test/area_pack_test.dart`, `pubspec.yaml`, `lib/core/widgets/jetlag_hud/version_badge.dart`, `test/app_shell_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`.
* **Verification / Tests Run:**
  * `flutter analyze`: **0 issues** (`No issues found!`).
  * `flutter test`: **33/33 tests passed**.
  * `flutter build apk --debug` + `flutter install --debug -d 4A181FDAS002ED` + `adb shell am start`: Built cleanly and launched `v0.8.4+14` on attached Pixel 9 Pro XL (`4A181FDAS002ED`).
* **Pixel 9 Pro XL Verification:** Installed and launched `v0.8.4+14` via USB (`4A181FDAS002ED`).
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`.
* **Next Up / Notes for Next Session:** **Step 9** (Live Future Departures via TransLink GTFS-RT & toggleable point-to-point transit ETA). Waiting on `TRANSLINK_API_KEY` and Google Routes API confirmation / `GOOGLE_ROUTES_API_KEY`.

### v0.8.3+13 — 2026-12-15 — Step 8 Polish v3: Keep First Nations Reserves Excluded for Clean Municipality Borders
* **Summary of Changes:**
  * Removed `mergedReserveBoundaries` from [config_lower_mainland.json](file:///c:/Project%20Files/hide_and_seek/tools/gtfs_ingest/config_lower_mainland.json), removed the `reserve_mapping` Overpass/merge block from [ingest_osm.py](file:///c:/Project%20Files/hide_and_seek/tools/gtfs_ingest/ingest_osm.py), and removed the 3 reserve ring-count assertions from [test_ingest_osm.py](file:///c:/Project%20Files/hide_and_seek/tools/gtfs_ingest/test_ingest_osm.py), while keeping `University Endowment Lands & UBC` merged cleanly.
  * Re-uploaded Firestore `regions/lower_mainland_bc` (**117.5 KB**) so First Nations reserves stay cleanly unshaded/excluded and neighbouring municipalities retain smooth outer polygon borders without jagged internal reserve rings.
  * Bumped app version to `0.8.3+13` in [pubspec.yaml](file:///c:/Project%20Files/hide_and_seek/pubspec.yaml), [version_badge.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/widgets/jetlag_hud/version_badge.dart), and [app_shell_test.dart](file:///c:/Project%20Files/hide_and_seek/test/app_shell_test.dart).
* **Files Added / Modified:**
  * Modified: `tools/gtfs_ingest/config_lower_mainland.json`, `tools/gtfs_ingest/ingest_osm.py`, `tools/gtfs_ingest/test_ingest_osm.py`, `pubspec.yaml`, `lib/core/widgets/jetlag_hud/version_badge.dart`, `test/app_shell_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`.
* **Verification / Tests Run:**
  * `py tools/gtfs_ingest/ingest_osm.py --config tools/gtfs_ingest/config_lower_mainland.json --upload`: **regions/lower_mainland_bc (117.5 KB)** uploaded (`21 municipalities`, `1 electoral area`, `22 neighborhoods`, `9 landmasses`, `461 POIs`).
  * `py -m pytest tools/gtfs_ingest/ -v`: **8 passed** (0 errors).
  * `flutter analyze`: **0 issues** (`No issues found!`).
  * `flutter test`: **32/32 tests passed**.
  * `flutter build apk --debug` + `flutter install --debug -d 4A181FDAS002ED` + `adb shell am start`: Built cleanly and launched `v0.8.3+13` on attached Pixel 9 Pro XL (`4A181FDAS002ED`).
* **Pixel 9 Pro XL Verification:** Installed and launched `v0.8.3+13` via USB (`4A181FDAS002ED`).
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`.
* **Next Up / Notes for Next Session:** **Step 9** (Live Future Departures via TransLink GTFS-RT & toggleable point-to-point transit ETA). Waiting on `TRANSLINK_API_KEY` and Google Routes API confirmation / `GOOGLE_ROUTES_API_KEY`.

### v0.8.2+12 — 2026-12-15 — Step 8 Polish v2: 4-Step Zoom-Proportional Dots, Mobile Tier Toggles, Reserves Merged & Mountain Icons Hidden
* **Summary of Changes:**
  * Merged 17 Metro Vancouver First Nations reserve polygons (`Capilano 5`, `Mission 1`, `Seymour Creek 2`, `Burrard Inlet 3`, `Musqueam 2/4`, `Kitsilano 6`, `Sea Island 3`, `Tsawwassen`, `Semiahmoo`, `Coquitlam 1/2`, `Katzie 1/2`, `McMillian Island 6`, `Langley 5`, `Whonnock 1`) into their neighbouring municipalities in [config_lower_mainland.json](file:///c:/Project%20Files/hide_and_seek/tools/gtfs_ingest/config_lower_mainland.json) and [ingest_osm.py](file:///c:/Project%20Files/hide_and_seek/tools/gtfs_ingest/ingest_osm.py), and re-uploaded `regions/lower_mainland_bc` (**123.0 KB**) to Firestore.
  * Hid Google's green mountain peak icons via `landscape` & `landscape.natural` `labels.icon` `visibility: "off"` rules in [uncluttered_transit.json](file:///c:/Project%20Files/hide_and_seek/assets/map_styles/uncluttered_transit.json).
  * Upgraded [map_dot_icons.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/map/map_dot_icons.dart), [station_viewport_filter.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/map/station_viewport_filter.dart), and [game_map_widget.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/map/game_map_widget.dart) with **4 cached zoom-proportional dot sizes** (`far <11.5`: 9/7 dp, `mid <13.5`: 12/10 dp, `near <15.2`: 16/13/11 dp, `street >=15.2`: 20/17/15 dp), high-contrast Steel Blue local bus dots revealing cleanly at `zoom >= 13.5`, and lifted the bottom-left status pill (`bottom: 36`) off the Google Maps watermark.
  * Added **Option 1C** live Transit Tier filter chips (`SkyTrain / SeaBus`, `RapidBus`, `WCE`, `Buses`) to Mobile Preview in [area_pack_picker_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/area_packs/area_pack_picker_screen.dart) so local buses can be toggled live on `Vancouver Only`, `Metro Vancouver`, or any pack on Pixel.
* **Files Added / Modified:**
  * `pubspec.yaml` (`0.8.2+12`), `lib/core/widgets/jetlag_hud/version_badge.dart`
  * `tools/gtfs_ingest/config_lower_mainland.json`, `ingest_osm.py`, `test_ingest_osm.py`
  * `assets/map_styles/uncluttered_transit.json`
  * `lib/features/gameplay/map/map_dot_icons.dart`, `station_viewport_filter.dart`, `game_map_widget.dart`
  * `lib/features/area_packs/curator/area_curator_screen.dart`, `lib/features/area_packs/area_pack_picker_screen.dart`
  * `test/map_style_test.dart`, `test/area_pack_test.dart`, `test/app_shell_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`
* **Tests & Device Verification:**
  * Automated: `py -m pytest tools/gtfs_ingest/ -v` passed (8/8 tests incl. merged reserve rings); `flutter analyze` passed (0 issues); `flutter test` passed (32/32 tests incl. `dotZoomBucketForZoom` + Option 1C Mobile Preview `Buses` toggle); `flutter build web` & `flutter build apk --debug` succeeded.
  * Pixel 9 Pro XL (`4A181FDAS002ED`): Installed `v0.8.2+12` via USB and launched `MainActivity`.
  * iPhone 17 Pro (TestFlight): Deferred until Milestone F (Android-first strategy).
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`
* **Next Up / Notes for Next Session:** Request **Step 9 User Inputs** (`TRANSLINK_API_KEY` + Google Routes API confirmation & `GOOGLE_ROUTES_API_KEY`) before building **Step 9: Live Future Departures (GTFS-RT) & Toggleable Point-to-Point Transit ETA**.

### v0.8.1+11 — 2026-12-14 — Step 8 Polish: UBC in UEL, 85m Bus Clustering & Option B Dot Markers
* **Summary of Changes:**
  * Folded **UBC campus** (Point Grey ring from OSM `Electoral Area A` overlapping Point Grey) into **`University Endowment Lands & UBC`** (`muni_university_endowment_lands`) in [config_lower_mainland.json](file:///c:/Project%20Files/hide_and_seek/tools/gtfs_ingest/config_lower_mainland.json) and [ingest_osm.py](file:///c:/Project%20Files/hide_and_seek/tools/gtfs_ingest/ingest_osm.py), updated [area_pack.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/models/area_pack.dart) preset matching, and re-uploaded `regions/lower_mainland_bc` to Firestore.
  * Increased directional bus stop clustering radius from `60 m` to **`85 m`** (merging offset opposite-direction intersection stops like `Mountain Hwy @ Coleman St` cleanly → **6,606** total hubs, **1.99 MB** enriched `gtfs_normalized.json` re-uploaded to Cloud Storage).
  * Replaced oversized default teardrop pins and the `250`-stop alphabetical cap with cached centered canvas circular dot icons ([map_dot_icons.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/map/map_dot_icons.dart)) and **Option B zoom-tiered viewport filtering** ([station_viewport_filter.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/map/station_viewport_filter.dart)): SkyTrain/SeaBus always shown; RapidBus visible when zoomed out on Small/bus-spine packs like North Shore Only; **100%** of local/FTN bus stops inside the visible viewport reveal cleanly at `zoom >= 14.2` (with a `'Zoom in for N bus stops'` pill when zoomed out) across both [area_curator_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/area_packs/curator/area_curator_screen.dart) and [area_pack_picker_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/area_packs/area_pack_picker_screen.dart).
* **Files Added / Modified:**
  * `pubspec.yaml` (`0.8.1+11`), `lib/core/widgets/jetlag_hud/version_badge.dart`
  * `tools/gtfs_ingest/config_lower_mainland.json`, `ingest_osm.py`, `test_ingest_gtfs.py`, `test_ingest_osm.py`
  * `lib/features/gameplay/map/map_dot_icons.dart`, `lib/features/gameplay/map/station_viewport_filter.dart`, `lib/features/gameplay/map/game_map_widget.dart`
  * `lib/core/models/area_pack.dart`, `lib/features/area_packs/curator/area_curator_screen.dart`, `lib/features/area_packs/area_pack_picker_screen.dart`
  * `test/area_pack_test.dart`, `test/app_shell_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`
* **Tests & Device Verification:**
  * Automated: `py -m pytest tools/gtfs_ingest/ -v` passed (8/8 tests incl. `85 m` duplicate check and `University Endowment Lands & UBC` enclosing UBC Exchange); `flutter analyze` passed (0 issues); `flutter test` passed (30/30 tests incl. Option B Mountain Hwy viewport reveal test); `flutter build web` & `flutter build apk --debug` succeeded.
  * Pixel 9 Pro XL (`4A181FDAS002ED`): Installed `v0.8.1+11` via USB and launched `MainActivity`.
  * iPhone 17 Pro (TestFlight): Deferred until Milestone F (Android-first strategy).
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`
* **Next Up / Notes for Next Session:** Request **Step 9 User Inputs** (`TRANSLINK_API_KEY` + Google Routes API confirmation & `GOOGLE_ROUTES_API_KEY`) before building **Step 9: Live Future Departures (GTFS-RT) & Toggleable Point-to-Point Transit ETA**.

### v0.8.0+10 — 2026-12-14 — Step 8: Web Area Pack Curator Studio, Mobile Picker & Auto-Fit Playable Bounds
* **Summary of Changes:**
  * Updated [firestore.rules](file:///c:/Project%20Files/hide_and_seek/firestore.rules) with owner-scoped `/areaPacks/{packId}` rules and deployed to `hide-and-seek-van`.
  * Built [geo_polygon_utils.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/utils/geo_polygon_utils.dart) (`pointInRing`, `isPointPlayable`, `computeBoundsForRings`, `estimateRingsAreaSqKm`, `GameScale` + `suggestGameScale`), [area_pack.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/models/area_pack.dart) (`AreaPack`, `ExclusionZone`, `CustomStation`, and the 3 starter templates **`North Shore Only`**, **`Vancouver Only`**, **`Metro Vancouver`**), and [area_pack_repository.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/area_packs/area_pack_repository.dart).
  * Upgraded [game_map_widget.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/map/game_map_widget.dart) to support **auto-fitting `initialBounds`** (`CameraUpdate.newLatLngBounds` on load, update & Recenter button) plus interactive `extraPolygons`, `extraMarkers`, `extraPolylines`, and `onTap`.
  * Built the split-pane Web Area Pack Curator Studio ([area_curator_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/area_packs/curator/area_curator_screen.dart), [municipality_selector.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/area_packs/curator/municipality_selector.dart), [border_drawer.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/area_packs/curator/border_drawer.dart), [station_filter_panel.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/area_packs/curator/station_filter_panel.dart), [poi_editor_panel.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/area_packs/curator/poi_editor_panel.dart)) and shared/mobile browser + map preview ([area_pack_picker_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/area_packs/area_pack_picker_screen.dart)).
  * Wired `/play/area-packs`, `/play/area-packs/preview`, and `/curator/areas/edit` in [router.dart](file:///c:/Project%20Files/hide_and_seek/lib/app/router.dart), [mobile_shell_screens.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/home/mobile_shell_screens.dart), and [web_curator_shell_screens.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/area_packs/curator/web_curator_shell_screens.dart).
* **Files Added / Modified:**
  * `pubspec.yaml` (`0.8.0+10`), `lib/core/widgets/jetlag_hud/version_badge.dart`, `firestore.rules`
  * `lib/core/utils/geo_polygon_utils.dart`, `lib/core/models/area_pack.dart`, `lib/features/area_packs/area_pack_repository.dart`
  * `lib/features/gameplay/map/game_map_widget.dart`, `lib/features/area_packs/area_pack_picker_screen.dart`
  * `lib/features/area_packs/curator/area_curator_screen.dart`, `municipality_selector.dart`, `border_drawer.dart`, `station_filter_panel.dart`, `poi_editor_panel.dart`
  * `lib/app/router.dart`, `lib/features/home/mobile_shell_screens.dart`, `lib/features/area_packs/curator/web_curator_shell_screens.dart`
  * `test/area_pack_test.dart`, `test/app_shell_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`
* **Tests & Device Verification:**
  * Automated: `firebase deploy --only firestore:rules` succeeded; `flutter analyze` passed (0 issues); `flutter test` passed (29/29 tests incl. geo utils, 3 starter packs, `AreaCuratorScreen` bounds/POI editing/save, and `AreaPackPickerScreen` clone); `flutter build web` & `flutter build apk --debug` succeeded.
  * Pixel 9 Pro XL (`4A181FDAS002ED`): Installed `v0.8.0+10` via USB and launched `MainActivity`.
  * iPhone 17 Pro (TestFlight): Deferred until Milestone F (Android-first strategy).
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`
* **Next Up / Notes for Next Session:** Request **Step 9 User Inputs** (`TRANSLINK_API_KEY` + Google Routes API confirmation & `GOOGLE_ROUTES_API_KEY`) before building **Step 9: Live Future Departures (GTFS-RT) & Toggleable Point-to-Point Transit ETA**.

### v0.7.0+9 — 2026-12-14 — Step 7: OSM Municipalities, Landmasses, Elevation DEM & POIs
* **Summary of Changes:**
  * Updated [firestore.rules](file:///c:/Project%20Files/hide_and_seek/firestore.rules) with authenticated read-only access on `/regions/{regionId}` and deployed to `hide-and-seek-van`.
  * Built [dem_lookup.py](file:///c:/Project%20Files/hide_and_seek/tools/gtfs_ingest/dem_lookup.py) (batched Open-Meteo Elevation API + local disk cache + bilinear `12×16` grid interpolation) and [ingest_osm.py](file:///c:/Project%20Files/hide_and_seek/tools/gtfs_ingest/ingest_osm.py) + portable `"osm"` config in [config_lower_mainland.json](file:///c:/Project%20Files/hide_and_seek/tools/gtfs_ingest/config_lower_mainland.json).
  * Ingested and uploaded `regions/lower_mainland_bc` to Cloud Firestore (**117.5 KB** — strictly under `900 KB`): **21** official Metro Vancouver municipalities + UEL electoral area, **22** City of Vancouver neighborhoods, **9** landmasses (`Lulu Island`, `Sea Island`, `Annacis Island`, `Barnston Island`, `Bowen Island`, `Westham Island`, `Iona Island`, `Mitchell Island`, `Mainland`), **461** deduplicated POIs across all categories (incl. YVR, YXX, Vancouver Aquarium, Playland/PNE, consulates, parks, peaks, lakes, coastline anchors), and enriched all **7,400** `gtfs_normalized.json` hubs with `elevationM` (**2.21 MB**, re-uploaded to Cloud Storage).
  * Created Flutter models [poi_item.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/models/poi_item.dart) and [region_data.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/models/region_data.dart), added `elevationM` to [transit_data.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/models/transit_data.dart), created [region_repository.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/area_packs/region_repository.dart), and surfaced the live Firestore region seed summary on [mobile_shell_screens.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/home/mobile_shell_screens.dart) and [web_curator_shell_screens.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/area_packs/curator/web_curator_shell_screens.dart).
* **Files Added / Modified:**
  * `pubspec.yaml` (`0.7.0+9`), `lib/core/widgets/jetlag_hud/version_badge.dart`, `firestore.rules`
  * `tools/gtfs_ingest/config_lower_mainland.json`, `tools/gtfs_ingest/dem_lookup.py`, `tools/gtfs_ingest/ingest_osm.py`, `tools/gtfs_ingest/test_ingest_osm.py`
  * `lib/core/models/poi_item.dart`, `lib/core/models/region_data.dart`, `lib/core/models/transit_data.dart`, `lib/features/area_packs/region_repository.dart`
  * `lib/features/home/mobile_shell_screens.dart`, `lib/features/area_packs/curator/web_curator_shell_screens.dart`
  * `test/region_data_test.dart`, `test/app_shell_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`
* **Tests & Device Verification:**
  * Automated: `firebase deploy --only firestore:rules` succeeded; `py -m pytest tools/gtfs_ingest/ -v` passed (8/8 tests incl. live Lower Mainland municipalities, neighborhoods, landmasses, YVR/YXX/Aquarium/Playland POIs, DEM grid, and `< 900 KB` check); `flutter analyze` passed (0 issues); `flutter test` passed (25/25 tests); `flutter build web` & `flutter build apk --debug` succeeded.
  * Pixel 9 Pro XL (`4A181FDAS002ED`): Installed `v0.7.0+9` via USB and launched `MainActivity`.
  * iPhone 17 Pro (TestFlight): Deferred until Milestone F (Android-first strategy).
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`
* **Next Up / Notes for Next Session:** Request **Step 8 User Input** (first 2–3 Metro Vancouver Area Packs to build & validate) before building **Step 8: Web Area Pack Curator Studio**.

### v0.6.0+8 — 2026-12-14 — Step 6: TransLink GTFS Static Ingestion & Hub Clustering
* **Summary of Changes:**
  * Updated [storage.rules](file:///c:/Project%20Files/hide_and_seek/storage.rules) (authenticated reads on `/regions/**`, Admin-only writes; authenticated reads/writes on `/games/**`) and deployed to `hide-and-seek-van`.
  * Built Python GTFS ingestion pipeline ([ingest_gtfs.py](file:///c:/Project%20Files/hide_and_seek/tools/gtfs_ingest/ingest_gtfs.py) + [config_lower_mainland.json](file:///c:/Project%20Files/hide_and_seek/tools/gtfs_ingest/config_lower_mainland.json) + [requirements.txt](file:///c:/Project%20Files/hide_and_seek/tools/gtfs_ingest/requirements.txt)): downloads TransLink `google_transit.zip`, excludes HandyDART (`715`/`HD`), classifies routes into `rail_ferry` (SkyTrain + SeaBus), `rapidbus` (`R1`–`R6` + `099`→`99`), `wce` (`peakOnly: true`), and `ftn_bus`, attaches nearby `@ Bay` stops to parent stations, clusters opposite-direction bus stops within `60 m` into single logical hubs with `nameLength`, simplifies `rail_ferry`/`rapidbus`/`wce` polylines, sets Storage CORS, and uploads `regions/lower_mainland_bc/gtfs_normalized.json` (2.08 MB — 7,400 hubs incl. 55 `rail_ferry`, 163 `rapidbus`, 8 `wce`, 7,174 `ftn_bus`; 237 routes).
  * Created [transit_data.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/models/transit_data.dart) and [gtfs_repository.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/map/gtfs_repository.dart) to load `gtfs_normalized.json` from Cloud Storage, and added an optional **`SKYTRAIN + SEABUS`** overlay toggle pill (plus TransLink attribution badge) on [game_map_widget.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/map/game_map_widget.dart).
  * Recorded **Auto-Fit Playable Area** (`CameraUpdate.newLatLngBounds` centered at closest zoom framing the active Area Pack on load & recenter) in [IMPLEMENTATION_PLAN.md](file:///c:/Project%20Files/hide_and_seek/IMPLEMENTATION_PLAN.md) Steps 8 & 10.
* **Files Added / Modified:**
  * `pubspec.yaml` (`0.6.0+8`), `lib/core/widgets/jetlag_hud/version_badge.dart`, `.gitignore`, `storage.rules`
  * `tools/gtfs_ingest/ingest_gtfs.py`, `tools/gtfs_ingest/config_lower_mainland.json`, `tools/gtfs_ingest/requirements.txt`, `tools/gtfs_ingest/test_ingest_gtfs.py`
  * `lib/core/models/transit_data.dart`, `lib/features/gameplay/map/gtfs_repository.dart`, `lib/features/gameplay/map/game_map_widget.dart`
  * `test/transit_data_test.dart`, `test/app_shell_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`
* **Tests & Device Verification:**
  * Automated: `firebase deploy --only storage` succeeded; `py -m pytest tools/gtfs_ingest/test_ingest_gtfs.py -v` passed (3/3 tests incl. live Lower Mainland dataset assertions); `flutter analyze` passed (0 issues); `flutter test` passed (23/23 tests incl. `transit_data_test.dart`); `flutter build web` & `flutter build apk --debug` succeeded.
  * Pixel 9 Pro XL (`4A181FDAS002ED`): Installed `v0.6.0+8` via USB and launched `MainActivity`.
  * iPhone 17 Pro (TestFlight): Deferred until Milestone F (Android-first strategy).
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`
* **Next Up / Notes for Next Session:** Begin **Step 7: Municipality Polygons, Landmasses, Elevation DEM & Auto-Seeded POIs** (no user input gate).

### v0.5.0+7 — 2026-12-14 — Step 5: Google Maps Integration & Uncluttered Custom Map Style
* **Summary of Changes:**
  * Configured secret-safe Google Maps API keys for Android (gitignored [local.properties](file:///c:/Project%20Files/hide_and_seek/android/local.properties) read via [build.gradle.kts](file:///c:/Project%20Files/hide_and_seek/android/app/build.gradle.kts) `manifestPlaceholders["GOOGLE_MAPS_API_KEY"]` into [AndroidManifest.xml](file:///c:/Project%20Files/hide_and_seek/android/app/src/main/AndroidManifest.xml)) and Web (gitignored `web/maps_config.local.js` loaded by [index.html](file:///c:/Project%20Files/hide_and_seek/web/index.html), plus safe tracked [maps_config.example.js](file:///c:/Project%20Files/hide_and_seek/web/maps_config.example.js)). Updated [.gitignore](file:///c:/Project%20Files/hide_and_seek/.gitignore).
  * Created Jet Lag uncluttered cartographic style JSON [uncluttered_transit.json](file:///c:/Project%20Files/hide_and_seek/assets/map_styles/uncluttered_transit.json) matching `Maps.png` / `Seeker Map.png` (`#9EC6DC` water, `#F5F7F8` land, `#D9C9A3` roads, hidden Google POI icons across business/attraction/medical/school/government/worship/sports).
  * Built reusable [game_map_widget.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/gameplay/map/game_map_widget.dart) centered on Metro Vancouver (`49.2827, -123.1207`, zoom `11.8`), strictly disabling Street View / external Maps toolbar / 3D buildings / indoor view / traffic, adding Jet Lag status & ETA placeholder pills, a recenter button, and `gameMapSurfaceBuilderProvider` for hermetic widget tests.
  * Wired live `GameMapWidget` into Mobile Tab 2 (`Live Map`) in [mobile_shell_screens.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/home/mobile_shell_screens.dart) and Web Curator Area Packs preview in [web_curator_shell_screens.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/area_packs/curator/web_curator_shell_screens.dart).
* **Files Added / Modified:**
  * `pubspec.yaml` (`0.5.0+7`, `google_maps_flutter: ^2.10.1`), `lib/core/widgets/jetlag_hud/version_badge.dart`
  * `.gitignore`, `android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`, `web/index.html`, `web/maps_config.example.js` (plus gitignored `android/local.properties` & `web/maps_config.local.js`)
  * `assets/map_styles/uncluttered_transit.json`, `lib/features/gameplay/map/game_map_widget.dart`
  * `lib/features/home/mobile_shell_screens.dart`, `lib/features/area_packs/curator/web_curator_shell_screens.dart`
  * `test/map_style_test.dart`, `test/app_shell_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`
* **Tests & Device Verification:**
  * Automated: `flutter analyze` passed (0 issues); `flutter test` passed (21/21 tests incl. `map_style_test.dart` color/POI checks and `GameMapWidget` config); `flutter build web` & `flutter build apk --debug` succeeded.
  * Pixel 9 Pro XL (`4A181FDAS002ED`): Installed `v0.5.0+7` via USB and launched `MainActivity`.
  * iPhone 17 Pro (TestFlight): Deferred until Milestone F (Android-first strategy; iOS Maps key optional until Codemagic).
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`
* **Next Up / Notes for Next Session:** Request **Step 6 User Inputs** (confirm TransLink GTFS Static terms agreement + Firebase Admin / Cloud Storage upload credentials) before building **Step 6: TransLink GTFS Static Ingestion Pipeline**.

### v0.4.0+6 — 2026-12-14 — Step 4: Custom Card Pack Builder & Firestore Persistence
* **Summary of Changes:**
  * Updated [firestore.rules](file:///c:/Project%20Files/hide_and_seek/firestore.rules) with owner-scoped `/cardPacks/{packId}` read/create/update/delete rules and deployed to `hide-and-seek-van`.
  * Implemented `CardPack`, `CardPackEntry` (auto-tagging 8 money-spending curses), `CardRulesConfig` (`Move`, `Time Trap`, `Nothing`), and `DeckBalanceBreakdown` (`50% / 25% / 25%` guideline) in [card_pack.dart](file:///c:/Project%20Files/hide_and_seek/lib/core/models/card_pack.dart).
  * Built `FirestoreCardPackRepository` & Riverpod providers ([card_pack_repository.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/card_packs/card_pack_repository.dart)), [card_pack_list_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/card_packs/card_pack_list_screen.dart) (`Standard Base Game (100)` & `Base + Expansion 1 (180)` templates, live `DeckBalanceBar`, Edit/Duplicate/Delete), and [card_pack_editor_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/card_packs/card_pack_editor_screen.dart) (set toggles, `Hide Money Curses`, quantity steppers, inline edit & `Add Custom Card` modal with live `Hand.png` card-face preview, and rule-defaults editor).
  * Wired routes `/play/card-packs`, `/play/card-packs/edit`, `/curator/cards`, and `/curator/cards/edit` in [router.dart](file:///c:/Project%20Files/hide_and_seek/lib/app/router.dart), [mobile_shell_screens.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/home/mobile_shell_screens.dart), and [web_curator_shell_screens.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/area_packs/curator/web_curator_shell_screens.dart).
* **Files Added / Modified:**
  * `pubspec.yaml` (`0.4.0+6`), `lib/core/widgets/jetlag_hud/version_badge.dart`, `firestore.rules`
  * `lib/core/models/card_pack.dart`, `lib/features/card_packs/card_pack_repository.dart`, `lib/features/card_packs/card_pack_list_screen.dart`, `lib/features/card_packs/card_pack_editor_screen.dart`
  * `lib/app/router.dart`, `lib/features/home/mobile_shell_screens.dart`, `lib/features/area_packs/curator/web_curator_shell_screens.dart`
  * `test/card_pack_test.dart`, `test/app_shell_test.dart`, `test/auth_flow_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`
* **Tests & Device Verification:**
  * Automated: `firebase deploy --only firestore:rules` succeeded; `flutter analyze` passed (0 issues); `flutter test` passed (18/18 tests incl. `CardPack` JSON round-trip, money-curse toggle, and full Builder UI create/edit/custom-card/save/duplicate/delete flow); `flutter build web` & `flutter build apk --debug` succeeded.
  * Pixel 9 Pro XL (`4A181FDAS002ED`): Installed `v0.4.0+6` via USB and launched `MainActivity`.
  * iPhone 17 Pro (TestFlight): Deferred until Milestone F (Android-first strategy).
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`
* **Next Up / Notes for Next Session:** Request **Step 5 User Inputs** (platform-restricted Google Maps API Keys for Android + Web + optional iOS, and billing alerts confirmation) before building **Step 5: Google Maps Integration & Uncluttered Custom Map Style**.

### v0.3.2+5 — 2026-12-14 — Step 3 Polish v2: Option A Tile Labels & Scrollable Detailed View Toggle
* **Summary of Changes:**
  * Added crisp 2-line question labels directly underneath Option A's question square tiles (`Matching`, `Measuring`, `Thermometer`, `Tentacles`, `Photos`, and Search results), while keeping Radar squares text-only (`500 m`..`????`) and Web 5-column broadcast tray clean.
  * Added a 1-tap toggle button in the Question Menu utility bar switching between the sleek **Option A Grid** (default) and the **Scrollable Detailed View** (all 6 categories stacked with full prompt previews, category filter chips, time limits, and scale availability notes).
* **Files Added / Modified:**
  * `pubspec.yaml` (`0.3.2+5`), `lib/core/widgets/jetlag_hud/version_badge.dart`
  * `lib/features/reference/reference_browser_screen.dart` (`_QuestionSquareTile` labels + `_DetailedScrollQuestionsView` + utility toggle)
  * `test/app_shell_test.dart`, `test/game_catalog_test.dart`
  * `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`
* **Tests & Device Verification:**
  * Automated: `flutter analyze` passed (0 issues); `flutter test` passed (15/15 tests verifying labeled Option A tiles, Scrollable Detailed View toggle & `ALL (80)` chip, Tap-to-Preview modal, hand-only Deck tab, and 5-column Web Question Menu); `flutter build web` & `flutter build apk --debug` succeeded.
  * Pixel 9 Pro XL (`4A181FDAS002ED`): Installed `v0.3.2+5` via USB and launched `MainActivity`.
  * iPhone 17 Pro (TestFlight): Deferred until Milestone F (Android-first strategy).
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`
* **Next Up / Notes for Next Session:** Ready for **Step 4** (Custom Card Pack Builder & Firestore Persistence).

### v0.3.1+4 — 2026-12-14 — Step 3 Polish: Question Overview Layout, Dedicated SVGs & Hand-Only Deck Tab
* **Summary of Changes:**
  * Confirmed hybrid architecture (keep both Cloud Firestore and Realtime Database).
  * Overhauled `tools/seed_gen/generate_seed_data.py` to generate **49 dedicated pure-white Jet Lag question SVGs** (zero `<text>` tags) matching [Question Overview.png](file:///c:/Project%20Files/hide_and_seek/Reference%20Images/Question%20Overview.png): curled octopus tentacle with suction cups, 4-way arrows for Measuring, Zoo paw, Aquarium fishbowl, Ferris wheel, Golf flag, Film reel, Greek temple museum, Open book, Hospital `+`, Consulate tiles, Admin 1–4 shapes, airport tower+jet, bullet train, palm island, snowy peaks, and dedicated 18 Photo pictograms.
  * Redesigned `QuestionsReferenceView` ([reference_browser_screen.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/reference/reference_browser_screen.dart)) with **Option A** on Mobile (`6`-category icon dock, dynamic category-colored `JetLagBannerHeader`, zero-scroll `5×4` / `4×3` / `4×2` swipeable `PageView` grids, collapsible search, text-only orange Radar tiles ending in `????`, embedded distance captions in Thermometer/Tentacles, bottom-right pin badge on Measuring tiles, and **Tap-to-Preview** bottom bar + `DETAILS` modal) and the **5-column broadcast tray** on wide Web (`>= 960 px`).
  * Restored the live Mobile `Deck` tab ([mobile_shell_screens.dart](file:///c:/Project%20Files/hide_and_seek/lib/features/home/mobile_shell_screens.dart)) to the **6-slot Hider Hand + Face-Down Deck** view so upcoming deck cards stay hidden during live gameplay, while keeping the full 180-card catalog accessible between games via `/play/reference?tab=cards` ([router.dart](file:///c:/Project%20Files/hide_and_seek/lib/app/router.dart)).
* **Files Added / Modified:**
  * `pubspec.yaml` (`0.3.1+4`), `lib/core/widgets/jetlag_hud/version_badge.dart`, `lib/core/widgets/jetlag_hud/placeholder_card.dart`
  * `tools/seed_gen/generate_seed_data.py`, `assets/seed/base_questions.json`, `assets/icons/questions/*.svg` (49 files)
  * `lib/features/reference/reference_browser_screen.dart`, `lib/features/home/mobile_shell_screens.dart`, `lib/app/router.dart`
  * `test/app_shell_test.dart`, `test/game_catalog_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`
* **Tests & Device Verification:**
  * Automated: `py tools/seed_gen/generate_seed_data.py` verified 80 (+1 opt) questions & 49 SVGs; `flutter analyze` passed (0 issues); `flutter test` passed (15/15 tests covering Option A category switching, Tap-to-Preview Coastline flow, hand-only Deck tab, and 5-column Web Question Menu); `flutter build web` & `flutter build apk --debug` succeeded.
  * Pixel 9 Pro XL (`4A181FDAS002ED`): Installed `v0.3.1+4` via USB and launched `MainActivity`.
  * iPhone 17 Pro (TestFlight): Deferred until Milestone F (Android-first strategy).
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`
* **Next Up / Notes for Next Session:** Ready for **Step 4** (Custom Card Pack Builder & Firestore Persistence).

### v0.3.0+3 — 2026-12-14 — Step 3: Static Game Data — All 80 Questions & 180 Cards
* **Summary of Changes:**
  * Deployed `database.rules.json` to `hide-and-seek-van-default-rtdb`, added `databaseURL` (`https://hide-and-seek-van-default-rtdb.firebaseio.com`) to `lib/firebase_options.dart`, and refreshed gitignored `android/app/google-services.json` (`oauth_client` count 2 + `firebase_url`).
  * Created `tools/seed_gen/generate_seed_data.py` parsing `JET_LAG_HIDE_AND_SEEK_REFERENCE.md` into `assets/seed/base_questions.json` (all 80 official questions + 1 optional Measuring 4th Admin question with official Metric whole-number cutoffs), `assets/seed/base_and_exp1_cards.json` (94 unique cards / 180 copies: 67 Time Bonuses, 39 Power-Ups, 74 Curses + full *Okaihau Express* lyrics), 19 question white-glyph SVGs, and 12 Midnight Navy hexagonal card SVGs.
  * Implemented `QuestionDef` & `resolveScaledAndUnitText` (`lib/core/models/question_def.dart`), `CardDef` (`lib/core/models/card_def.dart`), `GameCatalog` / `ReferenceRepository` (`lib/features/reference/reference_repository.dart`), and the responsive `ReferenceBrowserScreen` / `QuestionsReferenceView` / `CardsReferenceView` / `RulesMatrixView` (`lib/features/reference/reference_browser_screen.dart`).
  * Wired live reference tabs into Mobile (`Questions`, `Deck`, and `/play/reference` from Home) and Web (`Reference` rail route `/curator/reference`).
* **Files Added / Modified:**
  * `pubspec.yaml` (`0.3.0+3`), `lib/core/widgets/jetlag_hud/version_badge.dart`, `lib/firebase_options.dart`
  * `tools/seed_gen/generate_seed_data.py`, `assets/seed/base_questions.json`, `assets/seed/base_and_exp1_cards.json`, `assets/icons/questions/*.svg` (19), `assets/icons/cards/*.svg` (12)
  * `lib/core/models/question_def.dart`, `lib/core/models/card_def.dart`, `lib/features/reference/reference_repository.dart`, `lib/features/reference/reference_browser_screen.dart`
  * `lib/core/widgets/jetlag_hud/placeholder_card.dart`, `lib/app/router.dart`, `lib/features/home/mobile_shell_screens.dart`, `lib/features/area_packs/curator/web_curator_shell_screens.dart`
  * `test/app_shell_test.dart`, `test/game_catalog_test.dart`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`
* **Tests & Device Verification:**
  * Automated: `py tools/seed_gen/generate_seed_data.py` passed all count & icon assertions; `flutter analyze` passed (0 issues); `flutter test` passed (15/15 tests including dynamic `S/M/L` & `Metric/Imperial` formatting, *Okaihau Express* lyrics search, *Coastline* modal, and wide `1280×800` 6-column Web Menu); `flutter build web` and `flutter build apk --debug` succeeded.
  * Pixel 9 Pro XL (`4A181FDAS002ED`): Installed `v0.3.0+3` via USB and launched `MainActivity`.
  * iPhone 17 Pro (TestFlight): Deferred until Milestone F (Android-first strategy).
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`
* **Next Up / Notes for Next Session:** Proceed to **Step 4** (Custom Card Pack Builder & Firestore Persistence — no new user inputs needed).

### v0.2.0+2 — 2026-12-14 — Step 2: Firebase Setup, Local Emulators & Required Sign-In
* **Summary of Changes:**
  * Configured Firebase project `hide-and-seek-van` via FlutterFire (`android`, `ios`, `web`) with `com.paulmonkey.hideandseek`, registered local Android debug `SHA-1` & `SHA-256` fingerprints via Firebase CLI, and refreshed `android/app/google-services.json` (`oauth_client` verified).
  * Created `.firebaserc`, `firebase.json` (emulator ports `9099/8080/9000/9199/4000`), `firestore.rules` (deployed to `hide-and-seek-van`), `database.rules.json`, and `storage.rules` requiring `request.auth != null`.
  * Implemented `UserProfile` & `CareerStats` (`lib/core/models/user_profile.dart`), Firebase bootstrap with `--dart-define=USE_FIREBASE_EMULATOR=true` (`lib/features/auth/firebase_bootstrap.dart`), `AuthRepository` / `AuthController` (`lib/features/auth/auth_provider.dart`), Jet Lag styled `AuthScreen` (`lib/features/auth/auth_screen.dart`), mandatory `GoRouter` auth redirects, live Mobile Home profile/career stats (`0`) card + Sign Out, and Web Curator signed-in header + Sign Out.
  * Updated `IMPLEMENTATION_PLAN.md` and `GEMINI.md` to codify the **Android-First Strategy** (build & test on Pixel 9 Pro XL / Android Emulator + Chrome Web first; defer Codemagic & iPhone 17 Pro TestFlight to Milestone F once Android is largely functional).
* **Files Added / Modified:**
  * `pubspec.yaml` (`0.2.0+2`), `.firebaserc`, `firebase.json`, `firestore.rules`, `database.rules.json`, `storage.rules`, `android/app/build.gradle.kts`, `android/settings.gradle.kts`
  * `lib/firebase_options.dart`, `lib/main.dart`, `lib/app/platform_guards.dart`, `lib/app/router.dart`, `lib/core/models/user_profile.dart`, `lib/core/widgets/jetlag_hud/version_badge.dart`
  * `lib/features/auth/firebase_bootstrap.dart`, `lib/features/auth/auth_provider.dart`, `lib/features/auth/auth_screen.dart`
  * `lib/features/home/mobile_shell_screens.dart`, `lib/features/area_packs/curator/web_curator_shell_screens.dart`
  * `test/app_shell_test.dart`, `test/auth_flow_test.dart`
  * `GEMINI.md`, `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`
* **Tests & Device Verification:**
  * Automated: `flutter analyze` passed (0 issues); `flutter test` passed (10/10 tests covering `PlatformGuards` auth/web redirects, `UserProfile`/`CareerStats`, mobile & web sign-in/sign-out flows, and Apple Sign-In UI); `flutter build web` and `flutter build apk --debug` succeeded; `firestore.rules` deployed cleanly.
  * Pixel 9 Pro XL (`4A181FDAS002ED`): Debug APK (`v0.2.0+2`) built (`build/app/outputs/flutter-apk/app-debug.apk`); device was disconnected/offline via ADB during Step 2 wrap-up, ready to push with `flutter install --debug` once connected.
  * iPhone 17 Pro (TestFlight): Deferred until Milestone F per user's Android-first instruction.
* **GitHub Backup:** `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek`
* **Next Up / Notes for Next Session:** Plug in Pixel 9 Pro XL to install & smoke-test `v0.2.0+2` live Google Sign-In against `hide-and-seek-van`; initialize RTDB in Firebase Console before Step 9/12; then proceed to **Step 3** (Static Game Data — All 80 Questions & 180 Cards).

### v0.1.0+1 — 2026-12-14 — Step 1: Project Scaffolding & Visual App Shell
* **Summary of Changes:**
  * Scaffolded Flutter project (`android`, `ios`, `web`) with explicit Bundle/App ID `com.paulmonkey.hideandseek` and Apple Team ID `PGGZ473ZY3`, display name `Hide + Seek`, `.gitignore` secret exclusions, and `codemagic.yaml` skeleton.
  * Implemented Jet Lag visual design tokens (`lib/app/design_tokens.dart`), broadcast light theme (`lib/app/theme.dart`), `HIDE+SEEK` wordmark (`hide_seek_wordmark.dart`), live `VersionBadge` (`version_badge.dart` via `package_info_plus`), and print-grain texture (`assets/textures/print_grain.png`).
  * Built Mobile 5-tab navigation shell (`Home`, `Live Map`, `Questions`, `Deck`, `History`) and Web Curator 3-route shell (`Area Packs`, `Card Packs`, `Replays & Stats`) with `PlatformGuards` blocking `/play/*` routes on Web.
* **Files Added / Modified:**
  * `pubspec.yaml` (`0.1.0+1`), `.gitignore`, `codemagic.yaml`, `android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`, `ios/Runner.xcodeproj/project.pbxproj`, `ios/Runner/Info.plist`, `web/index.html`, `assets/textures/print_grain.png`
  * `lib/main.dart`, `lib/app/design_tokens.dart`, `lib/app/theme.dart`, `lib/app/platform_guards.dart`, `lib/app/router.dart`
  * `lib/core/widgets/jetlag_hud/hide_seek_wordmark.dart`, `version_badge.dart`, `placeholder_card.dart`
  * `lib/features/home/mobile_shell_screens.dart`, `lib/features/area_packs/curator/web_curator_shell_screens.dart`
  * `test/app_shell_test.dart`
  * `IMPLEMENTATION_PLAN.md`, `PROJECT_LOG.md`
* **Tests & Device Verification:**
  * Automated: `flutter analyze` passed (0 issues); `flutter test` passed (4/4 tests, including Pixel-sized `412×915` viewport overflow verification); `flutter build web` succeeded (`build/web`).
  * Pixel 9 Pro XL (`4A181FDAS002ED`): Built debug APK, installed `v0.1.0+1` via USB, and launched `com.paulmonkey.hideandseek`.
  * iPhone 17 Pro (TestFlight): Deferred to Step 2 per user instruction.
* **GitHub Backup:** `main` @ `2d74fca` (pushed to `https://github.com/PaulMonkey66/hide_and_seek`)
* **Next Up / Notes for Next Session:** Attach GitHub remote URL and push Step 1; then collect Step 2 User Inputs (Firebase Project ID, Android SHA-1/SHA-256, Apple Sign-In key/Services ID, Codemagic App Store Connect API key).

### v0.0.0+0 — 2026-12-14 — Planning, Game Reference & Visual System Complete
* **Summary of Changes:**
  * Compiled complete **Base Game + Expansion Pack Vol. 1** rules, all **80 questions**, all **180 cards**, all **74 curses**, and *Okaihau Express* lyrics into [JET_LAG_HIDE_AND_SEEK_REFERENCE.md](file:///c:/Project%20Files/hide_and_seek/JET_LAG_HIDE_AND_SEEK_REFERENCE.md) using official Metric Edition whole-number cutoffs.
  * Authored the 22-step blueprint [IMPLEMENTATION_PLAN.md](file:///c:/Project%20Files/hide_and_seek/IMPLEMENTATION_PLAN.md) covering Flutter mobile (iOS TestFlight / Pixel 9 Pro XL) + Web Curator Studio, Google Maps uncluttered style, TransLink GTFS/GTFS-RT future departures, toggleable Google Routes ETA, Firebase Blaze architecture, Option A Auto-Send Reaction Window, and 9 visual reference screenshots in [Reference Images/](file:///c:/Project%20Files/hide_and_seek/Reference%20Images).
  * Created [PROJECT_LOG.md](file:///c:/Project%20Files/hide_and_seek/PROJECT_LOG.md) and [GEMINI.md](file:///c:/Project%20Files/hide_and_seek/GEMINI.md) so persistent workspace rules (version bumps, Pixel USB pushes, running documentation, and cold-start handoffs) load automatically in every future session.
* **Files Added / Modified:**
  * `GEMINI.md`
  * `JET_LAG_HIDE_AND_SEEK_REFERENCE.md`
  * `IMPLEMENTATION_PLAN.md`
  * `PROJECT_LOG.md`
  * `Reference Images/*.png` (9 screenshots)
* **Tests & Device Verification:**
  * Automated: Plan and reference completeness scripts passed (0 missing tokens/steps/curses).
  * Pixel 9 Pro XL: Pre-build (starts at Step 1).
  * iPhone 17 Pro (TestFlight): Pre-build (first checkpoint at Step 2).
* **GitHub Backup:** Pending Step 1 repository setup.
* **Next Up / Notes for Next Session:** Awaiting user confirmation to begin **Step 1** and user inputs (GitHub repo URL, Bundle/App ID, Apple Team ID, Pixel USB connection).
