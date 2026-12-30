# V3.3.3 Post-Release Bugfix Report

## Status
- Date: 2026-12-30
- Branch: `dsp-verification`
- Baseline (before this bugfix): `a8f304ee04060fa7fb7200d9f20345b178c76767` (`v3.3.3` / `3.3.3+70`, published)
- Scope: source/docs only. **No version bump, no tag, no GitHub Release, no APK/AAB build/publish.**

## Protected / frozen (verified unchanged)
- DSP frozen: `android/app/src/main/kotlin/com/a/musicplayer/AMusicDspProcessor.kt` NOT modified.
- Signing/app identity unchanged: `com.a.musicplayer`, keystore/signing config/secrets untouched.
- Playback architecture preserved: existing Media3 ExoPlayer + MediaSession + `PlaybackService.kt` + `MainActivity.kt` + `com.a.musicplayer/player` channel. No new player/service/session/audio engine.
- Protected owner files untouched: `ENGINEERING_REPORT.md`, `test/lock_screen_interaction_test.dart`.

## Bugfix 01 — Auto-next silent playback after transition

### Symptom
After v3.3.3 auto-next fix, the next track was selected/active but produced no audible sound until the user manually dragged the seek bar.

### Root cause (source-level evidence)
- `PlaybackService.kt` `crossfadeTick` applied a fade envelope using `dspProcessor.transitionGain`.
- At end of track A, fade-out set gain toward 0 (`duration - position < fade`).
- On auto transition to track B, position reset to ~0; the fade-in branch (`position < fade`) set gain to `position/fade` (near 0), and DSP smoothing (`transitionNow` follows `transitionGain` in frozen DSP) kept output near-silent.
- Manual seek to a position past the fade window made the next tick compute gain=1, restoring audio.
- Secondary risk: sleep-end-of-track/after-tracks/album-end flows faded `player.volume` and relied on STATE_ENDED; with auto-next enabled this could conflict with transition/stop semantics.

### Fix (minimal, no DSP changes)
- On `onMediaItemTransition`: reset `dspProcessor.transitionGain = 1f`, suppress start-of-track fade-in for the transitioned media item (`suppressFadeInForMediaId`), restore `player.volume` to 1f except when timed sleep fade (`sleepDeadlineMs`) is active.
- In `crossfadeTick`: keep fade-out behavior; skip fade-in only for the just-transitioned item until it passes the fade window, then clear suppression. (Crossfade feature preserved; broken silence-on-start avoided.)
- Added `syncPauseAtEndForSleep()`: normal playback keeps `pauseAtEndOfMediaItems=false` (preserves v3.3.3 auto-next); explicit sleep "end of track"/last-track/album-boundary temporarily sets pause-at-end so user-chosen stop semantics are preserved.
- `expireSleepTimer()` now restores volume, restores transitionGain to 1f, clears suppression, and re-syncs pause-at-end.
- `sleepTick` now expires end-of-track/last-track cases when remaining <= 0 as a backstop (does not rely only on STATE_ENDED).
- `setGapless()` keeps preference but delegates pause-at-end to sleep sync.

### Why this preserves requirements
- No change to `AMusicDspProcessor.kt` (frozen). Uses existing public `transitionGain` API only.
- v3.3.3 auto-next remains: `pauseAtEndOfMediaItems` is not forced true for normal playback.
- Crossfade fade-out preserved; only broken post-transition fade-in suppressed.
- Sleep timer end-of-track semantics preserved (no auto-advance contrary to user choice when sleep end-of-track is active).

## Bugfix 02 — Song context menu clipping

### Symptom
Song action bottom sheet clipped lower actions; "Delete song" could be inaccessible.

### Root cause
`lib/player/player_home_state.dart` `_showTrackActions()` used a non-scrollable `Column(mainAxisSize: MainAxisSize.min)` in a default-height bottom sheet.

### Fix
- `isScrollControlled: true`
- max height constrained to `MediaQuery.sizeOf(context).height * 0.85`
- wrapped content in `SingleChildScrollView`
- preserved existing options, order, labels, colors, actions, and design.

Desktop PopupMenu not modified (different control, no same clipping evidence).

## Bugfix 03 — Delete Music failure on API 30+

### Symptom
Delete could report cancelled/failure after confirmation on Android 11+ even when system delete request succeeded.

### Root cause (source-level)
- `MainActivity.kt` used `MediaStore.createDeleteRequest()` on API 30+.
- On RESULT_OK, code called `finishPendingDelete()` which performed `contentResolver.delete()` again; after system-managed deletion this could return 0 rows / error, causing false failure.
- `<29` permission-already-granted SecurityException branch returned `DELETE_FAILED` without retrying deletion.

### Fix (minimal)
- API 30+ RESULT_OK: treat as success (`true`) and clear pending (system already deleted). Do not delete again.
- API 29: keep RecoverableSecurityException consent flow and perform actual delete on RESULT_OK.
- <29 with write permission already granted: retry actual delete; return real result/error.
- Preserved confirmation ("This removes the file from your device"), no conversion to remove-from-library.

## Tests / checks

| Check | Result |
|---|---|
| `bash scripts/check_playback_guards.sh` | PASS |
| `bash scripts/check_release_rules.sh` | PASS |
| `git diff --check` | PASS |
| `flutter analyze` | NOT EXECUTED (Flutter SDK unavailable in environment) |
| `flutter test` | NOT EXECUTED (Flutter SDK unavailable) |
| Android Kotlin/Gradle unit tests | NOT EXECUTED (Android SDK/Gradle runtime unavailable) |
| New automated regression tests added | NOT ADDED (no stable isolated harness for PlaybackService/Media3 transition audio or Android delete intent flows in this environment; existing protected test untouched) |
| Real device playback/audio verification | NOT EXECUTED / MANUAL DEVICE TEST REQUIRED |
| Real device delete (API 29/30+/ <29) verification | NOT EXECUTED / MANUAL DEVICE TEST REQUIRED |

## Regression notes (source-level only)
- Auto-next: pauseAtEndOfMediaItems remains false for normal playback (guard passes).
- Transition gain reset prevents silent post-transition state (guard passes).
- Sleep end-of-track now pauses-at-end instead of auto-advancing (source-level). Needs device verification.
- Manual next/previous/seek/queue replacement not changed.
- Delete confirmation/refresh logic unchanged in Dart.

## Project Shield
**BLOCKED — REQUIRED PACKAGE NOT AVAILABLE IN WORKSPACE.**
- No Project Shield files/integration found in repo.
- Owner-mentioned ZIP (`LAST_ECHO_Project_Shield_BLA_Starter.zip`) is not present in workspace.
- No runtime/source/build changes made for Project Shield. No BLA tool run.

## Remaining risks
- No device/audio confirmation of audible auto-next across crossfade/gapless/sleep/background/lockscreen.
- Sleep-timer behavior needs manual validation (end-of-track, after N tracks, end of album, timed).
- Delete API 30+/29/<29 flows need real-device/SDK verification.
- Flutter/Android automated tests not executed locally.
