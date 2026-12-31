/// Why a welcome was suppressed.
///
/// A presented decision must not carry a suppression reason; a suppressed
/// decision must carry one.
enum WelcomeSuppressionReason {
  featureDisabled,
  alreadyCompleted,
  unsupportedTrigger,
  activeWelcome,
  duplicateSession,
  alreadyWelcomedToday,
  absenceThresholdNotMet,
  cooldownActive,
  missingRequiredContext,
  invalidTimeState,
  clockRollback,
  unknownTrigger,
  policyNotEligible,
}
