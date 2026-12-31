// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// In-app Music Island (Pulse Island 2.0) — a compact, playback-driven surface.
///
/// Presentation-only: receives authoritative playback state/commands from the
/// existing player; owns no audio engine, queue, MediaSession, or timers.
class MusicIsland extends StatelessWidget {
  const MusicIsland({
    super.key,
    required this.title,
    required this.artist,
    required this.artwork,
    required this.playing,
    required this.positionMs,
    required this.durationMs,
    required this.expanded,
    required this.onPlayPause,
    required this.onNext,
    required this.onPrevious,
    required this.onOpenNowPlaying,
    required this.onToggleExpanded,
    required this.accent,
    required this.reducedMotion,
    this.enabled = true,
    this.semanticsLabel = 'Music Island',
    this.playLabel = 'Play',
    this.pauseLabel = 'Pause',
    this.nextLabel = 'Next',
    this.previousLabel = 'Previous',
    this.expandLabel = 'Expand',
    this.collapseLabel = 'Collapse',
  });

  final String title;
  final String artist;
  final Widget artwork;
  final bool playing;
  final int positionMs;
  final int durationMs;
  final bool expanded;
  final VoidCallback onPlayPause;
  final VoidCallback onNext;
  final VoidCallback onPrevious;
  final VoidCallback onOpenNowPlaying;
  final VoidCallback onToggleExpanded;
  final Color accent;
  final bool reducedMotion;
  final bool enabled;
  final String semanticsLabel;
  final String playLabel;
  final String pauseLabel;
  final String nextLabel;
  final String previousLabel;
  final String expandLabel;
  final String collapseLabel;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return const SizedBox.shrink();
    final progress = durationMs > 0
        ? (positionMs.clamp(0, durationMs) / durationMs)
        : 0.0;
    final radius = BorderRadius.circular(expanded ? 28 : 24);
    final pad = EdgeInsets.symmetric(
      horizontal: expanded ? 16 : 12,
      vertical: expanded ? 14 : 10,
    );
    final playPauseLabel = playing ? pauseLabel : playLabel;

    final content = AnimatedSize(
      duration: reducedMotion ? Duration.zero : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(width: 44, height: 44, child: artwork),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onOpenNowPlaying,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: playPauseLabel,
                onPressed: onPlayPause,
                icon: Icon(
                  playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  color: Colors.white,
                ),
              ),
              IconButton(
                tooltip: expanded ? collapseLabel : expandLabel,
                onPressed: onToggleExpanded,
                icon: Icon(
                  expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  color: Colors.white70,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 3,
              backgroundColor: Colors.white12,
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
          if (expanded) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  tooltip: previousLabel,
                  onPressed: onPrevious,
                  icon: const Icon(Icons.skip_previous_rounded, color: Colors.white),
                ),
                IconButton(
                  tooltip: playPauseLabel,
                  onPressed: onPlayPause,
                  icon: Icon(
                    playing ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded,
                    color: accent,
                    size: 34,
                  ),
                ),
                IconButton(
                  tooltip: nextLabel,
                  onPressed: onNext,
                  icon: const Icon(Icons.skip_next_rounded, color: Colors.white),
                ),
              ],
            ),
          ],
        ],
      ),
    );

    return Semantics(
      container: true,
      label: semanticsLabel,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: onOpenNowPlaying,
          child: Ink(
            decoration: BoxDecoration(
              color: const Color(0xFF151515),
              borderRadius: radius,
              border: Border.all(color: Colors.white10),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Padding(padding: pad, child: content),
          ),
        ),
      ),
    );
  }
}
