import '../domain/entities.dart';

/// Maps authoritative playback state to Companion events.
///
/// Pure logic only: no playback control, no platform channels, no UI.
class CompanionController {
  CompanionEvent? _currentEvent;
  String? _lastTrackId;
  final CompanionCooldown _cooldown;

  CompanionController({CompanionCooldown? cooldown})
      : _cooldown = cooldown ?? CompanionCooldown(durationMs: 30000);

  CompanionEvent? get currentEvent => _currentEvent;

  /// Evaluates a playback snapshot.
  ///
  /// Expected keys (when present): `isPlaying` (bool), `trackId` (String?),
  /// `hasError` (bool).
  CompanionEvent? evaluate(Map<dynamic, dynamic> playerState, {DateTime? now}) {
    final time = now ?? DateTime.now();
    final isPlaying = playerState['isPlaying'] == true;
    final trackId = playerState['trackId']?.toString();
    final hasError = playerState['hasError'] == true;

    CompanionEvent next;
    if (hasError) {
      next = CompanionEvent.error;
    } else if (trackId == null || trackId.isEmpty) {
      next = CompanionEvent.idle;
    } else if (isPlaying) {
      next = (trackId != _lastTrackId)
          ? CompanionEvent.trackChanged
          : CompanionEvent.playing;
    } else {
      next = CompanionEvent.paused;
    }

    final trackChanged = trackId != null && trackId != _lastTrackId;
    _lastTrackId = trackId;

    // Track changes bypass cooldown; other events are rate-limited.
    if (!trackChanged && !_cooldown.canEmit(time)) return null;

    _cooldown.markEmitted(time);
    _currentEvent = next;
    return next;
  }
}
