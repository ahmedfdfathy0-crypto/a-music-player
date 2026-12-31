import 'welcome_category.dart';
import 'welcome_decision.dart';
import 'welcome_frequency_mode.dart';
import 'welcome_local_date.dart';
import 'welcome_policy_config.dart';
import 'welcome_policy_input.dart';
import 'welcome_suppression_reason.dart';
import 'welcome_trigger.dart';

/// Pure, deterministic welcome eligibility policy (W-04).
///
/// No clock access, no storage, no UI, no platform, no playback/TTS side effects.
class WelcomePolicy {
  const WelcomePolicy();

  WelcomeDecision evaluate(
    WelcomePolicyInput input, {
    WelcomePolicyConfig config = WelcomePolicyConfig.provisionalDefault,
  }) {
    final version = config.policyVersion;
    final isFirstInstall = !input.firstInstallCompleted;

    // 1) Validate configuration.
    if (!config.isValid) {
      return WelcomeDecision.suppress(
        reason: WelcomeSuppressionReason.invalidTimeState,
        isFirstInstall: isFirstInstall,
        policyVersion: version,
      );
    }

    // 2) Validate required input semantics.
    final inputInvalidReason = _validateInput(input);
    if (inputInvalidReason != null) {
      return WelcomeDecision.suppress(
        reason: inputInvalidReason,
        isFirstInstall: isFirstInstall,
        policyVersion: version,
      );
    }

    // 3) Feature-disabled gate.
    if (!input.enabled || input.frequencyMode == WelcomeFrequencyMode.disabled) {
      return WelcomeDecision.suppress(
        reason: WelcomeSuppressionReason.featureDisabled,
        isFirstInstall: isFirstInstall,
        policyVersion: version,
      );
    }

    // 4) Active-welcome gate.
    if (input.hasActiveWelcome) {
      return WelcomeDecision.suppress(
        reason: WelcomeSuppressionReason.activeWelcome,
        isFirstInstall: isFirstInstall,
        policyVersion: version,
      );
    }

    // 5) Duplicate-session gate.
    if (_isDuplicateSession(input)) {
      return WelcomeDecision.suppress(
        reason: WelcomeSuppressionReason.duplicateSession,
        isFirstInstall: isFirstInstall,
        policyVersion: version,
      );
    }

    // 6) Trigger gate.
    final triggerReason = _triggerSuppressionReason(input.trigger, config);
    if (triggerReason != null) {
      return WelcomeDecision.suppress(
        reason: triggerReason,
        isFirstInstall: isFirstInstall,
        policyVersion: version,
      );
    }

    // 7) First-install precedence / mode evaluation.
    switch (input.frequencyMode) {
      case WelcomeFrequencyMode.disabled:
        return WelcomeDecision.suppress(
          reason: WelcomeSuppressionReason.featureDisabled,
          isFirstInstall: isFirstInstall,
          policyVersion: version,
        );
      case WelcomeFrequencyMode.firstInstallOnly:
        return _evaluateFirstInstallOnly(input, version, isFirstInstall);
      case WelcomeFrequencyMode.everyColdLaunch:
        return _evaluateEveryColdLaunch(input, version, isFirstInstall);
      case WelcomeFrequencyMode.oncePerDay:
        return _evaluateOncePerDay(input, version, isFirstInstall);
      case WelcomeFrequencyMode.afterAbsence:
        return _evaluateAfterAbsence(input, config, version, isFirstInstall);
      case WelcomeFrequencyMode.smartWelcome:
        return _evaluateSmart(input, config, version, isFirstInstall);
    }
  }

  static WelcomeSuppressionReason? _validateInput(WelcomePolicyInput input) {
    if (input.currentLocalDate != null && !input.currentLocalDate!.isValid) {
      return WelcomeSuppressionReason.invalidTimeState;
    }
    if (input.lastWelcomeLocalDate != null &&
        !input.lastWelcomeLocalDate!.isValid) {
      return WelcomeSuppressionReason.invalidTimeState;
    }
    if (input.lastWelcomeAtUtc != null &&
        input.lastWelcomeAtUtc!.isAfter(input.nowUtc)) {
      return WelcomeSuppressionReason.clockRollback;
    }
    if (input.lastValidInteractionAtUtc != null &&
        input.lastValidInteractionAtUtc!.isAfter(input.nowUtc)) {
      // Future interaction timestamp is invalid/clock-inconsistent.
      return WelcomeSuppressionReason.invalidTimeState;
    }
    return null;
  }

  static bool _isDuplicateSession(WelcomePolicyInput input) {
    final current = input.currentSessionId;
    final last = input.lastCompletedSessionId;
    if (current == null || current.isEmpty) return false;
    if (last == null || last.isEmpty) return false;
    return current == last;
  }

  static WelcomeSuppressionReason? _triggerSuppressionReason(
    WelcomeTrigger trigger,
    WelcomePolicyConfig config,
  ) {
    switch (trigger) {
      case WelcomeTrigger.freshInstallLaunch:
      case WelcomeTrigger.verifiedColdLaunch:
        return null;
      case WelcomeTrigger.widgetRebuild:
      case WelcomeTrigger.activityRecreation:
      case WelcomeTrigger.settingsReturn:
      case WelcomeTrigger.permissionReturn:
      case WelcomeTrigger.foregroundResume:
        return WelcomeSuppressionReason.unsupportedTrigger;
      case WelcomeTrigger.notificationLaunch:
      case WelcomeTrigger.deepLinkLaunch:
        // Conservative default: do not treat as a welcome launch without an
        // explicit product decision/adapter classification.
        return WelcomeSuppressionReason.unsupportedTrigger;
      case WelcomeTrigger.unknown:
        return config.suppressUnknownTriggers
            ? WelcomeSuppressionReason.unknownTrigger
            : WelcomeSuppressionReason.unsupportedTrigger;
    }
  }

  static WelcomeDecision _evaluateFirstInstallOnly(
    WelcomePolicyInput input,
    String version,
    bool isFirstInstall,
  ) {
    if (input.firstInstallCompleted) {
      return WelcomeDecision.suppress(
        reason: WelcomeSuppressionReason.alreadyCompleted,
        isFirstInstall: false,
        policyVersion: version,
      );
    }
    return WelcomeDecision.present(
      category: WelcomeCategory.firstInstall,
      speechPreferenceEligible: input.speechPreferenceEnabled,
      requiresFurtherContext: false,
      isFirstInstall: true,
      policyVersion: version,
    );
  }

  static WelcomeDecision _evaluateEveryColdLaunch(
    WelcomePolicyInput input,
    String version,
    bool isFirstInstall,
  ) {
    if (isFirstInstall) {
      return WelcomeDecision.present(
        category: WelcomeCategory.firstInstall,
        speechPreferenceEligible: input.speechPreferenceEnabled,
        requiresFurtherContext: false,
        isFirstInstall: true,
        policyVersion: version,
      );
    }
    return WelcomeDecision.present(
      category: WelcomeCategory.returning,
      speechPreferenceEligible: input.speechPreferenceEnabled,
      requiresFurtherContext: false,
      isFirstInstall: false,
      policyVersion: version,
    );
  }

  static WelcomeDecision _evaluateOncePerDay(
    WelcomePolicyInput input,
    String version,
    bool isFirstInstall,
  ) {
    if (isFirstInstall) {
      return WelcomeDecision.present(
        category: WelcomeCategory.firstInstall,
        speechPreferenceEligible: input.speechPreferenceEnabled,
        requiresFurtherContext: false,
        isFirstInstall: true,
        policyVersion: version,
      );
    }
    final dateReason = _dailySuppressionReason(input);
    if (dateReason != null) {
      return WelcomeDecision.suppress(
        reason: dateReason,
        isFirstInstall: false,
        policyVersion: version,
      );
    }
    return WelcomeDecision.present(
      category: WelcomeCategory.daily,
      speechPreferenceEligible: input.speechPreferenceEnabled,
      requiresFurtherContext: false,
      isFirstInstall: false,
      policyVersion: version,
    );
  }

  static WelcomeDecision _evaluateAfterAbsence(
    WelcomePolicyInput input,
    WelcomePolicyConfig config,
    String version,
    bool isFirstInstall,
  ) {
    if (isFirstInstall) {
      return WelcomeDecision.present(
        category: WelcomeCategory.firstInstall,
        speechPreferenceEligible: input.speechPreferenceEnabled,
        requiresFurtherContext: false,
        isFirstInstall: true,
        policyVersion: version,
      );
    }
    final absenceReason = _absenceSuppressionReason(input, config);
    if (absenceReason != null) {
      return WelcomeDecision.suppress(
        reason: absenceReason,
        isFirstInstall: false,
        policyVersion: version,
      );
    }
    return WelcomeDecision.present(
      category: WelcomeCategory.afterAbsence,
      speechPreferenceEligible: input.speechPreferenceEnabled,
      requiresFurtherContext: false,
      isFirstInstall: false,
      policyVersion: version,
    );
  }

  static WelcomeDecision _evaluateSmart(
    WelcomePolicyInput input,
    WelcomePolicyConfig config,
    String version,
    bool isFirstInstall,
  ) {
    // Precedence: first-install > after-absence > daily > cooldown > suppress.
    if (isFirstInstall) {
      return WelcomeDecision.present(
        category: WelcomeCategory.firstInstall,
        speechPreferenceEligible: input.speechPreferenceEnabled,
        requiresFurtherContext: false,
        isFirstInstall: true,
        policyVersion: version,
      );
    }

    final cooldownReason = _cooldownSuppressionReason(input, config);
    final absenceReason = _absenceSuppressionReason(input, config);
    final dailyReason = _dailySuppressionReason(input);

    // After-absence has priority if a verified interaction exists and threshold is met.
    if (absenceReason == null) {
      if (cooldownReason != null) {
        return WelcomeDecision.suppress(
          reason: cooldownReason,
          isFirstInstall: false,
          policyVersion: version,
        );
      }
      return WelcomeDecision.present(
        category: WelcomeCategory.afterAbsence,
        speechPreferenceEligible: input.speechPreferenceEnabled,
        requiresFurtherContext: false,
        isFirstInstall: false,
        policyVersion: version,
      );
    }

    // Daily eligibility when not already welcomed today.
    if (dailyReason == null) {
      if (cooldownReason != null) {
        return WelcomeDecision.suppress(
          reason: cooldownReason,
          isFirstInstall: false,
          policyVersion: version,
        );
      }
      return WelcomeDecision.present(
        category: WelcomeCategory.daily,
        speechPreferenceEligible: input.speechPreferenceEnabled,
        requiresFurtherContext: false,
        isFirstInstall: false,
        policyVersion: version,
      );
    }

    // If we got here, no present condition matched. Preserve the most specific
    // blocking reason for diagnostics.
    if (absenceReason == WelcomeSuppressionReason.missingRequiredContext &&
        dailyReason == WelcomeSuppressionReason.missingRequiredContext) {
      return WelcomeDecision.suppress(
        reason: WelcomeSuppressionReason.missingRequiredContext,
        isFirstInstall: false,
        policyVersion: version,
      );
    }
    if (dailyReason == WelcomeSuppressionReason.alreadyWelcomedToday) {
      return WelcomeDecision.suppress(
        reason: WelcomeSuppressionReason.alreadyWelcomedToday,
        isFirstInstall: false,
        policyVersion: version,
      );
    }
    if (absenceReason == WelcomeSuppressionReason.clockRollback ||
        absenceReason == WelcomeSuppressionReason.invalidTimeState) {
      return WelcomeDecision.suppress(
        reason: absenceReason,
        isFirstInstall: false,
        policyVersion: version,
      );
    }
    if (absenceReason == WelcomeSuppressionReason.absenceThresholdNotMet) {
      return WelcomeDecision.suppress(
        reason: WelcomeSuppressionReason.absenceThresholdNotMet,
        isFirstInstall: false,
        policyVersion: version,
      );
    }
    return WelcomeDecision.suppress(
      reason: dailyReason,
      isFirstInstall: false,
      policyVersion: version,
    );
  }

  static WelcomeSuppressionReason? _dailySuppressionReason(
    WelcomePolicyInput input,
  ) {
    final nowDate = input.currentLocalDate;
    if (nowDate == null) {
      return WelcomeSuppressionReason.missingRequiredContext;
    }
    if (!nowDate.isValid) {
      return WelcomeSuppressionReason.invalidTimeState;
    }
    final lastDate = input.lastWelcomeLocalDate;
    if (lastDate == null) {
      return null; // Never greeted (no recorded local date) => eligible.
    }
    if (!lastDate.isValid) {
      return WelcomeSuppressionReason.invalidTimeState;
    }
    if (lastDate.isSameDay(nowDate)) {
      return WelcomeSuppressionReason.alreadyWelcomedToday;
    }
    // If last welcome is dated in the future relative to local calendar date,
    // treat as invalid/clock inconsistency.
    if (_isFutureLocalDate(last: lastDate, now: nowDate)) {
      return WelcomeSuppressionReason.clockRollback;
    }
    return null;
  }

  static bool _isFutureLocalDate({
    required WelcomeLocalDate last,
    required WelcomeLocalDate now,
  }) {
    if (last.year != now.year) return last.year > now.year;
    if (last.month != now.month) return last.month > now.month;
    return last.day > now.day;
  }

  static WelcomeSuppressionReason? _absenceSuppressionReason(
    WelcomePolicyInput input,
    WelcomePolicyConfig config,
  ) {
    final lastInteraction = input.lastValidInteractionAtUtc;
    if (lastInteraction == null) {
      return WelcomeSuppressionReason.missingRequiredContext;
    }
    if (lastInteraction.isAfter(input.nowUtc)) {
      return WelcomeSuppressionReason.invalidTimeState;
    }
    final elapsed = input.nowUtc.difference(lastInteraction);
    if (elapsed.isNegative) {
      return WelcomeSuppressionReason.clockRollback;
    }
    if (elapsed < config.absenceThreshold) {
      return WelcomeSuppressionReason.absenceThresholdNotMet;
    }
    return null;
  }

  static WelcomeSuppressionReason? _cooldownSuppressionReason(
    WelcomePolicyInput input,
    WelcomePolicyConfig config,
  ) {
    if (config.minimumCooldown == Duration.zero) return null;
    final lastWelcome = input.lastWelcomeAtUtc;
    if (lastWelcome == null) return null;
    if (lastWelcome.isAfter(input.nowUtc)) {
      return WelcomeSuppressionReason.clockRollback;
    }
    final elapsed = input.nowUtc.difference(lastWelcome);
    if (elapsed < config.minimumCooldown) {
      return WelcomeSuppressionReason.cooldownActive;
    }
    return null;
  }
}
