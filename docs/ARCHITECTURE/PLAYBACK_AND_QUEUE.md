# Playback & Queue Architecture

## Scope
This document describes the current playback/queue design at a high level. It is evidence-oriented and avoids claiming unresolved runtime bugs as fixed.

## Playback Owner (Implemented, Protected)

- **Owner:** `PlaybackService.kt` (Android MediaSessionService + ExoPlayer).
- **UI role:** Flutter sends commands and renders authoritative state.
- **Invariant:** no second playback engine, queue owner, or MediaSession.

## Command / State Path

1. Flutter UI invokes MethodChannel commands (`playQueue`, `togglePlay`, seek/next/previous, etc.).
2. `MainActivity` forwards commands to `PlaybackService` / player.
3. `PlaybackService` executes playback actions.
4. Flutter polls/reads `getState()` and maps UI via authoritative state.
5. Flutter drains playback diagnostics (`getPlaybackDiagnostics`) during refresh.

## Queue Model

- Queue items are built from track rows (MediaStore/local library metadata) and mapped to Media3 media items.
- `playQueue(rows, startIndex)` sets media items, prepares, and starts playback.
- Queue restore/save behavior exists in service (bounded to app state; no destructive media deletion).

## Auto-Next / End-of-Track (Protected)

- Player is initialized with `pauseAtEndOfMediaItems = false` so normal auto-next is not blocked.
- `syncPauseAtEndForSleep()` only enables pause-at-end for sleep-timer modes (end of track / after tracks / album boundary conditions).
- Sleep expiry clears sleep flags, pauses as required by timer semantics, restores volume, and resyncs pause-at-end.

Any change to this area requires playback guards + device evidence.

## State Mapping

Flutter presentation uses authoritative fields from native state:
- `isPlaying`
- `playWhenReady`
- `playbackState`
- `playbackSuppressionReason`
- `hasQueue`

`PlaybackPresentation` maps these to Play/Pause/buffering UI. This avoids optimistic play/pause UI drift.

## Diagnostics Touchpoints

Native listener-driven diagnostics record events such as:
- `media_item_transition`
- `playback_state_changed`
- `play_when_ready_changed`
- `is_playing_changed`
- `playback_suppression_changed`
- `position_discontinuity` (Phase 07)
- `audio_session_changed` (Phase 07)
- `player_error`

Diagnostics are observer-only and must not alter playback behavior.

## Known Risk Areas (Evidence-First)

- Auto-next silent-output/state divergence (historical investigation, root cause unconfirmed).
- Device-specific end/stop/advance anomalies require raw diagnostic timelines and device context.
- Background/foreground lifecycle affects diagnostics drain timing (Phase 10 improves export-time final drain).

## Protection Rules

Do not, without explicit authorization and evidence:
- change DSP algorithms
- change playback/queue/auto-next semantics
- change audio focus/Media3 configuration
- introduce a second player/queue/session owner
- claim fix without device/runtime validation
