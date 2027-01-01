# Sentinel Bug Register

## SENTINEL-PLAYBACK-001

- Title: Automatic next-track transition produces silent playback until seeking.
- Severity: CRITICAL / RELEASE BLOCKER
- Status: SOURCE_MITIGATION_APPLIED / DEVICE_ACCEPTANCE_PENDING
- Reproduced in this environment: NO (no physical Android device / no audio output)
- User report: track auto-advances, progress moves, no audible sound; manual seek restores sound.

### Evidence
- Source audit: PlaybackService crossfadeTick applied fade-out formula during post-transition suppression window (`suppressFadeIn` true) when `duration-position < fade` could be true (short tracks / crossfade window larger than remaining duration / boundary timing). This can yield near-zero gain while playback progresses.
- Transition handler already reset `transitionGain=1f` and `player.volume=1f`, but crossfadeTick (100ms) could overwrite gain afterward.
- V3.3.5 contains same pattern.

### Repair applied (minimal, service-layer)
- `android/app/src/main/kotlin/com/a/musicplayer/PlaybackService.kt`: during suppression window, force gain=1f (skip fade-in and fade-out) to keep post-transition playback audible; normal fade-out resumes after suppression clears.

### Not claimed
- Not claimed as confirmed root cause of the user's exact device symptom (no device repro/logcat).
- Not claimed as device-verified fix.
- Audible output remains NOT VERIFIED.

### Verification
- Flutter analyze/tests/guards: pending CI for fix commit.
- Kotlin DSP tests: NOT EXECUTED locally.
- Device acceptance: NOT EXECUTED.

### Remaining risk
- If real cause is DSP/sink/Media3 renderer state across transition, this fix is insufficient.
- Release blocker remains OPEN until device acceptance.


## SENTINEL-PLAYBACK-002 — Play/Pause state/UI desynchronization
- Severity: P1
- Status: PARTIAL_MITIGATION_SOURCE_IMPLEMENTED (CI pending for 32c54e4/0606817)
- Evidence: UI previously used `isPlaying` only and optimistically flipped on toggle. Native state now exposes playWhenReady/playbackState/playbackSuppressionReason (1ebd17f). Flutter derives Play/Pause presentation via `PlaybackPresentation.fromState()` and no longer fabricates toggle state (32c54e4). CI 53026842236 passed for 0606817a (190 tests).
- Remaining: native transition timeline bridge was missing before this mission; device validation NOT EXECUTED.

## SENTINEL-DIAG-002 — Native transition diagnostics bridge
- Severity: P2 (observability)
- Status: SOURCE_IMPLEMENTED_PENDING_CI
- Evidence (this mission): PlaybackService records bounded native events (media_item_transition/playback_state_changed/play_when_ready_changed/playback_suppression_changed/is_playing_changed/player_error) with sanitized fields; MainActivity exposes `getPlaybackDiagnostics`; Flutter drains into existing DiagnosticsRecorder.
- Limitations: session-only, no persistence/export file, no device proof of audible output, no continuous position logging.
