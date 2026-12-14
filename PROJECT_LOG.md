# Jet Lag: Hide + Seek (Lower Mainland Edition) — Running Project Log & Handoff

> **Permanent Running Changelog & Cold-Start Status File**
> Updated after **every code change** alongside a `pubspec.yaml` version bump (`+BUILD`), direct install onto the attached **Pixel 9 Pro XL**, and **GitHub** backup push.

---

## Current Project Snapshot

| Field | Current Value |
| :--- | :--- |
| **Current App Version** | `0.1.0+1` |
| **Last Completed Step** | **Step 1:** Project Scaffolding & Visual App Shell |
| **Next Step to Build** | **Step 2:** Firebase Setup, Local Emulators & Required Sign-In |
| **Last Installed on Pixel 9 Pro XL** | `v0.1.0+1` (`com.paulmonkey.hideandseek`) installed & launched via USB (`4A181FDAS002ED`) |
| **Last Uploaded to TestFlight (iPhone 17 Pro)** | Not yet built (first checkpoint at Step 2) |
| **Last GitHub Commit** | `main` pushed to `https://github.com/PaulMonkey66/hide_and_seek` (Step 1 code @ `2d74fca`) |
| **Open Blockers / Pending User Inputs** | Step 2 Firebase Project ID (Blaze), Auth providers (Google + Apple), and Codemagic timing |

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
