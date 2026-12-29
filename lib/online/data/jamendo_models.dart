import '../domain/online_entities.dart';

class JamendoTrackDto {
  const JamendoTrackDto({
    required this.id,
    required this.name,
    required this.artistId,
    required this.artistName,
    required this.albumId,
    required this.albumName,
    required this.image,
    required this.audio,
    required this.audioDownloadAllowed,
    required this.durationSeconds,
    required this.shareUrl,
    required this.licenseUrl,
  });

  final String id;
  final String name;
  final String artistId;
  final String artistName;
  final String albumId;
  final String albumName;
  final String image;
  final String audio;
  final bool audioDownloadAllowed;
  final int? durationSeconds;
  final String shareUrl;
  final String licenseUrl;

  static JamendoTrackDto? fromJson(Map<String, dynamic> json) {
    final id = _s(json['id']);
    final name = _s(json['name']);
    if (id.isEmpty || name.isEmpty) return null;
    return JamendoTrackDto(
      id: id,
      name: name,
      artistId: _s(json['artist_id']),
      artistName: _s(json['artist_name']),
      albumId: _s(json['album_id']),
      albumName: _s(json['album_name']),
      image: _s(json['image'] ?? json['album_image']),
      audio: _s(json['audio']),
      audioDownloadAllowed: _b(json['audiodownload_allowed']),
      durationSeconds: _i(json['duration']),
      shareUrl: _s(json['shareurl'] ?? json['shorturl']),
      licenseUrl: _s(json['license_ccurl']),
    );
  }

  OnlineTrack toDomain() {
    final artist = artistId.isEmpty && artistName.isEmpty
        ? const <OnlineArtistRef>[]
        : <OnlineArtistRef>[OnlineArtistRef(id: artistId, name: artistName)];
    final album = (albumId.isEmpty && albumName.isEmpty)
        ? null
        : OnlineAlbumRef(id: albumId, name: albumName);
    return OnlineTrack(
      providerId: 'jamendo',
      trackId: id,
      title: name,
      artists: artist,
      album: album,
      artwork: _httpsImage(image),
      durationMs: durationSeconds == null ? null : durationSeconds! * 1000,
      streamUrl: _httpsUrl(audio),
      audioDownloadAllowed: audioDownloadAllowed,
      licenseUrl: _httpsUrl(licenseUrl),
      sourcePageUrl: _httpsUrl(shareUrl),
    );
  }
}

class JamendoArtistDto {
  const JamendoArtistDto({
    required this.id,
    required this.name,
    required this.image,
    required this.website,
    required this.shareUrl,
  });

  final String id;
  final String name;
  final String image;
  final String website;
  final String shareUrl;

  static JamendoArtistDto? fromJson(Map<String, dynamic> json) {
    final id = _s(json['id']);
    final name = _s(json['name']);
    if (id.isEmpty || name.isEmpty) return null;
    return JamendoArtistDto(
      id: id,
      name: name,
      image: _s(json['image']),
      website: _s(json['website']),
      shareUrl: _s(json['shareurl'] ?? json['shorturl']),
    );
  }

  OnlineArtist toDomain() {
    return OnlineArtist(
      providerId: 'jamendo',
      artistId: id,
      name: name,
      artwork: _httpsImage(image),
      website: _httpsUrl(website),
      sourcePageUrl: _httpsUrl(shareUrl),
    );
  }
}

class JamendoAlbumDto {
  const JamendoAlbumDto({
    required this.id,
    required this.name,
    required this.artistId,
    required this.artistName,
    required this.image,
    required this.releaseDate,
    required this.shareUrl,
  });

  final String id;
  final String name;
  final String artistId;
  final String artistName;
  final String image;
  final String releaseDate;
  final String shareUrl;

  static JamendoAlbumDto? fromJson(Map<String, dynamic> json) {
    final id = _s(json['id']);
    final name = _s(json['name']);
    if (id.isEmpty || name.isEmpty) return null;
    return JamendoAlbumDto(
      id: id,
      name: name,
      artistId: _s(json['artist_id']),
      artistName: _s(json['artist_name']),
      image: _s(json['image']),
      releaseDate: _s(json['releasedate']),
      shareUrl: _s(json['shareurl'] ?? json['shorturl']),
    );
  }

  OnlineAlbum toDomain() {
    final artist = artistId.isEmpty && artistName.isEmpty
        ? const <OnlineArtistRef>[]
        : <OnlineArtistRef>[OnlineArtistRef(id: artistId, name: artistName)];
    return OnlineAlbum(
      providerId: 'jamendo',
      albumId: id,
      title: name,
      artists: artist,
      artwork: _httpsImage(image),
      releaseDate: releaseDate.isEmpty ? null : releaseDate,
      sourcePageUrl: _httpsUrl(shareUrl),
    );
  }
}

String _s(dynamic value) => value == null ? '' : '$value'.trim();

int? _i(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(_s(value));
}

bool _b(dynamic value) {
  if (value is bool) return value;
  final s = _s(value).toLowerCase();
  return s == 'true' || s == '1';
}

String? _httpsUrl(String raw) {
  final v = raw.trim();
  if (v.isEmpty) return null;
  final uri = Uri.tryParse(v);
  if (uri == null || uri.scheme.toLowerCase() != 'https') return null;
  return uri.toString();
}

OnlineImageRef? _httpsImage(String raw) {
  final url = _httpsUrl(raw);
  if (url == null) return null;
  return OnlineImageRef(url: url);
}
