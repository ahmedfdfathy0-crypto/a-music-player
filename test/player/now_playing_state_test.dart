import 'package:flutter_test/flutter_test.dart';

import 'package:a_music_player/main.dart';

void main() {
  group('resolveNowPlayingDuration', () {
    test('prefers a positive state duration', () {
      expect(resolveNowPlayingDuration(5000, 30000), 5000);
    });

    test('falls back to the track duration when state duration is null or not positive', () {
      expect(resolveNowPlayingDuration(null, 30000), 30000);
      expect(resolveNowPlayingDuration(0, 30000), 30000);
      expect(resolveNowPlayingDuration(-5, 30000), 30000);
    });
  });

  group('clampNowPlayingPosition', () {
    test('keeps an in-range position', () {
      expect(clampNowPlayingPosition(1500, 10000), 1500.0);
    });

    test('clamps positions below zero to zero', () {
      expect(clampNowPlayingPosition(-5, 10000), 0.0);
    });

    test('clamps positions above the duration to the duration', () {
      expect(clampNowPlayingPosition(15000, 10000), 10000.0);
    });

    test('uses 1.0 as the upper bound when the duration is not positive', () {
      expect(clampNowPlayingPosition(5, 0), 1.0);
      expect(clampNowPlayingPosition(999, -3), 1.0);
    });
  });

  group('nowPlayingSliderMax', () {
    test('returns duration as double when positive', () {
      expect(nowPlayingSliderMax(12345), 12345.0);
    });

    test('returns 1.0 for zero or negative duration', () {
      expect(nowPlayingSliderMax(0), 1.0);
      expect(nowPlayingSliderMax(-1), 1.0);
    });
  });
}
