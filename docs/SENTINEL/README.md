# SENTINEL — Playback Diagnostics

## Purpose
SENTINEL is A Music's local, evidence-first diagnostics system for playback/runtime investigations. It exists to capture sanitized diagnostic evidence without claiming physical audio output.

## Status
- **Implemented (baseline):** diagnostics recorder, mapper, diagnostics screen, local report export.
- **Implemented (Phase 07):** `position_discontinuity` and `audio_session_changed` native/mapper coverage, safe route type snapshot.
- **Phase 10 (local, uncommitted at time of writing):** final-drain-before-export and collection completeness metadata.

## Components
- Native event capture: `PlaybackService.kt` bounded queue + `drainPlaybackDiagnostics()`.
- Bridge: `MainActivity.kt` `getPlaybackDiagnostics`.
- Flutter mapping: `lib/diagnostics/playback_diagnostics_mapper.dart`.
- Recorder: `lib/diagnostics/diagnostics_recorder.dart`.
- UI/export: `lib/diagnostics/diagnostics_screen.dart`.

## Privacy Rules
- Local only; no automatic upload.
- Sanitized messages/context (paths/URIs/token-like secrets redacted).
- No raw audio/microphone capture.
- No credentials or unnecessary personal identifiers.

## Evidence Rules
- Diagnostics can confirm **player-facing state/events**.
- Diagnostics cannot prove **physical audible output**.
- Missing events are not proof events never occurred unless collection completeness proves capture.

## Key Documents
- [DIAGNOSTIC_CURRENT_STATE.md](DIAGNOSTIC_CURRENT_STATE.md)
- [BUG_REGISTER.md](BUG_REGISTER.md)
- [PLAYBACK_ARCHITECTURE_MAP.md](PLAYBACK_ARCHITECTURE_MAP.md)
- [PLAYBACK_ROOT_CAUSE_MATRIX.md](PLAYBACK_ROOT_CAUSE_MATRIX.md)
- [RUNTIME_TEST_PLAN_AUTO_NEXT.md](RUNTIME_TEST_PLAN_AUTO_NEXT.md)
- [PHASE_09_DUAL_DEVICE_FAILURE_INVESTIGATION.md](PHASE_09_DUAL_DEVICE_FAILURE_INVESTIGATION.md)
- [PHASE_10_DIAGNOSTIC_RELIABILITY.md](PHASE_10_DIAGNOSTIC_RELIABILITY.md)
- [FINAL_TEST_EVIDENCE.md](FINAL_TEST_EVIDENCE.md)

## Known Limitations
- Native queue overflow count is not exposed.
- Final export depends on app being responsive and bridge available.
- Real-device raw reports/logcat are still required for unresolved playback incidents.
