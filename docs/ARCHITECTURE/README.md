# A Music — Architecture

## Status Legend
- **Implemented:** present in current codebase.
- **Partial:** present but incomplete / evolving.
- **Planned:** documented target, not implemented.
- **Protected:** changes require explicit authorization and evidence.

## 1. High-Level Architecture

A Music is a layered Android app:

1. **Flutter UI / app state (Dart, `lib/`)** — screens, user interaction, library/settings presentation, diagnostics UI.
2. **Platform bridge (MethodChannel)** — explicit command/state channel between Flutter and native Android.
3. **Native Android playback service (Kotlin)** — `PlaybackService` owns Media3/ExoPlayer playback/session state.
4. **Native DSP / audio processing** — `AMusicDspProcessor` in the audio pipeline (protected).
5. **Android platform integrations** — MediaStore library access, notifications/media session, widgets/island components, file/download/update helpers.

## 2. Flutter Architecture (Implemented)

Primary UI/state lives under `lib/`, with `lib/main.dart` composing major app surfaces and `lib/player/` containing player-state/UI logic.

Responsibilities:
- Render library, now-playing, queue, settings, and diagnostics screens.
- Send playback commands to native layer.
- Poll/read authoritative playback state.
- Manage local UI state (search/filter/sort/selection) without owning media playback.

Boundary rule: Flutter is **not** a second playback engine. It displays/controls native playback state.

## 3. Native Android Integration (Implemented)

Primary native entry points:
- `MainActivity.kt` — Flutter activity, MethodChannel handlers, permission/result bridging, Android-side requests.
- `PlaybackService.kt` — MediaSessionService + ExoPlayer ownership, queue/media items, playback state, diagnostics emission.
- `AMusicDspProcessor.kt` — DSP processor (protected).

MethodChannel names (source-verified): player/DSP/settings channels are exposed by `MainActivity` (see source for exact names).

## 4. Media3 / MediaSession Responsibilities (Implemented, Protected)

`PlaybackService` owns:
- ExoPlayer instance lifecycle (service-owned).
- MediaSession integration.
- Queue/media item management and playback commands.
- Playback state exposed to UI (`playerState()`).
- Notification/session behavior.
- Native diagnostics capture for playback observability.

Media3/MediaSession is the authoritative playback owner. No second MediaSession/player may be introduced.

## 5. Playback & Queue

See [PLAYBACK_AND_QUEUE.md](PLAYBACK_AND_QUEUE.md).

Summary:
- Queue is started via native `playQueue(...)`.
- Auto-next is part of native player progression (protected).
- Sleep-timer pause-at-end logic is synchronized carefully to avoid blocking normal auto-next.
- Flutter receives authoritative state and maps presentation (Play/Pause) from real playback state.

## 6. DSP Architecture (Protected)

See [../AUDIO_ENGINE/README.md](../AUDIO_ENGINE/README.md).

- DSP is implemented natively (`AMusicDspProcessor.kt`) and wired into the playback audio path.
- DSP algorithms/configuration behavior are protected.
- Diagnostics may observe safe state (e.g., volume/transition gain fields in diagnostics) but must not change DSP behavior.

## 7. Playback Diagnostics (Implemented / Evolving)

SENTINEL diagnostics components:
- Native: bounded diagnostic event queue in `PlaybackService.kt`, drained via `MainActivity`.
- Flutter: `lib/diagnostics/*` mapper/recorder/screen/export.
- Current reliability work (Phase 10, local/uncommitted at time of this doc): final drain before export, collection metadata, explicit completeness status.

Diagnostics are local, bounded, sanitized, and non-uploading.

## 8. Error Handling & State Synchronization

- Native player errors are captured as diagnostics events and surfaced through state/error channels.
- Flutter refreshes authoritative state via `getState()` and drains diagnostics during refresh.
- UI playback presentation is derived from authoritative native state (`PlaybackPresentation`), not optimistic fake play state.
- Diagnostics must never control playback.

## 9. Data Flow (Simplified)

```text
User action (Flutter UI)
  -> MethodChannel command (MainActivity)
    -> PlaybackService / ExoPlayer / DSP
      -> Playback state + native diagnostics events
    -> getState / getPlaybackDiagnostics
  -> Flutter state mapping + diagnostics recorder
  -> UI rendering / local report export
```

## 10. Component Status

| Component | Status | Notes |
|---|---|---|
| Flutter library/player UI | Implemented | Core app surfaces present |
| MethodChannel bridge | Implemented | MainActivity player/DSP/settings channels |
| PlaybackService (Media3) | Implemented / Protected | Playback owner |
| Queue/auto-next | Implemented / Protected | Evidence-based investigations ongoing |
| AMusicDspProcessor | Implemented / Protected | No algorithm changes by default |
| SENTINEL diagnostics | Implemented / Partial | Reliability hardening in progress |
| NEXUS companion | Planned | Docs only; no implementation |
| Online music full product | Partial/Planned | Foundation/planning exists; not complete |

## 11. Related Docs
- [Playback & Queue](PLAYBACK_AND_QUEUE.md)
- [../AUDIO_ENGINE/README.md](../AUDIO_ENGINE/README.md)
- [../SENTINEL/README.md](../SENTINEL/README.md)
- [../PROJECT_NEXUS/README.md](../PROJECT_NEXUS/README.md)
- [../PROJECT_MASTER_PLAN/MASTER_PLAN.md](../PROJECT_MASTER_PLAN/MASTER_PLAN.md)
