import 'package:flutter_test/flutter_test.dart';

import 'package:a_music_player/main.dart';

Track track(String id,
    {String title = 'T', String artist = 'A', String album = 'Al', int durationMs = 0, int dateAdded = 0}) =>
    Track(
      id: id,
      title: title,
      artist: artist,
      uri: 'file:///$id',
      durationMs: durationMs,
      album: album,
      dateAdded: dateAdded,
    );

void main() {
  group('trackMatchesSearchQuery', () {
    final t = track('a', title: 'Bohemian Rhapsody', artist: 'Queen', album: 'Greatest');

    test('empty query matches all tracks', () {
      expect(trackMatchesSearchQuery('', t), isTrue);
    });

    test('matches title, artist and album', () {
      expect(trackMatchesSearchQuery('bohemian', t), isTrue);
      expect(trackMatchesSearchQuery('queen', t), isTrue);
      expect(trackMatchesSearchQuery('greatest', t), isTrue);
    });

    test('Arabic normalization applies to query and track fields', () {
      final ar = track('b', title: 'محمه', artist: 'فنان', album: 'ألبوم');
      expect(trackMatchesSearchQuery('محمه', ar), isTrue);
      expect(trackMatchesSearchQuery('فنان', ar), isTrue);
      expect(trackMatchesSearchQuery('ألبوم', ar), isTrue);
    });

    test('non-matching query excludes the track', () {
      expect(trackMatchesSearchQuery('zzz', t), isFalse);
    });
  });

  group('compareTracksForSortMode', () {
    final a = track('a', title: 'A', artist: 'Zed', album: 'Zed', durationMs: 100, dateAdded: 1);
    final b = track('b', title: 'B', artist: 'Alpha', album: 'Alpha', durationMs: 200, dateAdded: 2);

    test('sort mode 1 orders by artist ascending (Alpha before Zed)', () {
      expect(compareTracksForSortMode(a, b, 1), greaterThan(0));
      expect(compareTracksForSortMode(b, a, 1), lessThan(0));
    });

    test('sort mode 2 orders by album ascending (Alpha before Zed)', () {
      expect(compareTracksForSortMode(a, b, 2), greaterThan(0));
    });

    test('sort mode 3 orders by duration descending (B before A)', () {
      expect(compareTracksForSortMode(a, b, 3), greaterThan(0));
    });

    test('sort mode 4 orders by dateAdded descending (B before A)', () {
      expect(compareTracksForSortMode(a, b, 4), greaterThan(0));
    });

    test('sort mode 5 orders by rating descending', () {
      expect(compareTracksForSortMode(a, b, 5, ratings: {'a': 1, 'b': 5}), greaterThan(0));
    });

    test('sort mode 6 orders by play count descending', () {
      expect(compareTracksForSortMode(a, b, 6, playCounts: {'a': 1, 'b': 5}), greaterThan(0));
    });

    test('sort mode 7 orders by recency (A before B)', () {
      final recent = <Map<String, dynamic>>[{'id': 'a'}];
      expect(compareTracksForSortMode(a, b, 7, recent: recent), lessThan(0));
    });

    test('default orders by title ascending', () {
      expect(compareTracksForSortMode(a, b, 99), lessThan(0));
    });
  });

  group('trackPassesLibraryFilter', () {
    final x = track('x');
    final y = track('y');

    test('filter 0 (All) passes everything', () {
      expect(trackPassesLibraryFilter(0, x), isTrue);
      expect(trackPassesLibraryFilter(0, y), isTrue);
    });

    test('filter 1 (Favorites) requires membership', () {
      expect(trackPassesLibraryFilter(1, x, favorites: {'x'}), isTrue);
      expect(trackPassesLibraryFilter(1, y, favorites: {'x'}), isFalse);
    });

    test('filter 2 (Recently played) requires membership', () {
      expect(trackPassesLibraryFilter(2, x, recentIds: {'x'}), isTrue);
      expect(trackPassesLibraryFilter(2, y, recentIds: {'x'}), isFalse);
    });

    test('filter 3 (Played only) requires a play count', () {
      expect(trackPassesLibraryFilter(3, x, playCounts: {'x': 2}), isTrue);
      expect(trackPassesLibraryFilter(3, y, playCounts: {'x': 2}), isFalse);
    });
  });
}
