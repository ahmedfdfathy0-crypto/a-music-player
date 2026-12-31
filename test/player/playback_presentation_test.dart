import 'package:flutter_test/flutter_test.dart';
import 'package:a_music_player/player/playback_presentation.dart';

void main() {
  group('PlaybackPresentation.fromState', () {
    test('shows pause when actively playing', () {
      final p = PlaybackPresentation.fromState(<String, Object?>{
        'isPlaying': true,
        'playWhenReady': true,
        'playbackState': 3,
        'playbackSuppressionReason': 0,
        'hasQueue': true,
      });
      expect(p.showPause, isTrue);
      expect(p.isBuffering, isFalse);
    });

    test('shows pause intent during buffering (not false pause)', () {
      final p = PlaybackPresentation.fromState(<String, Object?>{
        'isPlaying': false,
        'playWhenReady': true,
        'playbackState': 2, // buffering
        'playbackSuppressionReason': 0,
        'hasQueue': true,
      });
      expect(p.showPause, isTrue);
      expect(p.isBuffering, isTrue);
    });

    test('shows play when explicitly paused by user intent', () {
      final p = PlaybackPresentation.fromState(<String, Object?>{
        'isPlaying': false,
        'playWhenReady': false,
        'playbackState': 3,
        'playbackSuppressionReason': 0,
        'hasQueue': true,
      });
      expect(p.showPause, isFalse);
    });

    test('shows play when ended', () {
      final p = PlaybackPresentation.fromState(<String, Object?>{
        'isPlaying': false,
        'playWhenReady': false,
        'playbackState': 4, // ended
        'playbackSuppressionReason': 0,
        'hasQueue': true,
      });
      expect(p.showPause, isFalse);
    });

    test('falls back to isPlaying when playWhenReady missing (old snapshots)', () {
      final p = PlaybackPresentation.fromState(<String, Object?>{
        'isPlaying': true,
        'hasQueue': true,
      });
      expect(p.showPause, isTrue);
    });

    test('suppressed playback keeps play intent visible', () {
      final p = PlaybackPresentation.fromState(<String, Object?>{
        'isPlaying': false,
        'playWhenReady': true,
        'playbackState': 3,
        'playbackSuppressionReason': 1,
        'hasQueue': true,
      });
      expect(p.showPause, isTrue);
      expect(p.isSuppressed, isTrue);
    });

    test('idle with no queue shows play (no false pause)', () {
      final p = PlaybackPresentation.fromState(<String, Object?>{
        'isPlaying': false,
        'playWhenReady': false,
        'playbackState': 1, // idle
        'playbackSuppressionReason': 0,
        'hasQueue': false,
      });
      expect(p.showPause, isFalse);
    });
  });
}
