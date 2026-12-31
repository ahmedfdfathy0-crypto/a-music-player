import 'welcome_frequency_mode.dart';
import 'welcome_local_date.dart';
import 'welcome_trigger.dart';

/// Immutable input for [WelcomePolicy.evaluate].
///
/// All time values are supplied by the caller/adapter; policy never reads the
/// system clock. Missing/invalid values must be represented explicitly.
class WelcomePolicyInput {
  final bool enabled;
  final WelcomeFrequencyMode frequencyMode;

  /// Whether the user has already completed first-install welcome.
  /// This is the migration-resolved value (legacy welcome_seen already mapped).
  final bool firstInstallCompleted;

  /// Trigger classification supplied by a future adapter.
  final WelcomeTrigger trigger;

  /// Current app/session identifier. Null means unavailable.
  final String? currentSessionId;

  /// Session id for the last completed welcome. Null means unavailable/none.
  final String? lastCompletedSessionId;

  /// Whether a welcome is currently active in this process/session.
  final bool hasActiveWelcome;

  /// Current UTC timestamp supplied by adapter.
  final DateTime nowUtc;

  /// Current local calendar date supplied by adapter (for once-per-day).
  final WelcomeLocalDate? currentLocalDate;

  /// UTC timestamp when the last welcome completed. Null if never/missing.
  final DateTime? lastWelcomeAtUtc;

  /// Local calendar date when last welcome completed. Null if never/missing.
  final WelcomeLocalDate? lastWelcomeLocalDate;

  /// Last verified user interaction timestamp (UTC). Null if missing.
  final DateTime? lastValidInteractionAtUtc;

  /// User preference only; does not mean provider is ready.
  final bool speechPreferenceEnabled;

  /// Passive playback signal; policy must not use it to control playback.
  final bool playbackActive;

  /// Passive reduced-motion signal for future presentation mode selection.
  final bool reducedMotionEnabled;

  const WelcomePolicyInput({
    required this.enabled,
    required this.frequencyMode,
    required this.firstInstallCompleted,
    required this.trigger,
    required this.nowUtc,
    this.currentSessionId,
    this.lastCompletedSessionId,
    this.hasActiveWelcome = false,
    this.currentLocalDate,
    this.lastWelcomeAtUtc,
    this.lastWelcomeLocalDate,
    this.lastValidInteractionAtUtc,
    this.speechPreferenceEnabled = false,
    this.playbackActive = false,
    this.reducedMotionEnabled = false,
  });
}
