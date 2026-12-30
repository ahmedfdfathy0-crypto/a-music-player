# Current Release Report — v3.3.2 (2026-12-30)

## 2026-12-30 — v3.3.4 maintenance release (post-v3.3.3 bugfixes) — PUBLISHED (CI-VERIFIED)

- Status: **PUBLISHED** (CI-verified; no device playback/audio verification).
- Source commit/tag: `91f20e661ee82ad6e3b51debbe9b068d1ec10dbb` (`v3.3.4`).
- Version: `3.3.4+71`.
- Workflow: Build APKs run `52731938039` — **success** (https://github.com/ahmedfdfathy0-crypto/a-music-player/actions/runs/52731938039).
- Release: https://github.com/ahmedfdfathy0-crypto/a-music-player/releases/tag/v3.3.4 (published 2026-12-30T10:46:43Z, not draft/prerelease).
- Assets: `app-arm64-v8a-release.apk` (30722794), `app-armeabi-v7a-release.apk` (28015158), `app-release.apk` (72050780), `app-x86_64-release.apk` (31958542).
- Verification limits: no real-device audible playback/delete verification; widget tests step is continue-on-error in workflow (known cnativeapi env issue).

## 2026-12-30 — v3.3.3 post-release bugfixes (source only, NO new release)

- Status: source fixes committed/pushed to `dsp-verification`; **no new version/tag/release/APK**.
- Baseline remains published `v3.3.3` (`3.3.3+70`, tag `v3.3.3` -> `a8f304ee04060fa7fb7200d9f20345b178c76767`).
- Fixes: auto-next silent transition (crossfade transitionGain reset/fade-in suppression, sleep pause-at-end sync; DSP untouched), song menu bottom-sheet scroll/clipping, delete API30+ false-failure handling.
- Project Shield: BLOCKED (package unavailable).
- Verification: playback guards PASS; release rules PASS; git diff --check PASS; Flutter/Android/device tests NOT EXECUTED.

## 2026-12-30 — v3.3.3 maintenance hotfix (auto-next track) — PENDING PUBLISH VERIFICATION

- Status: **IN PROGRESS / NOT YET VERIFIED PUBLISHED** (this section updated before CI/release confirmation).
- Branch: `hotfix/auto-next-track` (based on `dsp-verification`).
- Baseline: `v3.3.2` / `3.3.2+69`, tag `v3.3.2` -> `9cd994aea1e6de5780add4077023ffcbc324d52e`.
- Target version: `3.3.3+70` (pubspec bumped; authorized by owner for this hotfix).
- Root cause: `PlaybackService` set `player.pauseAtEndOfMediaItems = !gapless`; with gapless off, Media3 paused at end of each media item and did not auto-advance.
- Fix: always `pauseAtEndOfMediaItems=false`; keep gapless pref for compatibility; updated subtitle; added guard script check.
- Verification (local/static): `bash scripts/check_playback_guards.sh` PASS; `git diff --check` PASS. Flutter/Android/device tests NOT EXECUTED locally.
- CI/release: PENDING. Do not treat as published until tag/release/assets/SHA256 are confirmed.

## Status
- Task: release preparation/build/validation/publish for approved `dsp-verification` changes
- Verdict: **A — RELEASE SUCCESSFULLY BUILT AND PUBLISHED** (CI build/publish verified; local device/runtime validation not executed)

## A. Repository State
- Repository: `ahmedfdfathy0-crypto/a-music-player`
- Branch: `dsp-verification`
- Starting SHA (release task): `0c4d75c2539c9856d68871b73c975aeb5c45443b`
- Final source/release SHA: `9cd994aea1e6de5780add4077023ffcbc324d52e`
- Final documentation SHA: `1f912268654fd1529476e256ff20efefdc816582` (pre-release docs) + final docs commit recorded below in Final Report
- Remote sync: `origin/dsp-verification` == local HEAD at each push
- Working tree (end): only protected untracked owner files remain: `ENGINEERING_REPORT.md`, `test/lock_screen_interaction_test.dart`
- Protected files: untouched/not staged/not committed.

## B. Approved Changes / Preservation
- Preserved approved `dsp-verification` work (DSP fixes, UI/library polish, Online Music Phase 03 foundation/docs).
- Minimal CI blocker fix: `lib/online/presentation/jamendo_search_screen.dart` (unused import removed, project-standard material deprecation ignore, lint fix). Commit `f6ec5e7dd5d568b6fd9c81c24aad87620e5b577d`.
- Owner-approved version bump only: `pubspec.yaml` `3.3.1+68` -> `3.3.2+69`. Commit `9cd994aea1e6de5780add4077023ffcbc324d52e`.
- No DSP changes. No signing/keystore/identity/package/release-config changes. No Local Library behavior changes. No Online Music playback enablement / Phase 04. No V4 work. No push/merge to `main`.

## C. Build & CI Evidence
Local build not executed: Flutter SDK and Android SDK unavailable in workspace; no `android/gradlew`. CI used.

1. **DSP Verification** (success) — run 52641367525, SHA `0c4d75c2539c9856d68871b73c975aeb5c45443b`
   - https://github.com/ahmedfdfathy0-crypto/a-music-player/actions/runs/52641367525
   - DSP smoke + DSP suite passed; JUnit artifact uploaded.
2. **Build APKs** (failed, analyze) — run 52641367592, SHA `0c4d75c...`
   - https://github.com/ahmedfdfathy0-crypto/a-music-player/actions/runs/52641367592
   - Root cause: `flutter analyze --no-pub` exit code 1 (3 issues in `lib/online/presentation/jamendo_search_screen.dart`). Fixed in `f6ec5e7`.
3. **Build APKs** (job success, artifact) — run 52642071438, SHA `f6ec5e7...`
   - https://github.com/ahmedfdfathy0-crypto/a-music-player/actions/runs/52642071438
4. **Build APKs** (job success, artifact; version bump commit) — run 52645260562, SHA `9cd994a...`
   - https://github.com/ahmedfdfathy0-crypto/a-music-player/actions/runs/52645260562
5. **Build APKs (tag release publish)** (job success, release published) — run 52647668364, tag `v3.3.2`, SHA `9cd994aea1e6de5780add4077023ffcbc324d52e`
   - https://github.com/ahmedfdfathy0-crypto/a-music-player/actions/runs/52647668364
   - Steps passed including Build APKs and Publish GitHub release.

Widget test step failure (investigated): `flutter test --no-pub` failed in CI with `cnativeapi` hook build error (`pkg-config --cflags gtk+-3.0 x11 xi failed; install GTK/X11/Xi dev packages`) on Ubuntu runner. Cause is CI Linux desktop native-hook dependency/environment, not app runtime logic. Workflow marks widget tests `continue-on-error: true`; APK build/release steps succeeded.

## D. Final Release Artifacts (published)
GitHub Release: https://github.com/ahmedfdfathy0-crypto/a-music-player/releases/tag/v3.3.2
- Tag: `v3.3.2` (points to `9cd994aea1e6de5780add4077023ffcbc324d52e`)
- Published: true (not draft), 2026-12-30T00:48:17Z
- Version: `3.3.2+69`
- Package ID: `com.a.musicplayer`

| Asset | Size (bytes) | SHA-256 |
|---|---:|---|
| `app-arm64-v8a-release.apk` | 30722794 | `af26d0d19edd98d09f17d933cb0d1e78bd222fc58610469fc6b9f9dd0e849629` |
| `app-armeabi-v7a-release.apk` | 28015158 | `3812a3dd6f318e6bf26abd7d011a9598370bac8a238d5e0e1b096460f571cb3c` |
| `app-release.apk` | 72050780 | `e70e2176635e26f40fa0fbc83a91902c84761ed17519e8274c06d9a50ad94e44` |
| `app-x86_64-release.apk` | 31958542 | `7bc65e8b68a6b49ce5229a4873693818ef0ee73ec8457b4a58f137e11ede376f` |

## E. Signing / Identity
- Signing identity preserved (no keystore/password/config changes). CI used existing secrets-backed signing workflow path.
- Package ID preserved: `com.a.musicplayer`.
- Version bumped only by owner approval: `3.3.2+69`.
- Local apksigner verification: NOT EXECUTED (apksigner unavailable in workspace).

## F. Tests / Validation
- PASS: git diff checks; CI analyze (after fix); CI playback regression guards; CI release rules guard; CI APK builds; CI DSP verification (0c4d75c, DSP unchanged by later Flutter/docs commits).
- FAIL (environment/known, non-blocking by workflow): CI widget tests step due missing GTK/X11/Xi for `cnativeapi` hook on Linux runner.
- NOT EXECUTED: local Flutter/Android tests/builds; device/emulator install/launch/runtime playback smoke.

## G. Publication Verification
- Release URL: https://github.com/ahmedfdfathy0-crypto/a-music-player/releases/tag/v3.3.2
- Published status: published (isDraft=false).
- Assets: 4 APKs uploaded, state=uploaded, checksums recorded.
- Tag/commit: `v3.3.2` -> `9cd994aea1e6de5780add4077023ffcbc324d52e`.

## H. Remaining Limitations
- No device runtime smoke on released APK.
- Widget test CI environment issue remains (GTK/X11/Xi missing for native hook on runner) though workflow allows continue-on-error.
- Online Music playback remains disabled/foundation-only pending owner confirmation.

## I. Final Verdict
**A — RELEASE SUCCESSFULLY BUILT AND PUBLISHED**
Build/publish verified via GitHub Actions and GitHub Release API. Local device/runtime validation was not executed.
