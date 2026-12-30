# Playback Hotfix 3.3.3 — Auto Next Track

## Status
- Date: 2026-12-30
- Branch: `hotfix/auto-next-track` (based on `dsp-verification`)
- Baseline release: `v3.3.2` / `3.3.2+69` (tag -> `9cd994aea1e6de5780add4077023ffcbc324d52e`)
- Scope: playback hotfix only. No DSP, no V4 implementation, no Online Music, no signing/appId changes.

## Reported bug
When a song finished, playback stopped instead of automatically advancing to the next queue item.

## Investigation (source-level)
Traced end-of-track path in `android/app/src/main/kotlin/com/a/musicplayer/PlaybackService.kt`:
- ExoPlayer listener present (`onPlaybackStateChanged`, `onMediaItemTransition`, `onIsPlayingChanged`) — no missing listener.
- `playQueue()` sets media items, `prepare()`, `play()`; queue is built from selected visible tracks.
- `togglePlay()` already handled `STATE_ENDED`/`STATE_IDLE`.
- Found: `player.pauseAtEndOfMediaItems = !gapless` in `onCreate()` and `setGapless()` set `pauseAtEndOfMediaItems = !enabled`.
- `gapless` preference default is `true` (`loadSettings()` / `AppSettings`), but user can turn it off. UI label said "Off pauses at the end of every track".
- Flutter settings UI (`lib/player/player_home_state.dart`) exposed this as "Gapless playback" toggle.

## Root cause
`pauseAtEndOfMediaItems` was coupled to the `gapless` setting (`pauseAtEndOfMediaItems = !gapless`). When gapless was disabled (or a stored pref was false), Media3 paused at the end of every media item (`playWhenReady` became false at end-of-media-item) instead of advancing to the next item. This produced the reported symptom: track finishes, player stops, next track does not start.

This is a playback state/configuration bug, not a DSP issue.

## Fix
- `PlaybackService.kt`: always set `player.pauseAtEndOfMediaItems = false` (onCreate and setGapless). Keep `gapless` preference for compatibility/UI state, but it must not block queue auto-advance.
- `lib/player/player_home_state.dart`: changed Gapless subtitle from "Off pauses at the end of every track" to "Smooth transition between tracks" (no behavior that pauses after each track).
- `scripts/check_playback_guards.sh`: added guard that fails if `pauseAtEndOfMediaItems` is set to `true`/`!gapless`.

## Why this works
Media3/ExoPlayer advances to the next media item automatically when `pauseAtEndOfMediaItems` is false. Repeat mode remains owned by ExoPlayer (`REPEAT_MODE_OFF/ONE/ALL`) and was not changed. End-of-queue with repeat off still reaches `STATE_ENDED` naturally; `togglePlay()` already restarts from ended state.

## Duplicate-transition protection
No new transition callbacks were added. The fix removes a blocking pause; it does not add manual `seekToNext` on completion, so there is no duplicate-transition path introduced by this change.

## Files changed
- `android/app/src/main/kotlin/com/a/musicplayer/PlaybackService.kt` — disable pause-at-end-of-media-item behavior.
- `lib/player/player_home_state.dart` — update gapless subtitle.
- `scripts/check_playback_guards.sh` — add auto-next guard.
- `pubspec.yaml` — bump version to `3.3.3+70` (maintenance hotfix, authorized).
- `docs/PROJECT_MASTER_PLAN/PLAYBACK_HOTFIX_3_3_3_AUTO_NEXT.md` — this report.
- `docs/PROJECT_MASTER_PLAN/IMPLEMENTATION_STATUS.md` — status update.
- `docs/PROJECT_MASTER_PLAN/CURRENT_RELEASE_REPORT.md` — release report (updated after publish).

## Verification
- Static code inspection: PASS (root cause identified in source).
- `bash scripts/check_playback_guards.sh`: PASS.
- `git diff --check`: PASS (after fix).
- `dart format` on touched Dart file: not separately required after targeted edit; file remains formatted.
- `flutter analyze` / `flutter test` / Android unit tests / device playback test: NOT EXECUTED locally (Flutter/Android SDK/device unavailable in this environment).
- CI: pending (will be reported with workflow IDs/results).

## Risks / not verified
- Real-device auto-next behavior not runtime-verified in this environment.
- Repeat/shuffle/sleep-timer/background/BT behavior not runtime-verified.
- Existing widget-test CI environment issue (cnativeapi GTK/X11/Xi) may still appear as non-blocking in build-apk workflow.
