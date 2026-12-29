enum OnlineSourceType { local, online }

class OnlineProviderCapabilities {
  const OnlineProviderCapabilities({
    this.searchTracks = false,
    this.searchArtists = false,
    this.searchAlbums = false,
    this.trackDetails = false,
    this.artistDetails = false,
    this.albumDetails = false,
    this.streamPlayback = false,
    this.artwork = false,
    this.pagination = false,
    this.requiresEndUserAuth = false,
  });

  final bool searchTracks;
  final bool searchArtists;
  final bool searchAlbums;
  final bool trackDetails;
  final bool artistDetails;
  final bool albumDetails;
  final bool streamPlayback;
  final bool artwork;
  final bool pagination;
  final bool requiresEndUserAuth;
}

class OnlineSearchRequest {
  const OnlineSearchRequest({
    required this.query,
    this.limit = 20,
    this.offset = 0,
  });

  final String query;
  final int limit;
  final int offset;
}

class OnlineSearchResult<T> {
  const OnlineSearchResult({
    required this.providerId,
    required this.query,
    required this.items,
    required this.offset,
    required this.limit,
    this.total,
  });

  final String providerId;
  final String query;
  final List<T> items;
  final int offset;
  final int limit;
  final int? total;
}

class OnlineImageRef {
  const OnlineImageRef({required this.url});

  final String url;
}

class OnlineArtistRef {
  const OnlineArtistRef({required this.id, required this.name});

  final String id;
  final String name;
}

class OnlineAlbumRef {
  const OnlineAlbumRef({required this.id, required this.name});

  final String id;
  final String name;
}

class OnlineTrack {
  const OnlineTrack({
    required this.providerId,
    required this.trackId,
    required this.title,
    required this.artists,
    this.album,
    this.artwork,
    this.durationMs,
    this.streamUrl,
    this.audioDownloadAllowed = false,
    this.licenseUrl,
    this.sourcePageUrl,
  });

  final String providerId;
  final String trackId;
  final String title;
  final List<OnlineArtistRef> artists;
  final OnlineAlbumRef? album;
  final OnlineImageRef? artwork;
  final int? durationMs;
  final String? streamUrl;
  final bool audioDownloadAllowed;
  final String? licenseUrl;
  final String? sourcePageUrl;

  String get canonicalId => 'online:$providerId:$trackId';
  String get primaryArtist => artists.isEmpty ? '' : artists.first.name;
}

class OnlineArtist {
  const OnlineArtist({
    required this.providerId,
    required this.artistId,
    required this.name,
    this.artwork,
    this.website,
    this.sourcePageUrl,
  });

  final String providerId;
  final String artistId;
  final String name;
  final OnlineImageRef? artwork;
  final String? website;
  final String? sourcePageUrl;

  String get canonicalId => 'online:$providerId:$artistId';
}

class OnlineAlbum {
  const OnlineAlbum({
    required this.providerId,
    required this.albumId,
    required this.title,
    required this.artists,
    this.artwork,
    this.releaseDate,
    this.trackCount,
    this.sourcePageUrl,
  });

  final String providerId;
  final String albumId;
  final String title;
  final List<OnlineArtistRef> artists;
  final OnlineImageRef? artwork;
  final String? releaseDate;
  final int? trackCount;
  final String? sourcePageUrl;

  String get canonicalId => 'online:$providerId:$albumId';
  String get primaryArtist => artists.isEmpty ? '' : artists.first.name;
}

class OnlinePlaybackSource {
  const OnlinePlaybackSource({
    required this.providerId,
    required this.trackId,
    required this.uri,
    this.mimeType,
    this.expiresAt,
  });

  final String providerId;
  final String trackId;
  final String uri;
  final String? mimeType;
  final DateTime? expiresAt;
}
