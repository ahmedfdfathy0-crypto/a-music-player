// Flutter 3.50 deprecates the bundled Material library in favor of the external
// material_ui package; this project deliberately stays on Flutter's bundled API.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// The foobar-style frame around the desktop content:
/// menu bar, toolbar, [left] sources panel, body, [right] side panel and
/// the status bar, with draggable splitters between the panels.
class DesktopShell extends StatefulWidget {
  const DesktopShell({
    super.key,
    required this.menuBar,
    required this.toolbar,
    required this.body,
    required this.statusBar,
    this.left,
    this.right,
    this.leftWidth = 212,
    this.rightWidth = 302,
    this.minLeft = 168,
    this.maxLeft = 340,
    this.minRight = 220,
    this.maxRight = 480,
  });

  final Widget menuBar;
  final Widget toolbar;
  final Widget body;
  final Widget statusBar;

  /// Sources panel; null hides it.
  final Widget? left;

  /// Properties panel; null hides it.
  final Widget? right;

  final double leftWidth;
  final double rightWidth;
  final double minLeft;
  final double maxLeft;
  final double minRight;
  final double maxRight;

  @override
  State<DesktopShell> createState() => _DesktopShellState();
}

class _DesktopShellState extends State<DesktopShell> {
  late double _leftWidth = widget.leftWidth;
  late double _rightWidth = widget.rightWidth;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final sign = rtl ? -1.0 : 1.0;
    return Column(
      children: [
        widget.menuBar,
        widget.toolbar,
        const Divider(height: 1, color: Colors.white12),
        Expanded(
          child: Row(
            children: [
              if (widget.left != null) ...[
                SizedBox(width: _leftWidth, child: widget.left),
                _splitter(
                  onDrag: (dx) => setState(() {
                    _leftWidth = (_leftWidth + dx * sign)
                        .clamp(widget.minLeft, widget.maxLeft)
                        .toDouble();
                  }),
                ),
              ],
              Expanded(child: widget.body),
              if (widget.right != null) ...[
                _splitter(
                  onDrag: (dx) => setState(() {
                    _rightWidth = (_rightWidth - dx * sign)
                        .clamp(widget.minRight, widget.maxRight)
                        .toDouble();
                  }),
                ),
                SizedBox(width: _rightWidth, child: widget.right),
              ],
            ],
          ),
        ),
        widget.statusBar,
      ],
    );
  }

  Widget _splitter({required ValueChanged<double> onDrag}) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeLeftRight,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: (details) => onDrag(details.delta.dx),
        child: Container(
          width: 5,
          alignment: Alignment.center,
          color: Colors.transparent,
          child: Container(width: 1, color: Colors.white12),
        ),
      ),
    );
  }
}
