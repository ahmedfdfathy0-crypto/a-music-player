// Flutter 3.50 deprecates the bundled Material library in favor of the external
// material_ui package; this project deliberately stays on Flutter's bundled API.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// One tab above the desktop track table (the library or a playlist).
class DesktopPlaylistTab {
  const DesktopPlaylistTab({
    required this.id,
    required this.label,
    this.count,
    this.icon,
    this.closable = false,
  });

  final String id;
  final String label;
  final int? count;
  final IconData? icon;
  final bool closable;
}

/// Foobar-style playlist tab strip: compact tabs with an accent underline.
class DesktopPlaylistTabs extends StatelessWidget {
  const DesktopPlaylistTabs({
    super.key,
    required this.tabs,
    required this.activeId,
    required this.accent,
    required this.onSelect,
    this.onClose,
    this.onMenu,
    this.onAdd,
    this.addTooltip = 'Add',
  });

  final List<DesktopPlaylistTab> tabs;
  final String activeId;
  final Color accent;
  final ValueChanged<String> onSelect;
  final ValueChanged<String>? onClose;

  /// Right click on a tab: tab id plus the global tap position.
  final void Function(String id, Offset globalPosition)? onMenu;
  final VoidCallback? onAdd;
  final String addTooltip;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 32,
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [for (final tab in tabs) _tab(tab)],
              ),
            ),
          ),
          if (onAdd != null)
            IconButton(
              tooltip: addTooltip,
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 30, height: 28),
              onPressed: onAdd,
              icon: Icon(Icons.add_rounded, size: 17, color: accent),
            ),
        ],
      ),
    );
  }

  Widget _tab(DesktopPlaylistTab tab) {
    final active = tab.id == activeId;
    return GestureDetector(
      onSecondaryTapDown: onMenu == null
          ? null
          : (details) => onMenu!(tab.id, details.globalPosition),
      child: Material(
        color: active ? accent.withValues(alpha: .10) : Colors.transparent,
        child: InkWell(
          onTap: () => onSelect(tab.id),
          child: Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  width: 2,
                  color: active ? accent : Colors.transparent,
                ),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (tab.icon != null) ...[
                  Icon(
                    tab.icon,
                    size: 13,
                    color: active ? accent : Colors.white54,
                  ),
                  const SizedBox(width: 5),
                ],
                Text(
                  tab.label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: active ? Colors.white : Colors.white70,
                  ),
                ),
                if (tab.count != null) ...[
                  const SizedBox(width: 5),
                  Text(
                    '${tab.count}',
                    style: TextStyle(
                      fontSize: 10,
                      color: active
                          ? accent
                          : Colors.white.withValues(alpha: .38),
                    ),
                  ),
                ],
                if (tab.closable && onClose != null) ...[
                  const SizedBox(width: 4),
                  InkWell(
                    onTap: () => onClose!(tab.id),
                    child: const Padding(
                      padding: EdgeInsets.all(2),
                      child: Icon(
                        Icons.close_rounded,
                        size: 12,
                        color: Colors.white38,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
