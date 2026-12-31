import 'package:flutter_test/flutter_test.dart';
import 'package:a_music_player/main.dart';

void main() {
  group('IslandSettings', () {
    test('defaults are disabled and safe', () {
      const s = IslandSettings();
      expect(s.enabled, false);
      expect(s.visibility, 0);
      expect(s.mode, 1);
    });

    test('enable/disable round-trips through toMap/fromMap', () {
      const enabled = IslandSettings(enabled: true, visibility: 0, mode: 2);
      final restored = IslandSettings.fromMap(enabled.toMap());
      expect(restored.enabled, true);
      expect(restored.visibility, 0);
      expect(restored.mode, 2);

      final disabled = restored.copyWith(enabled: false, visibility: 3);
      final restoredDisabled = IslandSettings.fromMap(disabled.toMap());
      expect(restoredDisabled.enabled, false);
      expect(restoredDisabled.visibility, 3);
    });

    test('missing/old settings default safely (backward compatible)', () {
      final restored = IslandSettings.fromMap(<dynamic, dynamic>{});
      expect(restored.enabled, false);
      expect(restored.visibility, 0);
      expect(restored.mode, 1);
      expect(restored.color, '#E10600');
    });

    test('invalid values are clamped', () {
      final restored = IslandSettings.fromMap(<dynamic, dynamic>{
        'enabled': true,
        'visibility': 99,
        'mode': -2,
        'opacity': 9.0,
        'width': 1,
      });
      expect(restored.enabled, true);
      expect(restored.visibility, 3);
      expect(restored.mode, 0);
      expect(restored.opacity, 1.0);
      expect(restored.width, 180);
    });
  });
}
