# Online Music — Data Models (Phase 01)

## Principle
Online models are **separate** from local library models (`Track` in `lib/main.dart` / local MediaStore rows). No silent conversion of online items into local files.

## Core Models (proposed)

### OnlineTrack
| Field | Type | Notes |
|---|---|---|
| providerId | String | stable provider identity |
| trackId | String | provider track id |
| title | String | display title |
| artists | List<OnlineArtistRef> | at least one when available |
| album | OnlineAlbumRef? | optional |
| artwork | OnlineImageRef? | URL/ref + attribution metadata if required |
| durationMs | int? | nullable |
| explicit | bool? | provider metadata |
| availability | OnlineAvailability | available/unavailable/regionRestricted/unknown |
| playback | OnlinePlaybackDescriptor? | resolvable reference, not raw secret |

### OnlineArtist
- providerId, artistId, name, artwork, genres/metadata (optional).

### OnlineAlbum
- providerId, albumId, title, artists, artwork, releaseDate?, trackCount?, tracks? (detail fetch).

### OnlineSearchResult<T>
- providerId, query, items, nextCursor/offset, total?, requestedAt.

### OnlinePlaybackSource
| Field | Type | Notes |
|---|---|---|
| providerId | String | |
| trackId | String | |
| uri | String | playable HTTPS/media URI returned by permitted resolver |
| headers | Map<String,String>? | only non-secret, if required |
| expiresAt | DateTime? | required when temporary |
| mimeType | String? | optional |
| qualityLabel | String? | optional |

## Identity Rules
- Canonical online identity: `online:{providerId}:{trackId}` (or equivalent namespaced key).
- Never reuse local MediaStore numeric/string IDs as provider IDs.
- Never pass local file paths as online source IDs.

## Mapping to Existing Playback
- Playback integration must create a queue map compatible with current player channel expectations, with explicit source type metadata (e.g. `sourceType=online`, `sourceId`, `providerId`).
- Do not fabricate `albumId` MediaStore semantics for online tracks; use null/0-safe fields and online artwork refs.

## Persistence (future)
- Online favorites/playlists/history use separate storage keys/namespace from local `playlists`/`favorites`.
- Store only stable IDs/metadata allowed by provider terms; do not store temporary stream URLs as permanent playback sources.
