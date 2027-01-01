# A Music — Audio Engine

## Purpose
This document defines the audio-engine boundary for A Music and the documentation-level rules protecting it.

## Status
- **Native playback engine:** Implemented (Media3/ExoPlayer in `PlaybackService.kt`)
- **Native DSP processor:** Implemented (`AMusicDspProcessor.kt`)
- **Audio Engine X / major redesign:** Planning/research only (`docs/AUDIO_ENGINE_X/`, untracked planning materials may exist)

## Components

### 1. PlaybackService (Implemented, Protected)
Responsibilities:
- Own ExoPlayer/MediaSession lifecycle.
- Build/play queues.
- Expose authoritative playback state.
- Handle notifications/media button integration.
- Emit playback diagnostics (observer-only).

### 2. DSP Processor (Implemented, Protected)
Responsibilities:
- Apply existing DSP/effects pipeline as implemented.
- Expose safe state needed by diagnostics/state reporting.

Protection:
- No DSP algorithm changes without explicit authorization.
- No gain/volume/transition/crossfade behavior changes as "cleanup".
- No renderer/sink/audio-path experiments in diagnostics missions.

### 3. Flutter Control Surface (Implemented)
Responsibilities:
- Send user commands.
- Render state/settings.
- Never become a second audio engine.

### 4. Diagnostics (Observer-Only)
Responsibilities:
- Record bounded/sanitized events.
- Export local reports for investigation.
- Never control playback.

## Protected Boundaries

The following are protected unless explicitly authorized with evidence:
- DSP algorithms and sound behavior
- Playback/queue/auto-next behavior
- Audio focus behavior
- Media3/ExoPlayer builder/configuration
- AudioTrack/AudioSink/renderer graph
- MediaSession ownership model

## Evidence Rule

Audio-engine changes must be classified as:
- **Source-verified** (code)
- **Test-verified** (unit/integration/guards)
- **CI-verified**
- **Device/runtime-verified** (required for audible output claims)

No audible-output claim from state-only evidence.

## Related Documents
- [../ARCHITECTURE/README.md](../ARCHITECTURE/README.md)
- [../ARCHITECTURE/PLAYBACK_AND_QUEUE.md](../ARCHITECTURE/PLAYBACK_AND_QUEUE.md)
- [../SENTINEL/README.md](../SENTINEL/README.md)
- [../AUDIO_ENGINE_X/AE_X_00_MISSION_BASELINE.md](../AUDIO_ENGINE_X/AE_X_00_MISSION_BASELINE.md) (planning, if present)
