import 'package:flutter_test/flutter_test.dart';
import 'package:a_music_player/main.dart';

void main() {
  group('AppSettings audio/DSP persistence', () {
    test('soundProfiles and outputDspMemory round-trip through toMap/fromMap', () {
      const settings = AppSettings(
        soundProfiles: '{"My Bass":{"bass":0.8,"crossfeed":0.2}}',
        outputDspMemory: '{"speaker":{"engineQuality":2,"outputRate":2}}',
        deviceProfile: 'Headphones',
      );

      final restored = AppSettings.fromMap(settings.toMap());

      expect(restored.soundProfiles, settings.soundProfiles);
      expect(restored.outputDspMemory, settings.outputDspMemory);
      expect(restored.deviceProfile, 'Headphones');
    });

    test('missing audio profile fields default safely for old settings', () {
      final restored = AppSettings.fromMap(<dynamic, dynamic>{
        'accentIndex': 1,
      });

      expect(restored.soundProfiles, '{}');
      expect(restored.outputDspMemory, '{}');
      expect(restored.deviceProfile, 'Automatic');
    });

    test('audio profile fields survive unrelated copyWith changes', () {
      const settings = AppSettings(
        soundProfiles: '{"Studio":{"engineQuality":2}}',
        outputDspMemory: '{"bt":{"crossfeed":0.4}}',
      );

      final updated = settings.copyWith(language: 'ar', sortMode: 2);

      expect(updated.soundProfiles, settings.soundProfiles);
      expect(updated.outputDspMemory, settings.outputDspMemory);
      expect(updated.language, 'ar');
      expect(updated.sortMode, 2);
    });

    test('unknown/partial fields keep safe defaults and preserve known values', () {
      final restored = AppSettings.fromMap(<dynamic, dynamic>{
        'soundProfiles': '{"A":{"bass":1.0}}',
        'outputDspMemory': '{"wired":{"outputRate":2}}',
        'unknownFutureField': {'nested': true},
        'language': 'ar',
      });

      expect(restored.soundProfiles, '{"A":{"bass":1.0}}');
      expect(restored.outputDspMemory, '{"wired":{"outputRate":2}}');
      expect(restored.language, 'ar');
      expect(restored.deviceProfile, 'Automatic');
    });

    test('copyWith updates one audio profile field without overwriting the other', () {
      const settings = AppSettings(
        soundProfiles: '{"A":{"bass":1.0}}',
        outputDspMemory: '{"spk":{"engineQuality":1}}',
      );

      final updated = settings.copyWith(outputDspMemory: '{"bt":{"engineQuality":2}}');

      expect(updated.soundProfiles, '{"A":{"bass":1.0}}');
      expect(updated.outputDspMemory, '{"bt":{"engineQuality":2}}');
    });
  });
}
