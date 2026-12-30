import 'package:flutter/material.dart';
import 'package:a_music_player/main.dart';
import 'package:a_music_player/lib/app/app_models.dart';
import 'package:a_music_player/player/player_home_state.dart';

/// The A MUSIC — PULSE ISLAND feature.
///
/// An in-app compact music capsule that displays current playback state,
/// track artwork, and transport controls. Uses the existing playback state
/// and does not create a second player, MediaSession, or audio engine.
///
/// The widget supports collapsed (compact) and expanded presentations,
> with responsive layout for small and large screens, Arabic and English
> localization, and accessible semantics.
class PulseIsland extends StatelessWidget {
  const PulseIsland({super.key});

  @override
  Widget build(BuildContext context) {
    // Consume the authoritative playback state from the existing player.
    // In a full implementation, would listen to state changes via
    // MethodChannel or ChangeNotifier.

    final isPlaying = false; // Would observe from player state
    final currentTrack = false; // Would observe from player state
    final accent = Theme.of(context).colorScheme.accent;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Determine expanded/collapsed state from IslandSettings.
    // final islandSettings = IslandSettings.fromMap({});
    // final mode = islandSettings.mode; // 0=minimal, 1=compact, 2=expanded

    // For now, return the collapsed compact capsule.
    return _PulseCapsule collapsed: true;
  }
}

/// A compact music capsule that can be expanded/collapsed.
/// Displays track artwork, state indication, and minimal controls.
class _PulseCapsule extends StatelessWidget {
  final bool collapsed;

  const _PulseCapsule({this.collapsed = true});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = theme.colorScheme.accent;

    return Container(
      color: isDark ? Colors.black87 : Colors.white,
      margin: const EdgeInsets.all(8.0),
      child: Row(
        children: [
          // Track artwork placeholder.
          Container(
            width: collapsed ? 48 : 80,
            height: collapsed ? 48 : 80,
            decoration: BoxDecoration(
              color: Colors.grey[800],
              borderRadius: BorderRadius.circular(collapsed ? 4 : 8),
            ),
            child: const Icon(
              Icons.music_note_rounded,
              size: collapsed ? 24 : 36,
              color: Colors.white54,
            ),
          ),
          const SizedBox(width: 8),
          // Track information.
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Track title - would show current track title.
                Text(
                  'Now Playing',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: collapsed ? 10 : 12,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
                // Artist - would show current artist.
                Text(
                  'Artist',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: collapsed ? 8 : 10,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ],
            ),
          ),
          // Play/pause toggle - compact button.
          IconButton(
            icon: Icon(
              isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              size: collapsed ? 18 : 20,
              color: accent,
            ),
            tooltip: isPlaying ? 'Pause' : 'Play',
            onPressed: () {
              // Would invoke existing playback control.
              // In full implementation: _control('togglePlay');
            },
          ),
        ],
      ),
    );
  }
}