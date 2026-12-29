# Online Music — Provider Spec (Phase 01)

## Goal
Define a provider-independent contract so future officially supported sources can be added without rewriting UI or playback.

## Provider Selection Rules (mandatory)
- Use only **officially supported APIs** or explicitly permitted access methods.
- Verify provider terms, licensing, attribution, rate limits, region rules, and playback/download permissions before integration.
- Do not use unofficial scraping, DRM circumvention, access-control bypass, or private credentials embedded in source.
- Do not implement permanent download/storage of copyrighted streams unless explicitly authorized.

## Proposed Contract (domain-level)
```dart
abstract class OnlineMusicProvider {
  String get id;                 // stable internal id, e.g. "provider_x"
  String get displayName;
  OnlineProviderCapabilities get capabilities;

  Future<OnlineSearchResult<OnlineTrack>> searchTracks(OnlineSearchRequest req, {CancellationToken? cancel});
  Future<OnlineSearchResult<OnlineArtist>> searchArtists(OnlineSearchRequest req, {CancellationToken? cancel});
  Future<OnlineSearchResult<OnlineAlbum>> searchAlbums(OnlineSearchRequest req, {CancellationToken? cancel});

  Future<OnlineTrack> getTrack(String trackId, {CancellationToken? cancel});
  Future<OnlineArtist> getArtist(String artistId, {CancellationToken? cancel});
  Future<OnlineAlbum> getAlbum(String albumId, {CancellationToken? cancel});

  Future<OnlinePlaybackSource> resolvePlaybackSource(String trackId, {CancellationToken? cancel});
}
```
(Shape is illustrative; final Dart code must match project conventions.)

## Capabilities
```text
OnlineProviderCapabilities
- searchTracks/searchArtists/searchAlbums
- trackDetails/artistDetails/albumDetails
- streamPlayback
- artwork
- pagination
- authenticatedAccessRequired
- regionRestricted
- downloadableContent (only if explicitly permitted)
```

## Request/Response Rules
- `OnlineSearchRequest`: query, limit, offset/cursor, market/locale optional.
- `OnlineSearchResult`: items, nextCursor/offset, total (nullable), providerId.
- All DTOs mapped to immutable domain models.
- Provider-specific fields stay in data layer.

## Error Normalization
Domain errors:
- `Offline`
- `Timeout`
- `RateLimited`
- `Unauthorized` (if auth required)
- `NotFound`
- `RegionUnavailable`
- `ProviderUnavailable`
- `InvalidResponse`
- `UnsupportedOperation`
- `Cancelled`

UI receives domain errors only, never raw HTTP/provider exceptions.

## Safety
- HTTPS only.
- Timeouts required.
- Cancel obsolete search requests.
- Validate response shape before mapping.
- No secrets/tokens in logs.
- No hardcoded API keys in source; use approved config/secrets mechanism.
