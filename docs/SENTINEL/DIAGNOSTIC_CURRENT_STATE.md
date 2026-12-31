# Diagnostic Current State (Source Audit)

Status: SOURCE_AUDIT
Date: 2026-12-31

## What exists

- Settings includes a "Debug" / bug-detection related entry in localization (`Bug detection`, `Copy debug info` in lib/main.dart strings).
- `PlaybackService` stores `lastError` and exposes error-related state in state map (`lastError` / playback error handling; see PlaybackService.kt).
- Flutter side can read/copy some debug info (clipboard export pattern exists in UI).
- Android logs exist implicitly via exceptions/logcat (not a structured in-app diagnostic timeline).

## What it does NOT provide (gap vs SENTINEL requirement)

- No structured diagnostic event model (eventId/severity/subsystem/operation/stateBefore/stateAfter/recovery).
- No bounded persistent diagnostic history with retention/cleanup policy.
- No playback transition timeline (AUTO_NEXT/MEDIA_TRANSITION/GAIN_STATE/SEEK/PLAYER_ERROR sequence).
- No native-to-Flutter structured diagnostic bridge for playback transitions.
- No "silent playback anomaly" detection (and must not claim audible silence without trustworthy signal).
- No exportable sanitized diagnostic report schema.
- No self-diagnosis of diagnostic subsystem failures.
- No explicit "audible output unknown" / "not observable" semantics.

## Risks / constraints

- Must remain local-first, no telemetry/upload, no microphone, no PII.
- Must not log raw file paths/user media metadata unnecessarily.
- Must not present `isPlaying` as proof of audible output.
- Any new diagnostics must not interfere with playback or DSP.

## Recommended minimal implementation (safe)

1. Add in-memory bounded diagnostic ring buffer in Flutter (and optionally mirrored native events) for playback/service events.
2. Instrument PlaybackService transitions: MEDIA_ITEM_TRANSITION, AUTO_NEXT, gain reset, suppressFadeIn set/clear, crossfade tick anomalies, sleep expire, player errors.
3. Expose recent events in existing Debug settings section with copy/export.
4. Add tests for event serialization/redaction/bounded retention/ordering.
