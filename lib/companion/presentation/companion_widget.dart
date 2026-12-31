import 'package:flutter/material.dart';

/// A minimal in-app companion widget that observes playback state and
/// displays a compact capsule with track artwork and playback controls.
///
/// This widget is feature-flagged and disabled by default. It does not
/// create a second playback authority; it consumes the existing player
/// state and delegates commands to existing playback controls.
class CompanionWidget extends StatelessWidget {
  const CompanionWidget({super.key});

  @override
  Widget build(BuildContext context) {
    // TODO: In a full implementation, this widget would listen to the
    // player state changes and display a compact music capsule.
    // For now, return a placeholder that respects the feature flag.

    // Check if companion is enabled (placeholder - would check settings)
    final isEnabled = false; // Would check CompanionSettings.enabled

    if (!isEnabled) {
      // Hidden by default per the integration plan.
      return const SizedBox.shrink();
    }

    // Compact companion capsule when visible.
    return _CompactCompanionCapsule();
  }
}

/// A compact music capsule containing track artwork and playback controls.
/// Laid out responsively for small and large screens.
class _CompactCompanionCapsule extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Use existing playback state via Theme and context.
    // In full implementation, would listen to player state changes.

    return Container(
      color: isDark ? Colors.black : Colors.white,
      padding: const EdgeInsets.all(8.0),
      child: Row(
        children: [
          // Artwork placeholder - would show current track artwork.
          const Icon(
            Icons.music_note_rounded,
            size: 32,
            color: Colors.white54,
          ),
          const SizedBox(width: 8),
          // Track information placeholder.
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Track Title',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
                Text(
                  'Artist Name',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ],
            ),
          ),
          // Play/pause button - delegates to existing playback control.
          IconButton(
            icon: const Icon(
              Icons.play_arrow_rounded,
              size: 20,
              color: Colors.white,
            ),
            tooltip: 'Play',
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