/// Pure configuration for [WelcomePolicy]. No persistence, no UI.
class WelcomePolicyConfig {
  /// Minimum elapsed time since last verified interaction for AFTER_ABSENCE.
  final Duration absenceThreshold;

  /// Minimum elapsed time between completed welcomes (used by SMART_WELCOME).
  final Duration minimumCooldown;

  /// Policy version string for diagnostics/tests.
  final String policyVersion;

  /// When true (default), unknown/unclassified triggers are suppressed.
  final bool suppressUnknownTriggers;

  const WelcomePolicyConfig({
    this.absenceThreshold = const Duration(hours: 24),
    this.minimumCooldown = const Duration(hours: 12),
    this.policyVersion = 'w4-v1',
    this.suppressUnknownTriggers = true,
  });

  /// Provisional documented default used by W-04 when caller does not supply
  /// config. Production values remain an owner/product decision.
  static const WelcomePolicyConfig provisionalDefault = WelcomePolicyConfig();

  bool get isValid =>
      absenceThreshold > Duration.zero &&
      minimumCooldown >= Duration.zero &&
      policyVersion.trim().isNotEmpty;

  List<String> validationErrors() {
    final errors = <String>[];
    if (absenceThreshold <= Duration.zero) {
      errors.add('absenceThreshold must be positive');
    }
    if (minimumCooldown.isNegative) {
      errors.add('minimumCooldown must not be negative');
    }
    if (policyVersion.trim().isEmpty) {
      errors.add('policyVersion must not be empty');
    }
    return errors;
  }
}
