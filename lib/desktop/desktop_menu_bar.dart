// Flutter 3.50 deprecates the bundled Material library in favor of the external
// material_ui package; this project deliberately stays on Flutter's bundled API.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// One clickable line in a [DesktopMenu].
class DesktopMenuEntry {
  const DesktopMenuEntry({
    required this.label,
    this.shortcut = '',
    this.icon,
    this.enabled = true,
    this.danger = false,
    this.onSelected,
  });

  /// A horizontal rule between two groups of entries.
  const DesktopMenuEntry.separator()
      : label = '',
        shortcut = '',
        icon = null,
        enabled = false,
        danger = false,
        onSelected = null;

  final String label;
  final String shortcut;
  final IconData? icon;
  final bool enabled;
  final bool danger;
  final VoidCallback? onSelected;

  bool get isSeparator => label.isEmpty && icon == null && onSelected == null;
}

/// One top-level menu, e.g. File or Playback.
class DesktopMenu {
  const DesktopMenu({required this.label, required this.entries});

  final String label;
  final List<DesktopMenuEntry> entries;
}

/// The foobar-style menu bar: plain labels that open dropdown menus.
class DesktopMenuBar extends StatelessWidget {
  const DesktopMenuBar({
    super.key,
    required this.menus,
    required this.accent,
  });

  final List<DesktopMenu> menus;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 26,
      decoration: const BoxDecoration(
        color: Color(0xFF0A0A0A),
        border: Border(bottom: BorderSide(color: Colors.white10)),
      ),
      child: Row(
        children: [
          const SizedBox(width: 4),
          for (final menu in menus) _menu(menu),
        ],
      ),
    );
  }

  Widget _menu(DesktopMenu menu) {
    final enabled = menu.entries.any((e) => !e.isSeparator && e.enabled);
    return PopupMenuButton<int>(
      tooltip: '',
      enabled: enabled,
      color: const Color(0xFF161616),
      position: PopupMenuPosition.under,
      onSelected: (index) => menu.entries[index].onSelected?.call(),
      itemBuilder: (context) => [
        for (var i = 0; i < menu.entries.length; i++)
          if (menu.entries[i].isSeparator)
            const PopupMenuDivider()
          else
            PopupMenuItem<int>(
              value: i,
              enabled: menu.entries[i].enabled && menu.entries[i].onSelected != null,
              height: 34,
              child: _entry(menu.entries[i]),
            ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Center(
          child: Text(
            menu.label,
            style: TextStyle(
              fontSize: 11.5,
              color: enabled ? Colors.white70 : Colors.white24,
            ),
          ),
        ),
      ),
    );
  }

  Widget _entry(DesktopMenuEntry entry) {
    final color = entry.danger ? const Color(0xFFFF5252) : Colors.white;
    return Row(
      children: [
        SizedBox(
          width: 20,
          child: entry.icon == null
              ? null
              : Icon(entry.icon, size: 14, color: color.withValues(alpha: .8)),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            entry.label,
            style: TextStyle(fontSize: 12.5, color: color),
          ),
        ),
        if (entry.shortcut.isNotEmpty) ...[
          const SizedBox(width: 24),
          Text(
            entry.shortcut,
            style: TextStyle(
              fontSize: 10.5,
              color: Colors.white.withValues(alpha: .38),
            ),
          ),
        ],
      ],
    );
  }
}
