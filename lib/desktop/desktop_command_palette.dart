// Flutter 3.50 deprecates the bundled Material library in favor of the external
// material_ui package; this project deliberately stays on Flutter's bundled API.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// One searchable action in the command palette.
class DesktopCommand {
  const DesktopCommand({
    required this.id,
    required this.label,
    required this.run,
    this.hint = '',
    this.icon,
  });

  final String id;
  final String label;

  /// Extra words the search matches, e.g. the category or a synonym.
  final String hint;
  final IconData? icon;
  final VoidCallback run;
}

/// Opens the Ctrl+K command palette and returns when it closes.
Future<void> showDesktopCommandPalette(
  BuildContext context, {
  required List<DesktopCommand> commands,
  required Color accent,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: .55),
    builder: (_) => _CommandPalette(commands: commands, accent: accent),
  );
}

class _CommandPalette extends StatefulWidget {
  const _CommandPalette({required this.commands, required this.accent});

  final List<DesktopCommand> commands;
  final Color accent;

  @override
  State<_CommandPalette> createState() => _CommandPaletteState();
}

class _CommandPaletteState extends State<_CommandPalette> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  int _index = 0;
  bool _closed = false;

  static const double _itemExtent = 36;

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<DesktopCommand> get _matches {
    final query = _controller.text.trim().toLowerCase();
    if (query.isEmpty) return widget.commands;
    return [
      for (final command in widget.commands)
        if (_matchesQuery(command, query)) command,
    ];
  }

  static bool _matchesQuery(DesktopCommand command, String query) {
    final haystack = '${command.label} ${command.hint}'.toLowerCase();
    if (haystack.contains(query)) return true;
    // Loose subsequence match: "pp" finds "Play / Pause".
    var position = 0;
    for (final rune in query.runes) {
      final next = haystack.indexOf(String.fromCharCode(rune), position);
      if (next < 0) return false;
      position = next + 1;
    }
    return true;
  }

  void _move(int delta) {
    final count = _matches.length;
    if (count == 0) return;
    setState(() => _index = (_index + delta).clamp(0, count - 1).toInt());
    if (_scroll.hasClients) {
      final target = (_index * _itemExtent)
          .clamp(0.0, _scroll.position.maxScrollExtent)
          .toDouble();
      _scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
      );
    }
  }

  void _run() {
    if (_closed) return;
    final matches = _matches;
    if (matches.isEmpty) return;
    _closed = true;
    final command = matches[_index.clamp(0, matches.length - 1).toInt()];
    Navigator.of(context).pop();
    command.run();
  }

  @override
  Widget build(BuildContext context) {
    final matches = _matches;
    if (_index >= matches.length) _index = matches.isEmpty ? 0 : matches.length - 1;
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.only(top: 72),
        child: Material(
          color: Colors.transparent,
          child: Container(
            width: 560,
            constraints: const BoxConstraints(maxHeight: 432),
            decoration: BoxDecoration(
              color: const Color(0xFF111111),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white12),
              boxShadow: const [
                BoxShadow(color: Colors.black54, blurRadius: 24, spreadRadius: 2),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
                  child: CallbackShortcuts(
                    bindings: {
                      const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                          _move(1),
                      const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                          _move(-1),
                      const SingleActivator(LogicalKeyboardKey.enter): _run,
                      const SingleActivator(LogicalKeyboardKey.numpadEnter): _run,
                    },
                    child: TextField(
                      controller: _controller,
                      autofocus: true,
                      onChanged: (_) => setState(() => _index = 0),
                      onSubmitted: (_) => _run(),
                      style: const TextStyle(fontSize: 14),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        hintText: 'Type a command…',
                        hintStyle: TextStyle(
                          color: Colors.white.withValues(alpha: .35),
                        ),
                        prefixIcon: Icon(
                          Icons.bolt_rounded,
                          color: widget.accent,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1, color: Colors.white12),
                Flexible(
                  child: matches.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(20),
                          child: Text(
                            'No matching command',
                            style: TextStyle(color: Colors.white54, fontSize: 12),
                          ),
                        )
                      : ListView.builder(
                          controller: _scroll,
                          shrinkWrap: true,
                          itemExtent: _itemExtent,
                          itemCount: matches.length,
                          itemBuilder: (context, index) => _item(
                            matches[index],
                            index == _index,
                            index,
                          ),
                        ),
                ),
                Container(
                  height: 24,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.centerLeft,
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: Colors.white10)),
                  ),
                  child: Text(
                    '↑↓ move   ·   Enter run   ·   Esc close',
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.white.withValues(alpha: .35),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(DesktopCommand command, bool highlighted, int index) {
    return MouseRegion(
      onEnter: (_) => setState(() => _index = index),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          setState(() => _index = index);
          _run();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          color: highlighted
              ? widget.accent.withValues(alpha: .14)
              : Colors.transparent,
          child: Row(
            children: [
              SizedBox(
                width: 24,
                child: command.icon == null
                    ? null
                    : Icon(
                        command.icon,
                        size: 15,
                        color: highlighted ? widget.accent : Colors.white54,
                      ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  command.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: highlighted ? Colors.white : Colors.white70,
                    fontWeight:
                        highlighted ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
              if (command.hint.isNotEmpty)
                Text(
                  command.hint,
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.white.withValues(alpha: .30),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
