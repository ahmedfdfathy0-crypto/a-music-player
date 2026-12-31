/// Frequency modes for NEXUS AWAKENING welcome eligibility.
///
/// Pure domain enum: no Flutter/platform/storage dependencies.
enum WelcomeFrequencyMode {
  /// Show only when first-install welcome has not been completed.
  firstInstallOnly,

  /// Show on every verified cold launch (session-deduped).
  everyColdLaunch,

  /// Show at most once per local calendar day.
  oncePerDay,

  /// Show after a verified absence threshold is met.
  afterAbsence,

  /// Deterministic combination: first-install, then absence, then daily/cooldown.
  smartWelcome,

  /// Never show.
  disabled,
}
