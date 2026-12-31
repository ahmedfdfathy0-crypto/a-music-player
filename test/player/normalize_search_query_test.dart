import 'package:flutter_test/flutter_test.dart';

import 'package:a_music_player/main.dart';

void main() {
  group('normalizeSearchQuery', () {
    test('lowercases and trims', () {
      expect(normalizeSearchQuery('  ALBUM X  '), 'album x');
    });

    test('collapses runs of whitespace to a single space', () {
      expect(normalizeSearchQuery('  a    b  '), 'a b');
    });

    test('strips Arabic diacritics and combining marks', () {
      expect(normalizeSearchQuery('مَحَمَّة'), 'محمه');
      expect(normalizeSearchQuery('كَلِيمَة'), 'كليمه');
    });

    test('folds Arabic letter variants for search matching', () {
      expect(normalizeSearchQuery('الأَذْعان'), 'الاذعان');
      expect(normalizeSearchQuery('أي'), 'اي');
      expect(normalizeSearchQuery('ة'), 'ه');
      expect(normalizeSearchQuery('ى'), 'ي');
    });

    test('empty and blank input stay empty', () {
      expect(normalizeSearchQuery(''), '');
      expect(normalizeSearchQuery('   '), '');
    });
  });
}
