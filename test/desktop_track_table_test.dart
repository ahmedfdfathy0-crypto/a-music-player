import 'package:flutter/services.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:a_music_player/desktop/desktop_track_table.dart';

void main() {
  const columns = [
    DesktopColumn(id: 'title', label: 'Title', flex: true),
    DesktopColumn(id: 'artist', label: 'Artist'),
  ];
  const rows = [
    DesktopTrackRow(id: 'a', cells: {'title': 'Alpha', 'artist': 'One'}),
    DesktopTrackRow(id: 'b', cells: {'title': 'Beta', 'artist': 'Two'}),
  ];

  Widget wrap(Widget child) => MaterialApp(
        home: Scaffold(
          body: SizedBox(width: 800, height: 400, child: child),
        ),
      );

  testWidgets('header click reports the column to sort by', (tester) async {
    final sorted = <String>[];
    await tester.pumpWidget(
      wrap(
        DesktopTrackTable(
          rows: rows,
          columns: columns,
          accent: Colors.red,
          sortId: 'title',
          sortAscending: true,
          onSort: sorted.add,
          onPlay: (_) {},
          onContext: (_, _) {},
        ),
      ),
    );

    await tester.tap(find.text('Artist'));
    expect(sorted, ['artist']);
    // The active column shows its direction arrow.
    expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);
  });

  testWidgets('rows select, move with the keyboard and play', (tester) async {
    final played = <String>[];
    var selection = <DesktopTrackRow>[];
    await tester.pumpWidget(
      wrap(
        DesktopTrackTable(
          rows: rows,
          columns: columns,
          accent: Colors.red,
          sortId: '',
          sortAscending: true,
          onSort: (_) {},
          onPlay: (row) => played.add(row.id),
          onContext: (_, _) {},
          onSelectionChanged: (selected) => selection = selected,
        ),
      ),
    );

    // Single click selects and focuses the table. The row also listens for
    // double clicks, so the single tap resolves after the double-tap timeout.
    await tester.tap(find.text('Alpha'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(selection.map((row) => row.id), ['a']);

    // Arrow down moves the cursor to the next row.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(selection.map((row) => row.id), ['b']);

    // Double click plays the row (the taps must be apart by the minimum
    // double-tap time but closer than its timeout).
    await tester.tap(find.text('Beta'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('Beta'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(played, ['b']);
  });
}
