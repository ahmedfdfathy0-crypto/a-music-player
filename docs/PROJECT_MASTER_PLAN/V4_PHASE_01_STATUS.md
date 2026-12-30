# V4 Phase 01 — Core Player Foundation / Critical UX (Status)

## Status
- Phase: **IN PROGRESS** (started after Stage 1 bugfix gate passed)
- Date: 2026-12-30
- Branch: `dsp-verification`
- Baseline after Stage 1: `2c543763ad1574e13b99f87c6b9a5719340e9b35`

## Scope (from V4_MASTER_ROADMAP)
Fix confirmed player/library UX defects, stabilize state flows, unify loading/empty/error states. No DSP/playback-architecture/library-identity regressions.

## Completed in this session (Phase 01-adjacent / foundation)
- Silent auto-next after transition fixed (transitionGain reset + fade-in suppression; sleep pause-at-end sync) — source/static-checked.
- Song actions bottom-sheet clipping fixed (scrollable, bounded height).
- Delete flow hardened for API 30+ system delete result; delete confirmation semantics preserved.
- Added static guards: `scripts/check_playback_guards.sh` extended; `scripts/check_delete_guards.sh` added.
- CI recovery: APK workflow installs Linux GTK/X11/Xi deps for widget tests and runs delete guard. Widget tests are blocking (no continue-on-error). Remote CI showed tests now execute (GTK env fixed) but 4 pre-existing failures remain: `desktop_player_test.dart: removing an entry before the current one shifts the index with it`, `widget_test.dart: sound tab exposes bass and 8D controls together`, `widget_test.dart: online screen hosts the browser card with site shortcuts`, `widget_test.dart: settings tab exposes theme customization` (51 passed, 4 failed on run 52740113124). Not caused by this mission's code changes; require Flutter-capable local debugging.
- Small UX stabilization: library error state now offers explicit Retry action (localized).

## Not completed (remaining Phase 01)
- Full audit/fix pass for loading/empty/error states across all library/player screens.
- State-flow stabilization review for queue/library/restore edge cases (beyond fixed defects).
- Focused automated Flutter/widget tests for touched player/library flows (SDK unavailable locally).
- Device/runtime QA (background/lockscreen/BT/headset/OEM).
- Full accessibility pass (semantics/touch targets/focus) beyond existing work.

## Checks
- `bash scripts/check_playback_guards.sh` PASS
- `bash scripts/check_release_rules.sh` PASS
- `bash scripts/check_delete_guards.sh` PASS
- `git diff --check` PASS
- Flutter analyze/tests: NOT EXECUTED (SDK unavailable)
- Android Gradle tests: NOT EXECUTED (SDK unavailable)

## Risks / blockers
- No local Flutter/Android SDK/device.
- Widget test CI environment issue (cnativeapi GTK/X11/Xi) remains known.
- Project Shield BLOCKED (package unavailable).
- Phase 01 not fully complete; do not start Phase 02.
