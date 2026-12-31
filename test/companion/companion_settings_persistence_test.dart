import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:a_music_player/main.dart';
import 'package:a_music_player/companion/domain/entities.dart';

void main() {
  group('CompanionSettings persistence via AppSettings', () {
    test('AppSettings defaults include empty companionSettings payload', () {
      const s = AppSettings();
      expect(s.companionSettings, '{}');
      final parsed = CompanionSettings.fromMap(_decode(s.companionSettings));
      expect(parsed.enabled, false);
    });

    test('AppSettings toMap/fromMap round-trips companionSettings JSON', () {
      const settings = CompanionSettings(
        enabled: true,
        showOnLockScreen: true,
        showArtwork: false,
        opacity: 0.7,
        sizeRatio: 1.2,
        animateWhenActive: false,
        animationCooldownMs: 5000,
        reduceMotion: true,
      );
      final app = const AppSettings().copyWith(
        companionSettings: jsonEncode(settings.toMap()),
      );
      final map = app.toMap();
      final restoredApp = AppSettings.fromMap(map);
      final restored = CompanionSettings.fromMap(_decode(restoredApp.companionSettings));
      expect(restored.enabled, settings.enabled);
      expect(restored.showOnLockScreen, settings.showOnLockScreen);
      expect(restored.showArtwork, settings.showArtwork);
      expect(restored.opacity, settings.opacity);
      expect(restored.sizeRatio, settings.sizeRatio);
      expect(restored.animateWhenActive, settings.animateWhenActive);
      expect(restored.animationCooldownMs, settings.animationCooldownMs);
      expect(restored.reduceMotion, settings.reduceMotion);
    });

    test('missing companionSettings key defaults safely', () {
      final app = AppSettings.fromMap(<dynamic, dynamic>{});
      expect(app.companionSettings, '{}');
      final restored = CompanionSettings.fromMap(_decode(app.companionSettings));
      expect(restored.enabled, false);
      expect(restored.opacity, 1.0);
    });

    test('corrupted companionSettings payload falls back to defaults', () {
      final app = AppSettings.fromMap(<dynamic, dynamic>{
        'companionSettings': '{not-json',
      });
      // AppSettings preserves the string; caller must decode defensively.
      final restored = CompanionSettings.fromMap(_decode(app.companionSettings));
      expect(restored.enabled, false);
      expect(restored.showArtwork, true);
    });
  });
}

Map<dynamic, dynamic>? _decode(String raw) {
  try {
    final v = jsonDecode(raw);
    if (v is Map) return Map<dynamic, dynamic>.from(v);
    return null;
  } catch (_) {
    return null;
  }
}
