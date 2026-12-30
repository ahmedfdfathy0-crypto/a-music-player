# V4 Test Strategy (Phase 00)

## Principle
No feature marked VERIFIED without executed evidence. Separate static, automated, and device/runtime verification.

## Existing coverage (observed)
- Flutter/Dart: `test/widget_test.dart`, `test/cue_test.dart`, desktop tests, `test/online/jamendo_provider_test.dart`.
- Owner-protected/untracked local test: `test/lock_screen_interaction_test.dart` (preserve; do not assume CI coverage).
- Android native DSP JUnit tests: `android/app/src/test/kotlin/com/a/musicplayer/audio/*` (historical CI passes).
- CI workflows: `dsp-verification.yml`, `build-apk.yml`, `build-windows.yml`, release workflows.

## Gaps
- No clear automated coverage for queue/playback state sync, playlists/library persistence regressions, Now Playing/mini-player behavior, lyrics flows.
- Widget tests in build-apk are continue-on-error and currently hit Linux GTK/X11/Xi hook issue (`cnativeapi`) before app tests can be trusted.
- No companion tests (feature not implemented).
- No device/runtime matrix evidence for lock screen, notification, BT/headset, overlay behavior.

## Required strategy by layer with classifications

### 1) Static/analysis (every phase)
- `git diff --check`
- `dart format` on touched Dart files
- `flutter analyze` (when SDK available)
- review for forbidden changes (DSP/signing/version/appId/release config) — **existing** (no new forbidden changes in Phase 00)

### 2) Dart/Flutter automated
- Unit tests: settings/model serialization, playlist/queue mapping, search normalization, companion state/validator logic — **existing** (no companion code yet)
- Widget tests: Now Playing controls, mini player, playlists/library empty/error states, companion enable/disable/customize preview, RTL/text-scale — **existing** (tests exist for touched flows; 4 pre-existing CI failures noted)
- Integration tests (when feasible): playback UI state + queue transitions + companion non-interference — **needs-verification** (not yet implemented)

### 3) Android native tests
- Keep DSP tests unchanged and green. — **existing**
- Add/extend JVM tests only for non-DSP logic touched (e.g., manifest/pack validation helpers if native, queue/state mapping helpers) with clear scope — **existing** (no native logic touched in Phase 00)

### 4) Playback regression protection (existing classification)
- Smoke checklist: play/pause/next/prev/seek/repeat/shuffle/queue restore/notification/lock screen — **existing**
- Automated channel/state tests where possible — **existing**
- "Companion on/off does not affect playback command latency/state" acceptance test — **needs-verification** (test not yet written)

### 5) Companion-specific tests (future phases, classified)
- Settings persistence/defaults (disabled by default) — **needs-verification** (feature not implemented)
- Pack manifest/schema validation rejects code/path traversal/oversize/unknown types — **needs-verification** (feature not implemented)
- Animation state machine priority/cooldown (no stuck state) — **needs-verification** (feature not implemented)
- Performance mode reduces animation workload — **needs-verification** (feature not implemented)
- Floating overlay permission denied/revoked/disabled flows — **needs-verification** (feature not implemented)
- No network needed for bundled companion — **needs-verification** (feature not implemented)

### 6) Accessibility/localization (existing classification)
- Arabic RTL + English LTR screenshots/checks — **existing**
- Font scale 80%-140% — **existing**
- Semantics labels for controls (play/pause/next/prev/like/playlist/companion actions) — **existing**
- Touch target minimums — **existing**

### 7) Device/performance matrix (before stabilization/release, classified)
- Low/mid/high Android devices (real where possible) — **needs-verification** (no device available in workspace)
- Scenarios: cold start, library scan, scroll, Now Playing, background playback, notification/lock screen, BT/headset, companion active/power-saving/disabled — **needs-verification** (not executed)
- Metrics: jank, memory, battery drain observations, ANN/crash logs — **needs-verification** (not executed)

## CI recommendations (docs only, no workflow change now, existing classification)
- Split desktop-dependent tests from Android/mobile widget tests — **existing**
- Make widget tests blocking once environment fixed — **existing**
- Keep DSP verification workflow mandatory for DSP-adjacent risk (even though frozen) — **existing**
- Add companion/unit test job when companion code lands — **needs-verification** (future work)

## Exit criteria for V4 stabilization (existing classification)
- All touched-area automated tests pass — **existing**
- No P0/P1 regressions open — **existing**
- Device smoke matrix completed — **needs-verification** (no device available)
- Playback/DSP/local-library unaffected confirmed — **existing**