import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:a_music_player/main.dart';

void main() {
  group('AppSettings library state persistence', () {
    test('favorites round-trip through toMap/fromMap', () {
      final app = const AppSettings().copyWith(favorites: {'a', 'b'});
      final restored = AppSettings.fromMap(app.toMap());
      expect(restored.favorites, containsAll(<String>{'a', 'b'}));
      expect(restored.favorites.length, 2);
    });

    test('missing favorites defaults to empty set', () {
      final restored = AppSettings.fromMap(<dynamic, dynamic>{});
      expect(restored.favorites, isEmpty);
    });

    test('playlists round-trip preserves name and ids order', () {
      final playlists = [
        {
          'name': 'Road',
          'ids': ['t2', 't1']
        }
      ];
      final app = const AppSettings().copyWith(playlists: jsonEncode(playlists));
      final restored = AppSettings.fromMap(app.toMap());
      final decoded = jsonDecode(restored.playlists) as List<dynamic>;
      expect(decoded, hasLength(1));
      final p = Map<String, dynamic>.from(decoded.first as Map);
      expect(p['name'], 'Road');
      expect(List<String>.from(p['ids'] as List), ['t2', 't1']);
    });

    test('corrupted playlists JSON does not break AppSettings parsing', () {
      final restored = AppSettings.fromMap(<dynamic, dynamic>{'playlists': '{bad'});
      expect(restored.playlists, '{bad');
      // Consumer must decode defensively; AppSettings itself remains constructable.
      expect(restored.favorites, isEmpty);
    });

    test('namedQueues round-trip preserves payload', () {
      final queues = [
        {
          'name': 'Morning',
          'tracks': [
            {'id': 'x', 'title': 'X'}
          ]
        }
      ];
      final app = const AppSettings().copyWith(namedQueues: jsonEncode(queues));
      final restored = AppSettings.fromMap(app.toMap());
      final decoded = jsonDecode(restored.namedQueues) as List<dynamic>;
      final q = Map<String, dynamic>.from(decoded.first as Map);
      expect(q['name'], 'Morning');
      expect((q['tracks'] as List).length, 1);
    });
  });
}
