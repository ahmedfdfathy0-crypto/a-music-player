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

## Required strategy by layer

### 1) Static/analysis (every phase)
- `git diff --check`
- `dart format` on touched Dart files
- `flutter analyze` (when SDK available)
- review for forbidden changes (DSP/signing/version/appId/release config)

### 2) Dart/Flutter automated
- Unit tests: settings/model serialization, playlist/queue mapping, search normalization, companion state/validator logic.
- Widget tests: Now Playing controls, mini player, playlists/library empty/error states, companion enable/disable/customize preview, RTL/text-scale.
- Integration tests (when feasible): playback UI state + queue transitions + companion non-interference.

### 3) Android native tests
- Keep DSP tests unchanged and green.
- Add/extend JVM tests only for non-DSP logic touched (e.g., manifest/pack validation helpers if native, queue/state mapping helpers) with clear scope.

### 4) Playback regression protection
- Smoke checklist: play/pause/next/prev/seek/repeat/shuffle/queue restore/notification/lock screen.
- Automated channel/state tests where possible.
- "Companion on/off does not affect playback command latency/state" acceptance test.

### 5) Companion-specific tests (future phases)
- Settings persistence/defaults (disabled by default).
- Pack manifest/schema validation rejects code/path traversal/oversize/unknown types.
- Animation state machine priority/cooldown (no stuck state).
- Performance mode reduces animation workload.
- Floating overlay permission denied/revoked/disabled flows.
- No network needed for bundled companion.

### 6) Accessibility/localization
- Arabic RTL + English LTR screenshots/checks.
- Font scale 80%-140%.
- Semantics labels for controls (play/pause/next/prev/like/playlist/companion actions).
- Touch target minimums.

### 7) Device/performance matrix (before stabilization/release)
- Low/mid/high Android devices (real where possible).
- Scenarios: cold start, library scan, scroll, Now Playing, background playback, notification/lock screen, BT/headset, companion active/power-saving/disabled.
- Metrics: jank, memory, battery drain observations, ANR/crash logs.

## CI recommendations (docs only, no workflow change now)
- Split desktop-dependent tests from Android/mobile widget tests.
- Make widget tests blocking once environment fixed.
- Keep DSP verification workflow mandatory for DSP-adjacent risk (even though frozen).
- Add companion/unit test job when companion code lands.

## Exit criteria for V4 stabilization
- All touched-area automated tests pass.
- No P0/P1 regressions open.
- Device smoke matrix completed.
- Playback/DSP/local-library unaffected confirmed.
