import 'package:flutter_test/flutter_test.dart';
import 'package:a_music_player/nexus/awakening/domain/welcome_category.dart';
import 'package:a_music_player/nexus/awakening/domain/welcome_frequency_mode.dart';
import 'package:a_music_player/nexus/awakening/domain/welcome_local_date.dart';
import 'package:a_music_player/nexus/awakening/domain/welcome_policy.dart';
import 'package:a_music_player/nexus/awakening/domain/welcome_policy_config.dart';
import 'package:a_music_player/nexus/awakening/domain/welcome_policy_input.dart';
import 'package:a_music_player/nexus/awakening/domain/welcome_suppression_reason.dart';
import 'package:a_music_player/nexus/awakening/domain/welcome_trigger.dart';

void main() {
  const policy = WelcomePolicy();
  final now = DateTime.utc(2026, 12, 31, 12, 0, 0);
  const today = WelcomeLocalDate(year: 2026, month: 12, day: 31);
  const yesterday = WelcomeLocalDate(year: 2026, month: 12, day: 30);

  WelcomePolicyInput base({
    bool enabled = true,
    WelcomeFrequencyMode mode = WelcomeFrequencyMode.oncePerDay,
    bool firstInstallCompleted = false,
    WelcomeTrigger trigger = WelcomeTrigger.verifiedColdLaunch,
    String? currentSessionId = 's1',
    String? lastCompletedSessionId,
    bool hasActiveWelcome = false,
    DateTime? nowUtc,
    WelcomeLocalDate? currentLocalDate = today,
    DateTime? lastWelcomeAtUtc,
    WelcomeLocalDate? lastWelcomeLocalDate,
    DateTime? lastValidInteractionAtUtc,
    bool speechPreferenceEnabled = false,
  }) {
    return WelcomePolicyInput(
      enabled: enabled,
      frequencyMode: mode,
      firstInstallCompleted: firstInstallCompleted,
      trigger: trigger,
      currentSessionId: currentSessionId,
      lastCompletedSessionId: lastCompletedSessionId,
      hasActiveWelcome: hasActiveWelcome,
      nowUtc: nowUtc ?? now,
      currentLocalDate: currentLocalDate,
      lastWelcomeAtUtc: lastWelcomeAtUtc,
      lastWelcomeLocalDate: lastWelcomeLocalDate,
      lastValidInteractionAtUtc: lastValidInteractionAtUtc,
      speechPreferenceEnabled: speechPreferenceEnabled,
    );
  }

  group('disabled across all frequency modes', () {
    for (final mode in WelcomeFrequencyMode.values) {
      test('disabled suppresses mode=$mode', () {
        final d = policy.evaluate(base(enabled: false, mode: mode, firstInstallCompleted: true));
        expect(d.shouldPresent, isFalse);
        expect(d.suppressionReason, WelcomeSuppressionReason.featureDisabled);
        expect(d.speechPreferenceEligible, isFalse);
      });
    }
  });

  group('smart cooldown expired', () {
    test('cooldown expired allows eligible daily', () {
      final d = policy.evaluate(
        base(
          mode: WelcomeFrequencyMode.smartWelcome,
          firstInstallCompleted: true,
          lastWelcomeLocalDate: yesterday,
          lastWelcomeAtUtc: now.subtract(const Duration(hours: 13)),
        ),
        config: const WelcomePolicyConfig(minimumCooldown: Duration(hours: 12)),
      );
      expect(d.shouldPresent, isTrue);
      expect(d.category, WelcomeCategory.daily);
    });
  });

  group('absence boundary/guards', () {
    test('negative-duration prevention via future interaction timestamp', () {
      final d = policy.evaluate(base(
        mode: WelcomeFrequencyMode.afterAbsence,
        firstInstallCompleted: true,
        lastValidInteractionAtUtc: now.add(const Duration(seconds: 1)),
      ));
      expect(d.shouldPresent, isFalse);
      expect(d.suppressionReason, WelcomeSuppressionReason.invalidTimeState);
    });
  });
}
