import '../domain/online_entities.dart';
import '../domain/online_errors.dart';
import '../domain/online_repository.dart';
import 'jamendo_api_client.dart';
import 'jamendo_config.dart';
import 'jamendo_models.dart';

class JamendoProvider implements OnlineMusicRepository {
  JamendoProvider({JamendoConfig? config, JamendoApiClient? client})
    : config = config ?? JamendoConfig.fromEnvironment(),
      _client =
          client ??
          JamendoApiClient(config: config ?? JamendoConfig.fromEnvironment());

  final JamendoConfig config;
  final JamendoApiClient _client;

  @override
  String get providerId => 'jamendo';

  @override
  String get displayName => 'Jamendo';

  @override
  OnlineProviderCapabilities get capabilities =>
      const OnlineProviderCapabilities(
        searchTracks: true,
        searchArtists: true,
        searchAlbums: true,
        trackDetails: false,
        artistDetails: false,
        albumDetails: false,
        // Playback source can be resolved only when owner confirms permissions/terms.
        streamPlayback: false,
        artwork: true,
        pagination: true,
        requiresEndUserAuth: false,
      );

  @override
  Future<OnlineSearchResult<OnlineTrack>> searchTracks(
    OnlineSearchRequest request,
  ) async {
    final q = request.query.trim();
    if (q.isEmpty) {
      return OnlineSearchResult(
        providerId: providerId,
        query: q,
        items: const [],
        offset: 0,
        limit: request.limit,
      );
    }
    final json = await _client.getJson('/tracks/', {
      'limit': '${_limit(request.limit)}',
      'offset': '${_offset(request.offset)}',
      'search': q,
      'imagesize': '300',
      'audioformat': 'mp32',
      'include': 'musicinfo',
      'groupby': 'artist_id',
    });
    final items = _mapResults(json, JamendoTrackDto.fromJson)
        .map((e) => e.toDomain())
        .where((e) => e.trackId.isNotEmpty && e.title.isNotEmpty)
        .toList();
    return _result(request, items, json);
  }

  @override
  Future<OnlineSearchResult<OnlineArtist>> searchArtists(
    OnlineSearchRequest request,
  ) async {
    final q = request.query.trim();
    if (q.isEmpty) {
      return OnlineSearchResult(
        providerId: providerId,
        query: q,
        items: const [],
        offset: 0,
        limit: request.limit,
      );
    }
    final json = await _client.getJson('/artists/', {
      'limit': '${_limit(request.limit)}',
      'offset': '${_offset(request.offset)}',
      'namesearch': q,
    });
    final items = _mapResults(json, JamendoArtistDto.fromJson)
        .map((e) => e.toDomain())
        .where((e) => e.artistId.isNotEmpty && e.name.isNotEmpty)
        .toList();
    return _result(request, items, json);
  }

  @override
  Future<OnlineSearchResult<OnlineAlbum>> searchAlbums(
    OnlineSearchRequest request,
  ) async {
    final q = request.query.trim();
    if (q.isEmpty) {
      return OnlineSearchResult(
        providerId: providerId,
        query: q,
        items: const [],
        offset: 0,
        limit: request.limit,
      );
    }
    final json = await _client.getJson('/albums/', {
      'limit': '${_limit(request.limit)}',
      'offset': '${_offset(request.offset)}',
      'namesearch': q,
      'imagesize': '300',
    });
    final items = _mapResults(json, JamendoAlbumDto.fromJson)
        .map((e) => e.toDomain())
        .where((e) => e.albumId.isNotEmpty && e.title.isNotEmpty)
        .toList();
    return _result(request, items, json);
  }

  @override
  Future<OnlinePlaybackSource> resolvePlaybackSource(OnlineTrack track) async {
    // Permission gate: do not enable playback until owner confirms Jamendo terms
    // compliance for this app's use case (attribution/commercial status/rights).
    if (track.providerId != providerId) {
      throw const OnlineException(
        OnlineErrorKind.unsupportedOperation,
        'Track provider does not match Jamendo.',
      );
    }
    final url = track.streamUrl;
    if (url == null || url.isEmpty) {
      throw const OnlineException(
        OnlineErrorKind.notFound,
        'No permitted stream URL is available for this track.',
      );
    }
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme.toLowerCase() != 'https') {
      throw const OnlineException(
        OnlineErrorKind.invalidResponse,
        'Track stream URL is invalid or insecure.',
      );
    }
    // Return a source object for future approved integration; UI must not
    // auto-play without owner-confirmed permission.
    return OnlinePlaybackSource(
      providerId: providerId,
      trackId: track.trackId,
      uri: uri.toString(),
      mimeType: 'audio/mpeg',
    );
  }

  List<T> _mapResults<T>(
    Map<String, dynamic> json,
    T? Function(Map<String, dynamic>) map,
  ) {
    final raw = json['results'];
    if (raw is! List) return const [];
    final out = <T>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final mapped = map(item.map((k, v) => MapEntry('$k', v)));
      if (mapped != null) out.add(mapped);
    }
    return out;
  }

  OnlineSearchResult<T> _result<T>(
    OnlineSearchRequest request,
    List<T> items,
    Map<String, dynamic> json,
  ) {
    final headers = json['headers'];
    int? total;
    if (headers is Map) {
      final c = headers['results_fullcount'] ?? headers['results_count'];
      if (c is num) total = c.toInt();
      if (c is String) total = int.tryParse(c);
    }
    return OnlineSearchResult<T>(
      providerId: providerId,
      query: request.query.trim(),
      items: items,
      offset: _offset(request.offset),
      limit: _limit(request.limit),
      total: total,
    );
  }

  int _limit(int requested) {
    final max = config.maxLimit;
    if (requested < 1) return config.defaultLimit;
    if (requested > max) return max;
    return requested;
  }

  int _offset(int requested) => requested < 0 ? 0 : requested;

  void dispose() => _client.close();
}
