import 'package:flutter_test/flutter_test.dart';
import 'package:a_music_player/nexus/awakening/domain/welcome_category.dart';
import 'package:a_music_player/nexus/awakening/domain/welcome_decision.dart';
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
    bool playbackActive = false,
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
      playbackActive: playbackActive,
    );
  }

  group('disabled', () {
    test('disabled flag suppresses fresh install', () {
      final d = policy.evaluate(base(enabled: false, mode: WelcomeFrequencyMode.firstInstallOnly));
      expect(d.shouldPresent, isFalse);
      expect(d.suppressionReason, WelcomeSuppressionReason.featureDisabled);
      expect(d.speechPreferenceEligible, isFalse);
    });

    test('disabled mode suppresses returning user', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.disabled, firstInstallCompleted: true));
      expect(d.suppressionReason, WelcomeSuppressionReason.featureDisabled);
    });

    test('disabled suppresses even with active session and speech pref', () {
      final d = policy.evaluate(base(enabled: false, hasActiveWelcome: true, speechPreferenceEnabled: true));
      expect(d.shouldPresent, isFalse);
      expect(d.suppressionReason, WelcomeSuppressionReason.featureDisabled);
      expect(d.speechPreferenceEligible, isFalse);
    });
  });

  group('first install', () {
    test('fresh installation eligible', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.firstInstallOnly, trigger: WelcomeTrigger.freshInstallLaunch));
      expect(d.shouldPresent, isTrue);
      expect(d.category, WelcomeCategory.firstInstall);
      expect(d.isFirstInstall, isTrue);
      expect(d.suppressionReason, isNull);
    });

    test('completed installation suppressed', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.firstInstallOnly, firstInstallCompleted: true));
      expect(d.shouldPresent, isFalse);
      expect(d.suppressionReason, WelcomeSuppressionReason.alreadyCompleted);
    });

    test('rebuild suppressed for new user', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.firstInstallOnly, trigger: WelcomeTrigger.widgetRebuild));
      expect(d.suppressionReason, WelcomeSuppressionReason.unsupportedTrigger);
    });

    test('activity recreation suppressed', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.firstInstallOnly, trigger: WelcomeTrigger.activityRecreation));
      expect(d.suppressionReason, WelcomeSuppressionReason.unsupportedTrigger);
    });

    test('active welcome suppressed', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.firstInstallOnly, hasActiveWelcome: true));
      expect(d.suppressionReason, WelcomeSuppressionReason.activeWelcome);
    });

    test('duplicate session suppressed', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.firstInstallOnly, currentSessionId: 's1', lastCompletedSessionId: 's1'));
      expect(d.suppressionReason, WelcomeSuppressionReason.duplicateSession);
    });
  });

  group('cold launch / triggers', () {
    test('verified cold launch eligible', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.everyColdLaunch, firstInstallCompleted: true));
      expect(d.shouldPresent, isTrue);
      expect(d.category, WelcomeCategory.returning);
    });

    test('foreground resume suppressed', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.everyColdLaunch, firstInstallCompleted: true, trigger: WelcomeTrigger.foregroundResume));
      expect(d.suppressionReason, WelcomeSuppressionReason.unsupportedTrigger);
    });

    test('widget rebuild suppressed', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.everyColdLaunch, firstInstallCompleted: true, trigger: WelcomeTrigger.widgetRebuild));
      expect(d.suppressionReason, WelcomeSuppressionReason.unsupportedTrigger);
    });

    test('settings return suppressed', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.everyColdLaunch, firstInstallCompleted: true, trigger: WelcomeTrigger.settingsReturn));
      expect(d.suppressionReason, WelcomeSuppressionReason.unsupportedTrigger);
    });

    test('permission return suppressed', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.everyColdLaunch, firstInstallCompleted: true, trigger: WelcomeTrigger.permissionReturn));
      expect(d.suppressionReason, WelcomeSuppressionReason.unsupportedTrigger);
    });

    test('unknown trigger suppressed conservatively', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.everyColdLaunch, firstInstallCompleted: true, trigger: WelcomeTrigger.unknown));
      expect(d.suppressionReason, WelcomeSuppressionReason.unknownTrigger);
    });

    test('notification launch suppressed by conservative default', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.everyColdLaunch, firstInstallCompleted: true, trigger: WelcomeTrigger.notificationLaunch));
      expect(d.suppressionReason, WelcomeSuppressionReason.unsupportedTrigger);
    });

    test('deep link launch suppressed by conservative default', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.everyColdLaunch, firstInstallCompleted: true, trigger: WelcomeTrigger.deepLinkLaunch));
      expect(d.suppressionReason, WelcomeSuppressionReason.unsupportedTrigger);
    });

    test('same completed session suppressed', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.everyColdLaunch, firstInstallCompleted: true, currentSessionId: 'a', lastCompletedSessionId: 'a'));
      expect(d.suppressionReason, WelcomeSuppressionReason.duplicateSession);
    });

    test('new session allowed', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.everyColdLaunch, firstInstallCompleted: true, currentSessionId: 'b', lastCompletedSessionId: 'a'));
      expect(d.shouldPresent, isTrue);
    });
  });

  group('once per day', () {
    test('never greeted is eligible', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.oncePerDay, firstInstallCompleted: true));
      expect(d.shouldPresent, isTrue);
      expect(d.category, WelcomeCategory.daily);
    });

    test('greeted today suppressed', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.oncePerDay, firstInstallCompleted: true, lastWelcomeLocalDate: today));
      expect(d.suppressionReason, WelcomeSuppressionReason.alreadyWelcomedToday);
    });

    test('greeted yesterday eligible', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.oncePerDay, firstInstallCompleted: true, lastWelcomeLocalDate: yesterday));
      expect(d.shouldPresent, isTrue);
    });

    test('month boundary eligible', () {
      final d = policy.evaluate(base(
        mode: WelcomeFrequencyMode.oncePerDay,
        firstInstallCompleted: true,
        nowUtc: DateTime.utc(2026, 4, 1, 9),
        currentLocalDate: const WelcomeLocalDate(year: 2026, month: 4, day: 1),
        lastWelcomeLocalDate: const WelcomeLocalDate(year: 2026, month: 3, day: 31),
      ));
      expect(d.shouldPresent, isTrue);
    });

    test('year boundary eligible', () {
      final d = policy.evaluate(base(
        mode: WelcomeFrequencyMode.oncePerDay,
        firstInstallCompleted: true,
        nowUtc: DateTime.utc(2027, 1, 1, 0, 0),
        currentLocalDate: const WelcomeLocalDate(year: 2027, month: 1, day: 1),
        lastWelcomeLocalDate: const WelcomeLocalDate(year: 2026, month: 12, day: 31),
      ));
      expect(d.shouldPresent, isTrue);
    });

    test('leap-year boundary eligible', () {
      final d = policy.evaluate(base(
        mode: WelcomeFrequencyMode.oncePerDay,
        firstInstallCompleted: true,
        nowUtc: DateTime.utc(2024, 3, 1, 8),
        currentLocalDate: const WelcomeLocalDate(year: 2024, month: 3, day: 1),
        lastWelcomeLocalDate: const WelcomeLocalDate(year: 2024, month: 2, day: 29),
      ));
      expect(d.shouldPresent, isTrue);
    });

    test('missing local date suppresses conservatively', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.oncePerDay, firstInstallCompleted: true, currentLocalDate: null));
      expect(d.suppressionReason, WelcomeSuppressionReason.missingRequiredContext);
    });

    test('invalid current local date suppresses', () {
      final d = policy.evaluate(base(
        mode: WelcomeFrequencyMode.oncePerDay,
        firstInstallCompleted: true,
        currentLocalDate: const WelcomeLocalDate(year: 2026, month: 2, day: 30),
      ));
      expect(d.suppressionReason, WelcomeSuppressionReason.invalidTimeState);
    });

    test('future lastWelcomeAtUtc causes clock rollback suppression', () {
      final d = policy.evaluate(base(
        mode: WelcomeFrequencyMode.oncePerDay,
        firstInstallCompleted: true,
        lastWelcomeAtUtc: now.add(const Duration(hours: 2)),
      ));
      expect(d.suppressionReason, WelcomeSuppressionReason.clockRollback);
    });
  });

  group('after absence', () {
    test('below threshold suppressed', () {
      final d = policy.evaluate(base(
        mode: WelcomeFrequencyMode.afterAbsence,
        firstInstallCompleted: true,
        lastValidInteractionAtUtc: now.subtract(const Duration(hours: 2)),
      ));
      expect(d.suppressionReason, WelcomeSuppressionReason.absenceThresholdNotMet);
    });

    test('exactly at threshold eligible', () {
      final d = policy.evaluate(base(
        mode: WelcomeFrequencyMode.afterAbsence,
        firstInstallCompleted: true,
        lastValidInteractionAtUtc: now.subtract(const Duration(hours: 24)),
      ));
      expect(d.shouldPresent, isTrue);
      expect(d.category, WelcomeCategory.afterAbsence);
    });

    test('above threshold eligible', () {
      final d = policy.evaluate(base(
        mode: WelcomeFrequencyMode.afterAbsence,
        firstInstallCompleted: true,
        lastValidInteractionAtUtc: now.subtract(const Duration(hours: 48)),
      ));
      expect(d.shouldPresent, isTrue);
    });

    test('missing interaction timestamp suppresses', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.afterAbsence, firstInstallCompleted: true));
      expect(d.suppressionReason, WelcomeSuppressionReason.missingRequiredContext);
    });

    test('future interaction timestamp suppresses', () {
      final d = policy.evaluate(base(
        mode: WelcomeFrequencyMode.afterAbsence,
        firstInstallCompleted: true,
        lastValidInteractionAtUtc: now.add(const Duration(minutes: 1)),
      ));
      expect(d.suppressionReason, WelcomeSuppressionReason.invalidTimeState);
    });

    test('clock rollback guarded by validation', () {
      final d = policy.evaluate(base(
        mode: WelcomeFrequencyMode.afterAbsence,
        firstInstallCompleted: true,
        nowUtc: DateTime.utc(2026, 1, 1),
        currentLocalDate: const WelcomeLocalDate(year: 2026, month: 1, day: 1),
        lastWelcomeAtUtc: DateTime.utc(2026, 1, 2),
        lastValidInteractionAtUtc: DateTime.utc(2025, 12, 31),
      ));
      expect(d.suppressionReason, WelcomeSuppressionReason.clockRollback);
    });
  });

  group('smart welcome', () {
    const smart = WelcomeFrequencyMode.smartWelcome;

    test('first install precedence', () {
      final d = policy.evaluate(base(mode: smart, firstInstallCompleted: false));
      expect(d.shouldPresent, isTrue);
      expect(d.category, WelcomeCategory.firstInstall);
    });

    test('absence eligible when threshold met', () {
      final d = policy.evaluate(base(
        mode: smart,
        firstInstallCompleted: true,
        lastValidInteractionAtUtc: now.subtract(const Duration(hours: 30)),
        lastWelcomeLocalDate: yesterday,
        lastWelcomeAtUtc: now.subtract(const Duration(hours: 30)),
      ));
      expect(d.shouldPresent, isTrue);
      expect(d.category, WelcomeCategory.afterAbsence);
    });

    test('daily eligible when not greeted today and no absence', () {
      final d = policy.evaluate(base(
        mode: smart,
        firstInstallCompleted: true,
        lastWelcomeLocalDate: yesterday,
        lastWelcomeAtUtc: now.subtract(const Duration(hours: 20)),
      ));
      expect(d.shouldPresent, isTrue);
      expect(d.category, WelcomeCategory.daily);
    });

    test('cooldown suppresses when absence/daily would apply but recent', () {
      final d = policy.evaluate(base(
        mode: smart,
        firstInstallCompleted: true,
        lastValidInteractionAtUtc: now.subtract(const Duration(hours: 30)),
        lastWelcomeLocalDate: yesterday,
        lastWelcomeAtUtc: now.subtract(const Duration(hours: 2)),
      ), config: const WelcomePolicyConfig(minimumCooldown: Duration(hours: 12)));
      expect(d.shouldPresent, isFalse);
      expect(d.suppressionReason, WelcomeSuppressionReason.cooldownActive);
    });

    test('duplicate suppression precedence', () {
      final d = policy.evaluate(base(mode: smart, firstInstallCompleted: true, currentSessionId: 's', lastCompletedSessionId: 's'));
      expect(d.suppressionReason, WelcomeSuppressionReason.duplicateSession);
    });

    test('disabled precedence', () {
      final d = policy.evaluate(base(mode: smart, enabled: false));
      expect(d.suppressionReason, WelcomeSuppressionReason.featureDisabled);
    });

    test('missing context suppresses when no dates and no interaction', () {
      final d = policy.evaluate(base(mode: smart, firstInstallCompleted: true, currentLocalDate: null));
      expect(d.suppressionReason, WelcomeSuppressionReason.missingRequiredContext);
    });

    test('invalid time suppresses', () {
      final d = policy.evaluate(base(
        mode: smart,
        firstInstallCompleted: true,
        currentLocalDate: const WelcomeLocalDate(year: 2026, month: 13, day: 1),
      ));
      expect(d.suppressionReason, WelcomeSuppressionReason.invalidTimeState);
    });

    test('stable deterministic result', () {
      final input = base(mode: smart, firstInstallCompleted: true, lastWelcomeLocalDate: yesterday, lastWelcomeAtUtc: now.subtract(const Duration(hours: 20)));
      final a = policy.evaluate(input);
      final b = policy.evaluate(input);
      expect(a.shouldPresent, b.shouldPresent);
      expect(a.category, b.category);
      expect(a.suppressionReason, b.suppressionReason);
      expect(a.policyVersion, b.policyVersion);
    });
  });

  group('invariants and boundaries', () {
    test('eligible decisions have no suppression reason', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.everyColdLaunch, firstInstallCompleted: true));
      expect(d.shouldPresent, isTrue);
      expect(d.suppressionReason, isNull);
      expect(d.category, isNot(WelcomeCategory.none));
      expect(d.hasValidInvariant, isTrue);
    });

    test('suppressed decisions have reason and no speech', () {
      final d = policy.evaluate(base(enabled: false, speechPreferenceEnabled: true));
      expect(d.shouldPresent, isFalse);
      expect(d.suppressionReason, isNotNull);
      expect(d.speechPreferenceEligible, isFalse);
      expect(d.category, WelcomeCategory.none);
      expect(d.hasValidInvariant, isTrue);
    });

    test('speech preference only eligible on presented decision', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.everyColdLaunch, firstInstallCompleted: true, speechPreferenceEnabled: true));
      expect(d.shouldPresent, isTrue);
      expect(d.speechPreferenceEligible, isTrue);
    });

    test('playback active does not suppress text greeting by itself', () {
      final d = policy.evaluate(base(mode: WelcomeFrequencyMode.everyColdLaunch, firstInstallCompleted: true, playbackActive: true));
      expect(d.shouldPresent, isTrue);
    });

    test('input not mutated (evaluate same object twice)', () {
      final input = base(mode: WelcomeFrequencyMode.oncePerDay, firstInstallCompleted: true);
      final a = policy.evaluate(input);
      final b = policy.evaluate(input);
      expect(a.shouldPresent, b.shouldPresent);
      expect(a.category, b.category);
    });

    test('invalid config suppresses safely', () {
      final d = policy.evaluate(base(), config: const WelcomePolicyConfig(absenceThreshold: Duration.zero));
      expect(d.shouldPresent, isFalse);
      expect(d.suppressionReason, WelcomeSuppressionReason.invalidTimeState);
    });

    test('negative cooldown config invalid', () {
      final d = policy.evaluate(base(), config: const WelcomePolicyConfig(minimumCooldown: Duration(seconds: -1)));
      expect(d.shouldPresent, isFalse);
    });

    test('policy version is stable', () {
      final d = policy.evaluate(base());
      expect(d.policyVersion, 'w4-v1');
    });

    test('notification/deep-link conservative default', () {
      final n = policy.evaluate(base(mode: WelcomeFrequencyMode.everyColdLaunch, firstInstallCompleted: true, trigger: WelcomeTrigger.notificationLaunch));
      final dl = policy.evaluate(base(mode: WelcomeFrequencyMode.everyColdLaunch, firstInstallCompleted: true, trigger: WelcomeTrigger.deepLinkLaunch));
      expect(n.shouldPresent, isFalse);
      expect(dl.shouldPresent, isFalse);
    });
  });
}
