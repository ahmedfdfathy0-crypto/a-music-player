import 'package:flutter_test/flutter_test.dart';

import 'package:a_music_player/online/data/jamendo_config.dart';
import 'package:a_music_player/online/data/jamendo_models.dart';
import 'package:a_music_player/online/data/jamendo_provider.dart';
import 'package:a_music_player/online/domain/online_entities.dart';
import 'package:a_music_player/online/domain/online_errors.dart';

void main() {
  group('Jamendo DTO parsing', () {
    test('maps track json to domain model', () {
      final dto = JamendoTrackDto.fromJson(const {
        'id': '123',
        'name': 'Test Song',
        'artist_id': '77',
        'artist_name': 'Artist',
        'album_id': '55',
        'album_name': 'Album',
        'image': 'https://img.example/cover.jpg',
        'audio': 'https://audio.example/track.mp3',
        'audiodownload_allowed': false,
        'duration': 120,
        'shareurl': 'https://www.jamendo.com/track/123',
        'license_ccurl': 'http://creativecommons.org/licenses/by/3.0/',
      });
      expect(dto, isNotNull);
      final track = dto!.toDomain();
      expect(track.providerId, 'jamendo');
      expect(track.trackId, '123');
      expect(track.canonicalId, 'online:jamendo:123');
      expect(track.title, 'Test Song');
      expect(track.primaryArtist, 'Artist');
      expect(track.album?.name, 'Album');
      expect(track.artwork?.url, 'https://img.example/cover.jpg');
      expect(track.streamUrl, 'https://audio.example/track.mp3');
      expect(track.durationMs, 120000);
      expect(track.audioDownloadAllowed, isFalse);
      expect(track.licenseUrl, isNull); // non-https rejected
      expect(track.sourcePageUrl, 'https://www.jamendo.com/track/123');
    });

    test('returns null for invalid track missing required fields', () {
      expect(JamendoTrackDto.fromJson(const {'id': '', 'name': 'x'}), isNull);
      expect(JamendoTrackDto.fromJson(const {'id': '1', 'name': ''}), isNull);
    });

    test('maps artist and album DTOs safely', () {
      final artist = JamendoArtistDto.fromJson(const {
        'id': '9',
        'name': 'Someone',
        'image': 'https://img.example/a.jpg',
        'website': 'https://example.com',
        'shareurl': 'https://www.jamendo.com/artist/9',
      })!.toDomain();
      expect(artist.canonicalId, 'online:jamendo:9');
      expect(artist.artwork?.url, 'https://img.example/a.jpg');

      final album = JamendoAlbumDto.fromJson(const {
        'id': '5',
        'name': 'An Album',
        'artist_id': '9',
        'artist_name': 'Someone',
        'image': 'https://img.example/al.jpg',
        'releasedate': '2020-01-01',
        'shareurl': 'https://www.jamendo.com/album/5',
      })!.toDomain();
      expect(album.canonicalId, 'online:jamendo:5');
      expect(album.primaryArtist, 'Someone');
      expect(album.releaseDate, '2020-01-01');
    });

    test('rejects insecure URLs', () {
      final dto = JamendoTrackDto.fromJson(const {
        'id': '1',
        'name': 'X',
        'artist_id': '2',
        'artist_name': 'A',
        'album_id': '3',
        'album_name': 'B',
        'image': 'http://img.example/cover.jpg',
        'audio': 'http://audio.example/track.mp3',
        'audiodownload_allowed': true,
        'duration': 1,
        'shareurl': 'http://www.jamendo.com/track/1',
        'license_ccurl': 'http://creativecommons.org/licenses/by/3.0/',
      })!.toDomain();
      expect(dto.artwork, isNull);
      expect(dto.streamUrl, isNull);
      expect(dto.sourcePageUrl, isNull);
    });
  });

  group('Jamendo provider guards', () {
    test('missing config throws missingConfiguration', () async {
      final provider = JamendoProvider(
        config: const JamendoConfig(clientId: ''),
      );
      expect(
        () => provider.searchTracks(const OnlineSearchRequest(query: 'piano')),
        throwsA(
          isA<OnlineException>().having(
            (e) => e.kind,
            'kind',
            OnlineErrorKind.missingConfiguration,
          ),
        ),
      );
    });

    test('empty query returns empty result without calling API', () async {
      final provider = JamendoProvider(
        config: const JamendoConfig(clientId: ''),
      ); // missing but should not be used
      final result = await provider.searchTracks(
        const OnlineSearchRequest(query: '   '),
      );
      expect(result.items, isEmpty);
      expect(result.query, '');
    });

    test('playback source rejects non-jamendo provider', () async {
      final provider = JamendoProvider(
        config: const JamendoConfig(clientId: 'test'),
      );
      const track = OnlineTrack(
        providerId: 'other',
        trackId: '1',
        title: 'x',
        artists: [],
      );
      expect(
        () => provider.resolvePlaybackSource(track),
        throwsA(
          isA<OnlineException>().having(
            (e) => e.kind,
            'kind',
            OnlineErrorKind.unsupportedOperation,
          ),
        ),
      );
    });

    test('playback source rejects missing/invalid URL', () async {
      final provider = JamendoProvider(
        config: const JamendoConfig(clientId: 'test'),
      );
      const track = OnlineTrack(
        providerId: 'jamendo',
        trackId: '1',
        title: 'x',
        artists: [],
        streamUrl: 'http://bad',
      );
      expect(
        () => provider.resolvePlaybackSource(track),
        throwsA(
          isA<OnlineException>().having(
            (e) => e.kind,
            'kind',
            OnlineErrorKind.invalidResponse,
          ),
        ),
      );
    });

    test('playback source returns HTTPS source when present', () async {
      final provider = JamendoProvider(
        config: const JamendoConfig(clientId: 'test'),
      );
      const track = OnlineTrack(
        providerId: 'jamendo',
        trackId: '1',
        title: 'x',
        artists: [],
        streamUrl: 'https://audio.example/track.mp3',
      );
      final source = await provider.resolvePlaybackSource(track);
      expect(source.uri, 'https://audio.example/track.mp3');
      expect(source.providerId, 'jamendo');
      expect(source.trackId, '1');
    });
  });
}
