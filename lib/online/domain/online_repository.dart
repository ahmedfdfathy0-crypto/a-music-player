import 'online_entities.dart';

abstract class OnlineMusicRepository {
  String get providerId;
  String get displayName;
  OnlineProviderCapabilities get capabilities;

  Future<OnlineSearchResult<OnlineTrack>> searchTracks(
    OnlineSearchRequest request,
  );
  Future<OnlineSearchResult<OnlineArtist>> searchArtists(
    OnlineSearchRequest request,
  );
  Future<OnlineSearchResult<OnlineAlbum>> searchAlbums(
    OnlineSearchRequest request,
  );

  Future<OnlinePlaybackSource> resolvePlaybackSource(OnlineTrack track);
}
