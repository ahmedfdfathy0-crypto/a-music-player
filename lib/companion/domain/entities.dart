/// Domain entities for the A Music Companion feature (Phase 05 skeleton).
///
/// This is intentionally small and local-only. It does not own playback
/// state and does not introduce network/AI behavior.

enum CompanionEvent {
  idle,
  playing,
  paused,
  trackChanged,
  error,
}

class CompanionSettings {
  final bool enabled;
  final bool showOnLockScreen;
  final bool showArtwork;
  final double opacity;
  final double sizeRatio;
  final bool animateWhenActive;
  final int animationCooldownMs;
  final bool reduceMotion;

  const CompanionSettings({
    this.enabled = false,
    this.showOnLockScreen = false,
    this.showArtwork = true,
    this.opacity = 1.0,
    this.sizeRatio = 1.0,
    this.animateWhenActive = true,
    this.animationCooldownMs = 30000,
    this.reduceMotion = false,
  });

  CompanionSettings copyWith({
    bool? enabled,
    bool? showOnLockScreen,
    bool? showArtwork,
    double? opacity,
    double? sizeRatio,
    bool? animateWhenActive,
    int? animationCooldownMs,
    bool? reduceMotion,
  }) {
    return CompanionSettings(
      enabled: enabled ?? this.enabled,
      showOnLockScreen: showOnLockScreen ?? this.showOnLockScreen,
      showArtwork: showArtwork ?? this.showArtwork,
      opacity: opacity ?? this.opacity,
      sizeRatio: sizeRatio ?? this.sizeRatio,
      animateWhenActive: animateWhenActive ?? this.animateWhenActive,
      animationCooldownMs: animationCooldownMs ?? this.animationCooldownMs,
      reduceMotion: reduceMotion ?? this.reduceMotion,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'enabled': enabled,
        'showOnLockScreen': showOnLockScreen,
        'showArtwork': showArtwork,
        'opacity': opacity,
        'sizeRatio': sizeRatio,
        'animateWhenActive': animateWhenActive,
        'animationCooldownMs': animationCooldownMs,
        'reduceMotion': reduceMotion,
      };

  static CompanionSettings fromMap(Map<dynamic, dynamic>? map) {
    final m = map ?? const <dynamic, dynamic>{};
    double clampDouble(Object? v, double fallback, double min, double max) {
      final n = (v as num?)?.toDouble() ?? fallback;
      if (n < min) return min;
      if (n > max) return max;
      return n;
    }

    return CompanionSettings(
      enabled: m['enabled'] == true,
      showOnLockScreen: m['showOnLockScreen'] == true,
      showArtwork: m['showArtwork'] != false,
      opacity: clampDouble(m['opacity'], 1.0, 0.2, 1.0),
      sizeRatio: clampDouble(m['sizeRatio'], 1.0, 0.5, 1.5),
      animateWhenActive: m['animateWhenActive'] != false,
      animationCooldownMs:
          ((m['animationCooldownMs'] as num?)?.toInt() ?? 30000).clamp(0, 300000),
      reduceMotion: m['reduceMotion'] == true,
    );
  }
}

class CompanionCooldown {
  final int durationMs;
  DateTime? _lastEmitted;

  CompanionCooldown({required this.durationMs});

  bool canEmit(DateTime now) {
    final last = _lastEmitted;
    if (last == null) return true;
    return now.difference(last).inMilliseconds >= durationMs;
  }

  void markEmitted(DateTime now) {
    _lastEmitted = now;
  }
}
