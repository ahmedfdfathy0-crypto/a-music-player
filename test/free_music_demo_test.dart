import 'dart:io';

import 'package:a_music_player/free_music_demo.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.a.musicplayer/player');
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('NativePlaybackBridge sends the exact playQueue contract', () async {
    const track = UnifiedTrack(
      id: 'audius:abc',
      source: 'Audius',
      sourcePriority: 10,
      title: 'Track',
      artist: 'Artist',
      album: 'Album',
      streamUrl: 'https://api.audius.co/v1/tracks/abc/stream?app_name=AMusicPlayer',
      licenseKind: LicenseKind.artistUpload,
      licenseName: 'رفع الفنان على Audius',
    );

    await NativePlaybackBridge().playQueue([track], index: 0);

    expect(calls, hasLength(1));
    expect(calls.single.method, 'playQueue');
    final args = calls.single.arguments as Map<Object?, Object?>;
    expect(args['index'], 0);
    final rows = args['tracks'] as List<Object?>;
    expect(rows, hasLength(1));
    expect(rows.single, {
      'id': 'audius:abc',
      'uri': 'https://api.audius.co/v1/tracks/abc/stream?app_name=AMusicPlayer',
      'title': 'Track',
      'artist': 'Artist',
      'album': 'Album',
      'albumId': -1,
    });
  });

  test('the sample catalogue keeps stream and license data', () async {
    final json = await File('docs/catalog.json').readAsString();
    final tracks = await CustomJsonSource(loader: () async => json).search('', limit: 50);

    expect(tracks, isNotEmpty);
    for (final track in tracks) {
      expect(track.streamUrl, startsWith('https://'));
      expect(track.licenseKind, isNot(LicenseKind.unknown));
      expect(track.licenseUrl, isNotNull);
      expect(track.attribution, isNotNull);
      expect(track.sourcePageUrl, isNotNull);
    }
  });

  test('aggregator starts with the custom catalogue then Audius', () {
    final aggregator = FreeMusicAggregator();

    expect(aggregator.sources.first, isA<CustomJsonSource>());
    expect(aggregator.sources[1], isA<AudiusSource>());
    expect(aggregator.sources.whereType<JamendoSource>(), isNotEmpty);
    expect(aggregator.sources.whereType<FreesoundSource>(), isNotEmpty);
    expect(aggregator.sources.whereType<ArchiveSource>(), isNotEmpty);
  });

  test('sources without an API key return empty instead of throwing', () async {
    if (Config.jamendoClientId.startsWith('PUT_')) {
      expect(await JamendoSource().search('jazz'), isEmpty);
    }
    if (Config.freesoundToken.startsWith('PUT_')) {
      expect(await FreesoundSource().search('rain'), isEmpty);
    }
  });
}
