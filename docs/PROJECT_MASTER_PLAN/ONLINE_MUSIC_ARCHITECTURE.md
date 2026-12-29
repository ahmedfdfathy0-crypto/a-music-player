# Online Music — Architecture (Phase 01 Foundation)

## Status
- Phase: **01 — Architecture, System Design & Foundation**
- State: **FOUNDATION COMPLETE WITH OPEN DECISIONS** (documentation only; no provider integration)
- Baseline: `a2fa17baea116744218da65fa9c17843f1f1954f` (`dsp-verification`)

## 1. Existing Architecture Findings (verified)

### App structure
- Flutter app (`lib/main.dart`, `lib/player/*`, `lib/online_music.dart`).
- Main player UI/state is centralized in `lib/player/player_home_state.dart` (large stateful controller/UI).
- Models/settings are in `lib/app/app_models.dart`.
- Localization is map-based in `lib/main.dart` (`_t()` keys).

### Playback
- Android native playback uses Media3 ExoPlayer/MediaSession in `android/app/src/main/kotlin/com/a/musicplayer/PlaybackService.kt` and `MainActivity.kt`.
- Flutter controls playback via method channel `com.a.musicplayer/player` (`playQueue`, `togglePlay`, `next`, `previous`, `seekTo`, `getState`, etc.).
- Current local queue item is a `Map` with local fields like `id`, `uri`, `title`, `artist`, `album`, `durationMs`, `albumId`.
- `PlaybackService` builds Media3 `MediaItem` from URI and metadata; it also applies DSP audio processor (DSP is closed/frozen).

### Existing Online screen
- `lib/online_music.dart` currently implements `OnlineMusicScreen` focused on Quran recitations (mp3quran/way2quran) + browser shortcuts. It uses `http` and the player channel.
- This is an existing feature and must not be broken; future Online Music should be designed as a separate/expanded subsystem with clear naming and migration path.

### Networking/deps
- `http: ^1.7.0` already present. No Dio/Retrofit.
- No provider SDKs, no auth SDKs, no streaming SDKs added.
- Android permissions/network/security config must be reviewed before any provider integration.

### State/artwork
- Local library state is in-memory in `PlayerHomeState` from MediaStore scan.
- Artwork for local tracks is resolved via album art/cover overrides (`_Artwork`, `_albumArt`).
- Mini Player, Music Island, Now Playing read shared playback state.

## 2. Architectural Goals
- Add online discovery/search/playback **without** changing local library behavior.
- Keep local and online data models/stores separate.
- Reuse existing playback UI/controls/MediaSession where safe.
- Make providers replaceable behind a contract.
- Keep Android resource usage suitable for ordinary devices.

## 3. Proposed Subsystem (logical)
```
lib/online/
  presentation/    # screens/widgets/state adapters
  domain/          # entities, contracts, use-cases/value objects
  data/            # provider DTOs/mappers, repositories, cache, http
  integration/     # playback-source resolver/adapters to existing player channel
```
This is a target structure; actual file placement must follow existing project conventions and be introduced incrementally. No forced big refactor.

## 4. Layer Responsibilities

### Presentation
- Online entry screen, search, results, details, loading/empty/error/retry UI.
- No direct HTTP/JSON parsing.
- Uses domain entities/view models only.

### Domain
- Immutable entities: `OnlineTrack`, `OnlineArtist`, `OnlineAlbum`, `OnlineSearchResult`, `OnlinePlaybackSource`.
- Contracts: `OnlineMusicProvider`, `OnlineCatalogRepository`.
- Use cases: search, get details, resolve playback source.
- No Flutter/UI/imports from provider DTOs.

### Data
- Provider implementations + DTOs + mappers to domain.
- HTTP client wrapper (timeouts, cancellation, headers, error mapping).
- Cache (memory first; disk optional later).
- Normalizes provider errors to domain errors.

### Playback Integration
- Converts a resolved `OnlinePlaybackSource` into the existing player queue/map format **without** pretending it is a local MediaStore file.
- Keeps local queue restore semantics intact.

## 5. Integration Boundaries (must keep)
- Local library (MediaStore/local files) remains source of truth for local music.
- Online results never write to local MediaStore DB.
- Online favorites/playlists (future) must use separate persisted keys/storage namespace from local playlists/favorites.
- Local search (`_normSearch`, `_visible`) remains unchanged unless a confirmed defect.
- DSP engine remains untouched.

## 6. Existing Components Reuse
- Reuse: player method channel, Now Playing/Mini Player/Music Island UI state, existing `http` dependency, existing localization/theme/haptics settings, existing artwork widget patterns (with URL support adapter where needed).
- Do not reuse as-is: local `Track`/MediaStore assumptions (`albumId`, local file URI) for online items.

## 7. Constraints / Risks
- Existing `OnlineMusicScreen` is Quran-specific; renaming/replacing it needs careful UX/product decision.
- Playback service expects URI-playable media items; online streams must be legal, playable, and stable enough.
- No credentials/secrets may be committed.
- Provider terms/licensing/availability vary by region and API.
