/// How the app surface was reached. Supplied by a future adapter.
///
/// The policy does not detect lifecycle events; it only classifies the
/// provided trigger conservatively.
enum WelcomeTrigger {
  /// First launch after installation (adapter-verified).
  freshInstallLaunch,

  /// A verified cold process/app launch.
  verifiedColdLaunch,

  /// App returned to foreground without a cold launch.
  foregroundResume,

  /// Activity/configuration recreation (rotation, locale, etc.).
  activityRecreation,

  /// Flutter widget rebuild/recomposition.
  widgetRebuild,

  /// Returning from settings.
  settingsReturn,

  /// Returning from a permission dialog/flow.
  permissionReturn,

  /// Launched/opened from a notification.
  notificationLaunch,

  /// Launched/opened from a deep link.
  deepLinkLaunch,

  /// Unknown/unclassified trigger. Treated conservatively.
  unknown,
}
