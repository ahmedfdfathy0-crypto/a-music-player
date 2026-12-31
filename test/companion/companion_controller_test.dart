import 'package:flutter_test/flutter_test.dart';
import 'package:a_music_player/companion/application/controller.dart';
import 'package:a_music_player/companion/domain/entities.dart';

void main() {
  group('CompanionController', () {
    test('emits idle when no track', () {
      final c = CompanionController(cooldown: CompanionCooldown(durationMs: 0));
      final e = c.evaluate({'isPlaying': false, 'trackId': null}, now: DateTime(2026));
      expect(e, CompanionEvent.idle);
    });

    test('emits trackChanged when playing new track', () {
      final c = CompanionController(cooldown: CompanionCooldown(durationMs: 0));
      final e = c.evaluate({'isPlaying': true, 'trackId': 'a'}, now: DateTime(2026));
      expect(e, CompanionEvent.trackChanged);
    });

    test('emits playing for same track when already known', () {
      final c = CompanionController(cooldown: CompanionCooldown(durationMs: 0));
      c.evaluate({'isPlaying': true, 'trackId': 'a'}, now: DateTime(2026));
      final e = c.evaluate({'isPlaying': true, 'trackId': 'a'}, now: DateTime(2026, 1, 1, 0, 0, 1));
      expect(e, CompanionEvent.playing);
    });

    test('emits paused when track exists but not playing', () {
      final c = CompanionController(cooldown: CompanionCooldown(durationMs: 0));
      c.evaluate({'isPlaying': true, 'trackId': 'a'}, now: DateTime(2026));
      final e = c.evaluate({'isPlaying': false, 'trackId': 'a'}, now: DateTime(2026, 1, 1, 0, 0, 1));
      expect(e, CompanionEvent.paused);
    });

    test('cooldown suppresses rapid non-track-change events', () {
      final c = CompanionController(cooldown: CompanionCooldown(durationMs: 30000));
      c.evaluate({'isPlaying': true, 'trackId': 'a'}, now: DateTime(2026));
      final e = c.evaluate({'isPlaying': true, 'trackId': 'a'}, now: DateTime(2026, 1, 1, 0, 0, 1));
      expect(e, isNull);
    });

    test('track change bypasses cooldown', () {
      final c = CompanionController(cooldown: CompanionCooldown(durationMs: 30000));
      c.evaluate({'isPlaying': true, 'trackId': 'a'}, now: DateTime(2026));
      final e = c.evaluate({'isPlaying': true, 'trackId': 'b'}, now: DateTime(2026, 1, 1, 0, 0, 1));
      expect(e, CompanionEvent.trackChanged);
    });
  });

  group('CompanionSettings', () {
    test('defaults are disabled and safe', () {
      const s = CompanionSettings();
      expect(s.enabled, false);
      expect(s.showOnLockScreen, false);
      expect(s.reduceMotion, false);
      expect(s.opacity, 1.0);
    });

    test('fromMap clamps and defaults', () {
      final s = CompanionSettings.fromMap({
        'enabled': true,
        'opacity': 9.0,
        'sizeRatio': -1,
        'animationCooldownMs': 9999999,
      });
      expect(s.enabled, true);
      expect(s.opacity, 1.0);
      expect(s.sizeRatio, 0.5);
      expect(s.animationCooldownMs, 300000);
    });
  });
}
