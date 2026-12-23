import 'dart:math' as math;

// Flutter 3.50 deprecates the bundled Material library in favor of the external
// material_ui package; this project deliberately stays on Flutter's bundled API.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// One column of the desktop track table.
///
/// The table itself is data-agnostic: the app fills [DesktopTrackRow.cells]
/// with display text and reacts to [onSort] by reordering its own track list.
class DesktopColumn {
  const DesktopColumn({
    required this.id,
    required this.label,
    this.width = 96,
    this.minWidth = 44,
    this.numeric = false,
    this.flex = false,
  });

  /// Stable key used in [DesktopTrackRow.cells] and in sort callbacks.
  final String id;

  /// Already-translated header text.
  final String label;

  /// Initial width in logical pixels (fixed columns) or minimum (flex).
  final double width;

  /// Smallest width a resize drag can reach.
  final double minWidth;

  /// Numbers align to the end edge and sort as numbers.
  final bool numeric;

  /// A flex column takes the leftover width instead of [width].
  final bool flex;
}

/// One row of the desktop track table: display text per column id.
class DesktopTrackRow {
  const DesktopTrackRow({required this.id, required this.cells});

  /// Track id; selection and the current-track highlight use it.
  final String id;

  /// Column id -> text. The `index` column is filled in by the table.
  final Map<String, String> cells;
}

/// Dense, sortable, resizable track table in the foobar2000 spirit.
///
/// Single click selects, double click plays, right click selects and opens a
/// context menu, and the arrow keys move the selection while it has focus.
class DesktopTrackTable extends StatefulWidget {
  const DesktopTrackTable({
    super.key,
    required this.rows,
    required this.columns,
    required this.accent,
    required this.sortId,
    required this.sortAscending,
    required this.onSort,
    required this.onPlay,
    required this.onContext,
    this.onSelectionChanged,
    this.onTogglePlay,
    this.widths = const {},
    this.onWidthsChanged,
    this.currentId = '',
    this.playing = false,
    this.emptyMessage = 'No tracks',
  });

  final List<DesktopTrackRow> rows;
  final List<DesktopColumn> columns;
  final Color accent;

  /// Active sort column id; empty means the app's own order.
  final String sortId;
  final bool sortAscending;
  final ValueChanged<String> onSort;

  final ValueChanged<DesktopTrackRow> onPlay;

  /// Right click: the row under the pointer plus the global tap position.
  final void Function(DesktopTrackRow row, Offset globalPosition) onContext;

  final ValueChanged<List<DesktopTrackRow>>? onSelectionChanged;

  /// Space toggles playback, like foobar's playlist view.
  final VoidCallback? onTogglePlay;

  /// Restored column widths, by column id.
  final Map<String, double> widths;

  /// Fired after a resize drag so the app can persist the widths.
  final ValueChanged<Map<String, double>>? onWidthsChanged;

  final String currentId;
  final bool playing;
  final String emptyMessage;

  @override
  State<DesktopTrackTable> createState() => _DesktopTrackTableState();
}

class _DesktopTrackTableState extends State<DesktopTrackTable> {
  static const double _headerHeight = 28;
  static const double _rowHeight = 27;

  final _vertical = ScrollController();
  final _horizontal = ScrollController();
  final _focus = FocusNode(debugLabel: 'desktop-track-table');

  final Map<String, double> _widths = {};
  final Set<String> _selected = {};
  String? _anchorId;
  String? _hoveredId;

  @override
  void initState() {
    super.initState();
    _syncColumns();
  }

  @override
  void didUpdateWidget(covariant DesktopTrackTable old) {
    super.didUpdateWidget(old);
    _syncColumns();
    // Rows can disappear when the filter or the active playlist changes.
    final ids = {for (final row in widget.rows) row.id};
    final before = _selected.length;
    _selected.removeWhere((id) => !ids.contains(id));
    if (_selected.length != before) {
      _anchorId = _selected.isEmpty ? null : _anchorId;
      // This runs while the parent rebuilds, so notify after the frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _notifySelection();
      });
    }
  }

  @override
  void dispose() {
    _vertical.dispose();
    _horizontal.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _syncColumns() {
    for (final column in widget.columns) {
      _widths.putIfAbsent(
        column.id,
        () => widget.widths[column.id] ?? column.width,
      );
    }
  }

  List<DesktopTrackRow> get _selectedRows =>
      [for (final row in widget.rows) if (_selected.contains(row.id)) row];

  void _notifySelection() =>
      widget.onSelectionChanged?.call(List.unmodifiable(_selectedRows));

  void _select(int index, {bool toggle = false, bool range = false}) {
    if (index < 0 || index >= widget.rows.length) return;
    final id = widget.rows[index].id;
    setState(() {
      if (range && _anchorId != null) {
        final anchor = widget.rows.indexWhere((row) => row.id == _anchorId);
        if (anchor >= 0) {
          final from = math.min(anchor, index);
          final to = math.max(anchor, index);
          _selected
            ..clear()
            ..addAll([for (var i = from; i <= to; i++) widget.rows[i].id]);
          return;
        }
      }
      if (toggle) {
        if (!_selected.remove(id)) _selected.add(id);
        _anchorId = id;
      } else {
        _selected
          ..clear()
          ..add(id);
        _anchorId = id;
      }
    });
    _notifySelection();
  }

  void _tap(int index) {
    _focus.requestFocus();
    final keyboard = HardwareKeyboard.instance;
    _select(index, toggle: keyboard.isControlPressed, range: keyboard.isShiftPressed);
  }

  void _context(DesktopTrackRow row, Offset position) {
    if (!_selected.contains(row.id)) {
      final index = widget.rows.indexWhere((r) => r.id == row.id);
      _select(index);
    }
    widget.onContext(row, position);
  }

  int get _cursorIndex {
    if (_selected.isEmpty) return -1;
    final id = _anchorId ?? _selected.last;
    return widget.rows.indexWhere((row) => row.id == id);
  }

  void _reveal(int index) {
    if (!_vertical.hasClients) return;
    final offset = _vertical.position.pixels;
    final viewport = _vertical.position.viewportDimension;
    final top = index * _rowHeight;
    final bottom = top + _rowHeight;
    if (top < offset) {
      _vertical.jumpTo(top);
    } else if (bottom > offset + viewport) {
      _vertical.jumpTo(bottom - viewport);
    }
  }

  void _move(int delta) {
    if (widget.rows.isEmpty) return;
    final current = _cursorIndex;
    final next =
        current < 0 ? 0 : (current + delta).clamp(0, widget.rows.length - 1).toInt();
    _select(next);
    _reveal(next);
  }

  void _playSelected() {
    if (_selected.isEmpty && widget.rows.isNotEmpty) {
      _select(0);
    }
    final rows = _selectedRows;
    if (rows.isNotEmpty) widget.onPlay(rows.first);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowDown:
        _move(1);
      case LogicalKeyboardKey.arrowUp:
        _move(-1);
      case LogicalKeyboardKey.pageDown:
        _move(10);
      case LogicalKeyboardKey.pageUp:
        _move(-10);
      case LogicalKeyboardKey.home:
        if (widget.rows.isNotEmpty) {
          _select(0);
          _reveal(0);
        }
      case LogicalKeyboardKey.end:
        if (widget.rows.isNotEmpty) {
          final last = widget.rows.length - 1;
          _select(last);
          _reveal(last);
        }
      case LogicalKeyboardKey.enter:
      case LogicalKeyboardKey.numpadEnter:
        _playSelected();
      case LogicalKeyboardKey.space:
        widget.onTogglePlay?.call();
      case LogicalKeyboardKey.keyA when keyboard.isControlPressed:
        setState(() {
          _selected
            ..clear()
            ..addAll(widget.rows.map((row) => row.id));
        });
        _notifySelection();
      case LogicalKeyboardKey.escape:
        setState(() {
          _selected.clear();
          _anchorId = null;
        });
        _notifySelection();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _resize(DesktopColumn column, double delta) {
    setState(() {
      final current = _widths[column.id] ?? column.width;
      _widths[column.id] = math.max(column.minWidth, current + delta);
    });
    widget.onWidthsChanged?.call(Map.unmodifiable(_widths));
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focus,
      onKeyEvent: _onKey,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final widths = _layoutWidths(constraints.maxWidth);
          final total = widths.values.fold<double>(0, (sum, w) => sum + w);
          final empty = widget.rows.isEmpty;
          return Scrollbar(
            controller: _horizontal,
            thumbVisibility: total > constraints.maxWidth,
            child: SingleChildScrollView(
              controller: _horizontal,
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: math.max(total, constraints.maxWidth),
                height: constraints.maxHeight,
                child: Column(
                  children: [
                    _header(widths),
                    const Divider(height: 1, color: Colors.white12),
                    Expanded(
                      child: empty
                          ? Center(
                              child: Text(
                                widget.emptyMessage,
                                style: const TextStyle(
                                  color: Colors.white54,
                                  fontSize: 12,
                                ),
                              ),
                            )
                          : Scrollbar(
                              controller: _vertical,
                              child: ListView.builder(
                                controller: _vertical,
                                itemExtent: _rowHeight,
                                itemCount: widget.rows.length,
                                itemBuilder: (context, index) =>
                                    _row(index, widths),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Map<String, double> _layoutWidths(double available) {
    final result = <String, double>{};
    var fixed = 0.0;
    var flexCount = 0;
    for (final column in widget.columns) {
      if (column.flex) {
        flexCount++;
      } else {
        final width = _widths[column.id] ?? column.width;
        result[column.id] = width;
        fixed += width;
      }
    }
    if (flexCount > 0) {
      final leftover = math.max(0.0, available - fixed);
      for (final column in widget.columns.where((c) => c.flex)) {
        result[column.id] = math.max(
          column.minWidth,
          leftover / flexCount,
        );
      }
    }
    return result;
  }

  Widget _header(Map<String, double> widths) {
    return SizedBox(
      height: _headerHeight,
      child: Row(
        children: [
          for (final column in widget.columns)
            _headerCell(column, widths[column.id] ?? column.width),
        ],
      ),
    );
  }

  Widget _headerCell(DesktopColumn column, double width) {
    final active = widget.sortId == column.id;
    final align = column.numeric ? TextAlign.end : TextAlign.start;
    return SizedBox(
      width: width,
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => widget.onSort(column.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        column.label,
                        textAlign: align,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: .4,
                          color: active
                              ? widget.accent
                              : Colors.white.withValues(alpha: .62),
                        ),
                      ),
                    ),
                    if (active)
                      Icon(
                        widget.sortAscending
                            ? Icons.arrow_upward_rounded
                            : Icons.arrow_downward_rounded,
                        size: 12,
                        color: widget.accent,
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (!column.flex)
            MouseRegion(
              cursor: SystemMouseCursors.resizeLeftRight,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragUpdate: (details) =>
                    _resize(column, details.delta.dx),
                child: SizedBox(
                  width: 7,
                  child: Center(
                    child: Container(
                      width: 1,
                      color: Colors.white.withValues(alpha: .10),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _row(int index, Map<String, double> widths) {
    final row = widget.rows[index];
    final current = row.id == widget.currentId;
    final selected = _selected.contains(row.id);
    final hovered = row.id == _hoveredId;
    final accent = widget.accent;
    final background = current
        ? accent.withValues(alpha: .16)
        : selected
        ? accent.withValues(alpha: .10)
        : hovered
        ? Colors.white.withValues(alpha: .05)
        : index.isOdd
        ? Colors.white.withValues(alpha: .02)
        : Colors.transparent;
    return MouseRegion(
      onEnter: (_) => setState(() => _hoveredId = row.id),
      onExit: (_) => setState(() => _hoveredId = null),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _tap(index),
        onDoubleTap: () => widget.onPlay(row),
        onSecondaryTapDown: (details) => _context(row, details.globalPosition),
        child: Container(
          height: _rowHeight,
          color: background,
          child: Row(
            children: [
              for (final column in widget.columns)
                _cell(column, widths[column.id] ?? column.width, row, index,
                    current),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cell(
    DesktopColumn column,
    double width,
    DesktopTrackRow row,
    int index,
    bool current,
  ) {
    final text = column.id == 'index'
        ? '${index + 1}'
        : (row.cells[column.id] ?? '');
    final style = TextStyle(
      fontSize: 12,
      color: current
          ? widget.accent
          : column.id == 'title'
          ? Colors.white
          : Colors.white.withValues(alpha: .72),
      fontWeight: current && column.id == 'title' ? FontWeight.w700 : FontWeight.w400,
    );
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            if (column.id == 'title' && current) ...[
              Icon(
                widget.playing
                    ? Icons.graphic_eq_rounded
                    : Icons.play_arrow_rounded,
                size: 13,
                color: widget.accent,
              ),
              const SizedBox(width: 5),
            ],
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: column.numeric ? TextAlign.end : TextAlign.start,
                style: style,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
