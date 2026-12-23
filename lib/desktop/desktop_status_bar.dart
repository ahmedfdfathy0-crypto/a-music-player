// Flutter 3.50 deprecates the bundled Material library in favor of the external
// material_ui package; this project deliberately stays on Flutter's bundled API.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// One-line status strip under the desktop shell.
///
/// It only lays out strings the app already formatted, so the real audio
/// figures stay in [main.dart] where the player state lives.
class DesktopStatusBar extends StatelessWidget {
  const DesktopStatusBar({
    super.key,
    required this.accent,
    this.left = const [],
    this.center = const [],
    this.right = const [],
    this.playing = false,
  });

  final Color accent;

  /// Segments joined with a middle dot, from the start edge.
  final List<String> left;
  final List<String> center;
  final List<String> right;

  /// Draws a small accent dot before the first segment.
  final bool playing;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 25,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: const BoxDecoration(
        color: Color(0xFF0A0A0A),
        border: Border(top: BorderSide(color: Colors.white12)),
      ),
      child: Row(
        children: [
          if (playing)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent,
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: .6),
                      blurRadius: 6,
                    ),
                  ],
                ),
              ),
            ),
          Expanded(child: _segments(left, Colors.white70)),
          if (center.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: _segments(center, Colors.white54),
            ),
          if (right.isNotEmpty) _segments(right, Colors.white54),
        ],
      ),
    );
  }

  Widget _segments(List<String> parts, Color color) {
    return Text(
      parts.join('  ·  '),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 10.5, color: color),
    );
  }
}
