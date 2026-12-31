/// Domain entities for the Companion feature.

/// Represents a companion character that can be displayed alongside playback.
class CompanionCharacter {
  final String id;
  final String name;
  final String assetName; // filename of the bundled asset
  final bool isDefault;

  const CompanionCharacter({
    required this.id,
    required this.name,
    required this.assetName,
    this.isDefault = false,
  });

  CompanionCharacter copyWith({
    String? id,
    String? name,
    String? assetName,
    bool? isDefault,
  }) => CompanionCharacter(
        id: id ?? this.id,
        name: name ?? this.name,
        assetName: assetName ?? this.assetName,
        isDefault: isDefault ?? this.isDefault,
      );

  @override
  String toString() => 'CompanionCharacter(id: $id, name: $name)';
}

/// Represents the companion's current mood or state.
class CompanionMood {
  final String id;
  final String name;
  final String assetName; // asset representing this mood
  final int? accentColor; // ARGB as integer, null if none

  const CompanionMood({
    required this.id,
    required this.name,
    required this.assetName,
    this.accentColor,
  });

  CompanionMood copyWith({
    String? id,
    String? name,
    String? assetName,
    int? accentColor,
  }) => CompanionMood(
        id: id ?? this.id,
        name: name ?? this.name,
        assetName: assetName ?? this.assetName,
        accentColor: accentColor ?? this.accentColor,
      );

  @override
  String toString() => 'CompanionMood(id: $id, name: $name)';
}

/// Holds the companion's settings persisted across sessions.
class CompanionSettings {
  final bool enabled;
  final bool showOnLockScreen;
  final bool showArtwork;
  final double opacity;
  final double sizeRatio;
  final bool animateWhenActive;
  final Duration animationCooldown;
  final bool reduceMotion;

  const CompanionSettings({
    this.enabled = false,
    this.showOnLockScreen = false,
    this.showArtwork = true,
    this.opacity = 1.0,
    this.sizeRatio = 1.0,
    this.animateWhenActive = true,
    this.animationCooldown = const Duration(seconds: 30),
    this.reduceMotion = false,
  });

  CompanionSettings copyWith({
    bool? enabled,
    bool? showOnLockScreen,
    bool? showArtwork,
    double? opacity,
    double? sizeRatio,
    bool? animateWhenActive,
    Duration? animationCooldown,
    bool? reduceMotion,
  }) => CompanionSettings(
        enabled: enabled ?? this.enabled,
        showOnLockScreen: showOnLockScreen ?? this.showOnLockScreen,
        showArtwork: showArtwork ?? this.showArtwork,
        opacity: opacity ?? this.opacity,
        sizeRatio: sizeRatio ?? this.sizeRatio,
        animateWhenActive: animateWhenActive ?? this.animateWhenActive,
        animationCooldown: animationCooldown ?? this.animationCooldown,
        reduceMotion: reduceMotion ?? this.reduceMotion,
      );

  @override
  String toString() => 'CompanionSettings(enabled: $enabled)';
}

/// Events emitted by the Companion in response to playback changes.
enum CompanionEvent {
  playing,
  paused,
  trackChanged,
  idle,
  error,
}

/// A cooldown period to prevent rapid animation changes.
class CompanionCooldown {
  final Duration duration;
  DateTime? _lastEmitted;

  CompanionCooldown({required this.duration});

  bool canEmit({DateTime? now}) {
    now = now ?? DateTime.now();
    if (_lastEmitted == null) return true;
    final diff = now.difference(_lastEmitted!).inMilliseconds;
    return diff >= duration.inMilliseconds;
  }

  void markEmitted({DateTime? now}) {
    now = now ?? DateTime.now();
    _lastEmitted = now;
  }
}