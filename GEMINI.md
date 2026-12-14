---
description: Persistent project identity, cold-start handoff routine, version-bump policy, Pixel 9 Pro XL push workflow, and Codemagic/GitHub rules for Jet Lag Hide + Seek.
---

# Jet Lag: Hide + Seek (Lower Mainland Edition) — Workspace Rules

## 1. Project Identity & Locked-In Architecture
* **App:** *Jet Lag: The Game — Hide + Seek* (Lower Mainland / Metro Vancouver launch; portable to future cities).
* **Stack:** Single **Flutter** codebase (`Riverpod + GoRouter`) — **iOS & Android** for live gameplay, **Flutter Web** for Curator Studio & Replay/Stats only (block live play routes on Web).
* **Backend & Maps:** **Firebase Blaze** (Auth with Apple + Google Sign-In required, Firestore, RTDB for GPS/presence/transit cache, TypeScript Cloud Functions with `@turf/turf`, Cloud Storage, FCM) + **Google Maps SDK** (uncluttered style, Street View disabled).
* **Transit & Rules:** **TransLink GTFS Static + GTFS-RT** (live **future departures only** — never fetch or show past departures) + toggleable **Google Routes API** point-to-point ETA. Transit-only (`1 Hider vs. 1–3 Seekers`), **Official Metric Edition whole-number cutoffs** (`500 m / 1 km` zones; `1 / 5 / 15 / 75 km` Thermometer; `500 m–160 km` Radar; `2 / 25 km` Tentacles), and **Option A Auto-Send Reaction Window** (`45s` grace countdown with `Send Now` / `Hold 4:55` / `Veto` / `Randomize` / `Drained Brain` / `Lie`).
* **Authoritative Docs:**
  * Rules, 80 Questions, 180 Cards, 74 Curses: `JET_LAG_HIDE_AND_SEEK_REFERENCE.md`
  * 22-Step Plan & Progress Tracker: `IMPLEMENTATION_PLAN.md`
  * Running Changelog & Latest State: `PROJECT_LOG.md`
  * Visual Aesthetic References: `Reference Images/` (9 screenshots)

## 2. Mandatory Cold-Start Routine (Every New Session)
1. Read `PROJECT_LOG.md` (Current Project Snapshot + latest Version History entries) and `IMPLEMENTATION_PLAN.md` (Section 2 Progress Tracker + Section 2.1 Live Project State Ledger) before making any changes.
2. Summarize the current version, what is built, and the next incomplete step.
3. Check that step's **User Input Required (Ask Before Proceeding)** section and ask the user for any needed keys, IDs, credentials, or device setup before writing dependent code.

## 3. Mandatory Per-Change & Per-Step Workflow
1. **Strict Scope:** Build only one step at a time from `IMPLEMENTATION_PLAN.md`; keep unbuilt features as clean placeholders.
2. **Version Bump on EVERY Change (`pubspec.yaml`):** Increment `version: 0.<step>.<patch>+<monotonic_build>` on **every** code update (strictly increasing `+BUILD` so Apple TestFlight never rejects an iOS upload). Surface the live version (`vX.Y.Z+N`) in-app.
3. **Automated Checks:** Run `flutter analyze` and `flutter test` (plus Functions/Python tests when touched) before deploying.
4. **Push to Attached Pixel 9 Pro XL on EVERY Change:** Check `flutter devices`, build/push the newly bumped version directly via USB/ADB onto the attached **Pixel 9 Pro XL**, and verify the step's test cases. (Use Pixel + Android Emulator locally for 2-player tests between TestFlight checkpoints.)
5. **Update Running Docs:** Prepend a dated entry to `PROJECT_LOG.md` (updating Current Project Snapshot), and update `IMPLEMENTATION_PLAN.md` Section 2 & Section 2.1.
6. **GitHub Backup & Deferred Codemagic TestFlight (Android-First):** Commit and push to **GitHub** after every change. **Android-First Strategy:** Build and test primarily on **Pixel 9 Pro XL** (plus Windows Android Emulator for local 2-player tests) first; **Codemagic → Apple TestFlight** setup & builds for the user's wife's **iPhone 17 Pro** are deferred until the project is largely functional on Android (Milestone F, or earlier if requested), while keeping `ios/` configs clean and `+BUILD` strictly increasing.
7. **Secret Hygiene:** Never commit `GoogleService-Info.plist`, `google-services.json`, `serviceAccountKey.json`, `.env*`, or raw API keys to GitHub.
