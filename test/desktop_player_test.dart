import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:a_music_player/desktop/desktop_library.dart';
import 'package:a_music_player/desktop/desktop_player.dart';
import 'package:a_music_player/desktop/desktop_settings.dart';

void main() {
  DesktopPlayer newPlayer() =>
      DesktopPlayer(DesktopLibrary(DesktopSettings()));

  Map<String, dynamic> track(String id) => <String, dynamic>{
        'id': id,
        'title': id.toUpperCase(),
        'artist': 'Artist',
        'uri': 'file:///$id.mp3',
        'durationMs': 1000,
      };

  test('removing an entry before the current one shifts the index with it',
      () async {
    final player = newPlayer();
    await player.handle(MethodCall('playQueue', {
      'tracks': [for (final id in ['a', 'b', 'c', 'd']) track(id)],
      'index': 0,
    }));

    // Move the current track A from 0 to 2: queue [b, c, a, d], index 2.
    await player.handle(const MethodCall('moveInQueue', {'from': 0, 'to': 2}));
    var state = await player.handle(const MethodCall('getState')) as Map;
    expect(state['trackId'], 'a');

    // Removing B must leave the index on A (2 -> 1). Clamping alone would
    // leave it at 2, i.e. on D (D7).
    await player.handle(const MethodCall('removeFromQueue', 0));
    state = await player.handle(const MethodCall('getState')) as Map;
    expect(state['trackId'], 'a');
    final queue = await player.handle(const MethodCall('getQueue')) as List;
    expect(queue.map((t) => (t as Map)['id']), ['c', 'a', 'd']);
  });

  test('playNext inserts right after the current track', () async {
    final player = newPlayer();
    for (final id in ['a', 'b']) {
      await player.handle(MethodCall('playNext', {'track': track(id)}));
    }
    await player.handle(MethodCall('playNext', {'track': track('x')}));
    final queue = await player.handle(const MethodCall('getQueue')) as List;
    expect(queue.map((t) => (t as Map)['id']), ['a', 'x', 'b']);
  });

  group('reorderQueueByUri', () {
    final queue = <Map<String, dynamic>>[
      {'id': 'a1', 'uri': 'a.mp3'},
      {'id': 'b', 'uri': 'b.mp3'},
      {'id': 'a2', 'uri': 'a.mp3'},
    ];

    test('follows the shuffled playlist order', () {
      final reordered = reorderQueueByUri(queue, ['a.mp3', 'a.mp3', 'b.mp3']);
      expect(reordered?.map((t) => t['id']), ['a1', 'a2', 'b']);
    });

    test('refuses a list that is not a pure reorder', () {
      expect(reorderQueueByUri(queue, ['a.mp3', 'c.mp3', 'b.mp3']), isNull);
      expect(reorderQueueByUri(queue, ['a.mp3']), isNull);
    });
  });
}
