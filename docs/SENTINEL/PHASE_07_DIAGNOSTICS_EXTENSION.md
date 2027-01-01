# SENTINEL Phase 07 — Evidence-First Diagnostics Extension

## 1. Mission summary
Implemented a minimal, read-only diagnostics extension to improve observability for `AUTO_NEXT_SILENT_OUTPUT_WITH_SEEK_RECOVERY`. No playback/DSP behavior changes attempted.

## 2. Preflight results
- Repository: `/data/user/0/ai.antigem/files/home/a-music-player`
- Branch: `v4-development`
- Starting HEAD: `e1ad6383ed18279dac6604f4eddc58ef4c6af135`
- Local/remote: in sync (`origin/v4-development` same SHA)
- Tracked modifications at start: none
- Untracked preserved: `docs/AUDIO_ENGINE_X/`, `docs/SENTINEL/PHASE_06_ROOT_CAUSE_ANALYSIS.md` (pre-existing uncommitted)
- CI (existing HEAD): 53068442877 Build APKs success (e1ad638), 53068413921 V4 Verification success (e1ad638)

## 3. Starting and final SHA
- Starting SHA: `e1ad6383ed18279dac6604f4eddc58ef4c6af135`
- Final SHA: `e1ad6383ed18279dac6604f4eddc58ef4c6af135` (no commit)

## 4. Files inspected
- `android/app/src/main/kotlin/com/a/musicplayer/PlaybackService.kt`
- `android/app/src/main/kotlin/com/a/musicplayer/MainActivity.kt`
- `lib/diagnostics/playback_diagnostics_mapper.dart`
- `lib/diagnostics/diagnostics_recorder.dart`
- `lib/diagnostics/diagnostics_event.dart`
- `test/diagnostics/playback_diagnostics_mapper_test.dart`
- `android/app/build.gradle.kts` (Media3 1.11.2 confirmed)

## 5. Files modified
- `android/app/src/main/kotlin/com/a/musicplayer/PlaybackService.kt`
- `lib/diagnostics/playback_diagnostics_mapper.dart`
- `test/diagnostics/playback_diagnostics_mapper_test.dart`
- `docs/SENTINEL/PHASE_07_DIAGNOSTICS_EXTENSION.md` (this report)

## 6. New diagnostic signals
### A. `position_discontinuity` (implemented)
- Source: `Player.Listener.onPositionDiscontinuity(oldPosition, newPosition, reason)` (Media3).
- Captures: reason, oldPositionMs, newPositionMs, oldMediaItemIndex, newMediaItemIndex, routeTypes (safe), plus standard playback snapshot fields.
- Observer-only; no player control calls.

### B. `audio_session_changed` (implemented)
- Source: `Player.Listener.onAudioSessionIdChanged(audioSessionId)` (Media3).
- Captures: audioSessionId, routeTypes (safe), plus standard playback snapshot fields.
- Observer-only; no session reconfiguration.

### C. Safe output route snapshot (implemented, best-effort)
- Source: `AudioManager.getDevices(GET_DEVICES_OUTPUTS)` read at event-capture time only (no callback registration).
- Captures only device type names (e.g. `speaker`, `wired_headset`, `bt_a2dp`, `usb`, or `type_<id>`). No device address, product name, MAC, serial, or personal identifier.

## 7. API/callback source
- `androidx.media3.common.Player.Listener.onPositionDiscontinuity(Player.PositionInfo, Player.PositionInfo, Int)`
- `androidx.media3.common.Player.Listener.onAudioSessionIdChanged(Int)`
- `android.media.AudioManager.getDevices(int)`

## 8. Payload schema additions
Added optional fields (backward compatible, ignored safely if absent):
- `discontinuityReason` (string)
- `oldPositionMs` (int)
- `newPositionMs` (int)
- `oldMediaItemIndex` (int)
- `newMediaItemIndex` (int)
- `audioSessionId` (int)
- `routeTypes` (string, sanitized)

Existing fields preserved unchanged.

## 9. Sanitization rules
- Reuses existing `DiagnosticsRecorder.sanitize/sanitizeContext` (redacts file/content paths, token/key/secret/password patterns).
- Route snapshot emits only mapped type names; no address/product name/personal identifiers.
- No media URIs/paths/titles added.

## 10. Flutter mapper changes
- `PlaybackDiagnosticsMapper` now passes through optional discontinuity/audioSession/route fields when present.
- Category mapping: `position_discontinuity` classified as `mediaTransition`; `becoming_noisy`/`audio_focus` classified as `audioFocus` (future-safe; becoming_noisy not emitted by current native code).
- Unknown events/fields remain safe.

## 11. Test results
- Updated: `test/diagnostics/playback_diagnostics_mapper_test.dart` (added position_discontinuity and audio_session_changed mapping tests).
- Local execution: **NOT EXECUTED** (Flutter/Dart SDK unavailable in environment).
- Static checks executed: `git diff --check` PASS; `bash scripts/check_playback_guards.sh` PASS; `bash scripts/check_delete_guards.sh` PASS; `bash scripts/check_release_rules.sh` PASS.

## 12. CI results
- No CI run for this uncommitted local change (no commit/push per mission).
- Latest existing-HEAD CI: 53068413921 (V4 Verification, e1ad638, success).

## 13. Signals not implemented and reasons
- `audio_focus_changed` dedicated listener: not added because existing focus handling is owned by Media3/player configuration; adding/altering focus request/listener behavior risks playback-behavior change (prohibited). PlayWhenReady reason `audio_focus_loss` remains observable.
- `audio_becoming_noisy` dedicated listener: would require registering additional receiver/listener or changing lifecycle behavior; existing player already sets `setHandleAudioBecomingNoisy(true)` and playWhenReady reason may capture some cases. Not added to avoid behavior/lifecycle risk.
- Continuous route change callback (`AudioDeviceCallback`): not added to avoid extra infrastructure/lifecycle registration; point-in-time safe route snapshot added on rare diagnostic events instead.
- AudioTrack/sink internal state: not exposed via safe public app-level APIs without deeper instrumentation/risk.

## 14. Safety verification
- No prohibited files changed: `AMusicDspProcessor.kt` unchanged; no crossfade/transition gain/volume logic changed; no AudioSink/renderer config changed; no ExoPlayer builder/settings changed; no queue/shuffle/auto-next/control/media-source/focus-request/lifecycle behavior changed.
- Added code is observer-only (records diagnostics maps); no player control methods called.
- Package ID/signing/keystore/version unchanged.

## 15. Remaining diagnostic limitations
- Cannot prove physical audible output.
- No AudioTrack playback head/underrun/sink buffer visibility.
- No decoder/MediaCodec internal state.
- Route snapshot is type-only and sampled only on captured events.
- Audio focus/route transitions not fully captured as dedicated events.

## 16. Recommended next step
Evidence-based next mission: run a real-device repro with a debug build containing Phase 07 diagnostics (after review/CI), capture before-seek and after-seek reports for auto-next silent case. If timeline shows healthy state + no discontinuity/focus anomalies but still silent, escalate to a narrowly scoped read-only sink/AudioTrack observability investigation (separately authorized), still no DSP/core playback behavior changes.
