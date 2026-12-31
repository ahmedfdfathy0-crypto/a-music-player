/// Pure helpers for mapping native playback state to UI presentation.
///
/// This does NOT determine physical audible output.
class PlaybackPresentation {
  const PlaybackPresentation({
    required this.showPause,
    required this.isBuffering,
    required this.isSuppressed,
  });

  final bool showPause;
  final bool isBuffering;
  final bool isSuppressed;

  static const int stateIdle = 1;
  static const int stateBuffering = 2;
  static const int stateReady = 3;
  static const int stateEnded = 4;

  static PlaybackPresentation fromState(Map<dynamic, dynamic> state) {
    final isPlaying = state['isPlaying'] == true;
    final hasPlayWhenReady = state.containsKey('playWhenReady');
    final playWhenReady = state['playWhenReady'] == true;
    final playbackState = (state['playbackState'] as num?)?.toInt();
    final suppressionReason = (state['playbackSuppressionReason'] as num?)?.toInt() ?? 0;
    final hasQueue = state['hasQueue'] == true;

    // If native snapshot doesn't expose intent/state (older bridge), fall back.
    final intentToPlay = hasPlayWhenReady ? playWhenReady : isPlaying;
    final isBuffering = intentToPlay && playbackState == stateBuffering;
    final isSuppressed = intentToPlay && suppressionReason != 0;
    final ended = playbackState == stateEnded;
    final idleNoQueue = playbackState == stateIdle && !hasQueue;

    final showPause = isPlaying || (intentToPlay && !ended && !idleNoQueue);
    return PlaybackPresentation(
      showPause: showPause,
      isBuffering: isBuffering,
      isSuppressed: isSuppressed,
    );
  }
}
