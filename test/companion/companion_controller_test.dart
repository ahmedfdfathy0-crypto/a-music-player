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

    test('toMap/fromMap round trip preserves values', () {
      const s = CompanionSettings(
        enabled: true,
        showOnLockScreen: true,
        showArtwork: false,
        opacity: 0.5,
        sizeRatio: 1.25,
        animateWhenActive: false,
        animationCooldownMs: 5000,
        reduceMotion: true,
      );
      final restored = CompanionSettings.fromMap(s.toMap());
      expect(restored.enabled, s.enabled);
      expect(restored.showOnLockScreen, s.showOnLockScreen);
      expect(restored.showArtwork, s.showArtwork);
      expect(restored.opacity, s.opacity);
      expect(restored.sizeRatio, s.sizeRatio);
      expect(restored.animateWhenActive, s.animateWhenActive);
      expect(restored.animationCooldownMs, s.animationCooldownMs);
      expect(restored.reduceMotion, s.reduceMotion);
    });

    test('fromMap with null (corrupted/missing data) yields defaults', () {
      final s = CompanionSettings.fromMap(null);
      expect(s.enabled, false);
      expect(s.showOnLockScreen, false);
      expect(s.showArtwork, true);
      expect(s.opacity, 1.0);
      expect(s.sizeRatio, 1.0);
      expect(s.animateWhenActive, true);
      expect(s.animationCooldownMs, 30000);
      expect(s.reduceMotion, false);
    });

    test('fromMap ignores unknown keys', () {
      final s = CompanionSettings.fromMap({'enabled': true, 'futureKey': 'x'});
      expect(s.enabled, true);
      expect(s.opacity, 1.0);
    });

    test('copyWith does not mutate the original', () {
      const s = CompanionSettings(enabled: false);
      final s2 = s.copyWith(enabled: true);
      expect(s.enabled, false);
      expect(s2.enabled, true);
    });
  });
}
