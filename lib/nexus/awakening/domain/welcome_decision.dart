import 'welcome_category.dart';
import 'welcome_suppression_reason.dart';

/// Immutable result of [WelcomePolicy.evaluate].
class WelcomeDecision {
  final bool shouldPresent;
  final WelcomeCategory category;
  final WelcomeSuppressionReason? suppressionReason;

  /// Preference-level speech eligibility only. This does NOT mean a TTS
  /// provider is initialized, available, or authorized to interrupt playback.
  final bool speechPreferenceEligible;

  /// True when a future adapter/context step is required before presentation.
  final bool requiresFurtherContext;
  final bool isFirstInstall;
  final String policyVersion;

  const WelcomeDecision._({
    required this.shouldPresent,
    required this.category,
    required this.suppressionReason,
    required this.speechPreferenceEligible,
    required this.requiresFurtherContext,
    required this.isFirstInstall,
    required this.policyVersion,
  });

  factory WelcomeDecision.present({
    required WelcomeCategory category,
    required bool speechPreferenceEligible,
    required bool requiresFurtherContext,
    required bool isFirstInstall,
    required String policyVersion,
  }) {
    assert(category != WelcomeCategory.none);
    return WelcomeDecision._(
      shouldPresent: true,
      category: category,
      suppressionReason: null,
      speechPreferenceEligible: speechPreferenceEligible,
      requiresFurtherContext: requiresFurtherContext,
      isFirstInstall: isFirstInstall,
      policyVersion: policyVersion,
    );
  }

  factory WelcomeDecision.suppress({
    required WelcomeSuppressionReason reason,
    required bool isFirstInstall,
    required String policyVersion,
  }) {
    return WelcomeDecision._(
      shouldPresent: false,
      category: WelcomeCategory.none,
      suppressionReason: reason,
      speechPreferenceEligible: false,
      requiresFurtherContext: false,
      isFirstInstall: isFirstInstall,
      policyVersion: policyVersion,
    );
  }

  bool get hasValidInvariant {
    if (shouldPresent) {
      return suppressionReason == null && category != WelcomeCategory.none;
    }
    return suppressionReason != null &&
        category == WelcomeCategory.none &&
        speechPreferenceEligible == false &&
        requiresFurtherContext == false;
  }
}
