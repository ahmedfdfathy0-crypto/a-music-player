# Online Music — Playback Integration Design (Phase 01)

## Goal
Allow future online tracks to play through the existing A Music playback experience without creating a second player, second MediaSession, or DSP changes.

## Existing Playback (verified)
- Flutter sends commands via `com.a.musicplayer/player` (`playQueue`, `play`, toggle/next/prev/seek, queue operations).
- Android `PlaybackService` (Media3 ExoPlayer + MediaSession) builds `MediaItem`s from queue maps and plays URIs.
- DSP processor is attached in `PlaybackService` and is **frozen**.

## Integration Strategy
1. **Resolve permitted source** via provider data layer (future) -> `OnlinePlaybackSource`.
2. **Adapt to queue map** for existing player channel.
3. **Play through existing channel/service** (`playQueue`/`play` as appropriate).
4. **Display metadata/artwork** in existing Now Playing/Mini Player/Music Island using existing state, with safe fallback for online artwork (URL) where supported.

## Queue/State Contract (proposed extension)
Add explicit, backward-compatible fields to queue/state maps:
- `sourceType`: `local` | `online` (default local when absent)
- `providerId`: string?
- `sourceId`: stable online id (`providerId:trackId`)
- `artworkUrl`: string? (for online artwork)
- `canonicalId`: namespaced id for dedupe/history

Rules:
- Local items keep existing `id`/`uri`/`albumId` behavior unchanged.
- Online items must not use MediaStore `id` as provider identity.
- Queue restore must ignore/handle expired online playback sources safely.

## Playback Source Handling
- Never persist temporary signed stream URLs as permanent items.
- Resolve/refresh source at play time when required.
- If source expired/unavailable: show localized error and keep local playback unaffected.

## Isolation Rules
- No changes to `AMusicDspProcessor.kt`.
- No second ExoPlayer/MediaSession instance.
- No mixing of online IDs into local favorites/playlists storage keys.
- Local file deletion/scan logic unaffected.

## Risks to Validate Before Implementation
- Android service support for remote HTTPS URIs and headers in all target cases.
- Artwork loading path for remote URLs in existing Flutter UI.
- Queue restoration behavior when online source is expired.
- Background playback/notification metadata for online items.
