/// CompanionController maps authoritative playback state to Companion events
/// and applies priority/cooldown/performance policy.

import 'package:a_music_player/main.dart';

/// Observes the [PlayerHomeState] and emits [CompanionEvent] values.
class CompanionController {
  /// The most recently emitted event.
  CompanionEvent? _currentEvent;

  /// Cooldown to prevent rapid event emission.
  final CompanionCooldown _cooldown;

  CompanionController({CompanionCooldown? cooldown})
    : _cooldown = cooldown ?? CompanionCooldown(duration: const Duration(seconds: 30));

  /// Analyze the [playerState] and return the resulting [CompanionEvent], if any.
  CompanionEvent? evaluate(dynamic playerState) {
    // Apply cooldown to prevent rapid emission.
    if (!_cooldown.canEmit()) return null;

    final isPlaying = playerState['isPlaying'] == true;
    final trackId = playerState['trackId'] as String?;
    final repeatMode = (playerState['repeatMode'] as num?)?.toInt() ?? 0;

    // Determine the event based on playback state.
    CompanionEvent? event;
    if (isPlaying) {
      if (trackId != null) {
        event = CompanionEvent.trackChanged;
      } else {
        event = CompanionEvent.playing;
      }
    } else {
      event = CompanionEvent.paused;
    }

    // Mark as emitted and return.
    _cooldown.markEmitted();
    _currentEvent = event;
    return event;
  }

  /// Return the most recently emitted event, or null if none.
  CompanionEvent? get currentEvent => _currentEvent;
}