// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:a_music_player/player/music_island.dart';

void main() {
  Widget host(Widget child) => MaterialApp(
        home: Scaffold(body: Center(child: SizedBox(width: 360, child: child))),
      );

  testWidgets('disabled island renders nothing', (tester) async {
    await tester.pumpWidget(host(MusicIsland(
      title: 'T',
      artist: 'A',
      artwork: const ColoredBox(color: Colors.black),
      playing: true,
      positionMs: 0,
      durationMs: 1000,
      expanded: false,
      onPlayPause: () {},
      onNext: () {},
      onPrevious: () {},
      onOpenNowPlaying: () {},
      onToggleExpanded: () {},
      accent: Colors.red,
      reducedMotion: false,
      enabled: false,
    )));

    expect(find.text('T'), findsNothing);
    expect(find.byType(MusicIsland), findsOneWidget);
  });

  testWidgets('compact island shows metadata and dispatches play/pause', (tester) async {
    var playPause = 0;
    var toggled = 0;
    await tester.pumpWidget(host(MusicIsland(
      title: 'Song',
      artist: 'Artist',
      artwork: const ColoredBox(color: Colors.black),
      playing: false,
      positionMs: 500,
      durationMs: 1000,
      expanded: false,
      onPlayPause: () => playPause++,
      onNext: () {},
      onPrevious: () {},
      onOpenNowPlaying: () {},
      onToggleExpanded: () => toggled++,
      accent: Colors.red,
      reducedMotion: true,
      playLabel: 'Play',
      pauseLabel: 'Pause',
      expandLabel: 'Expand',
      collapseLabel: 'Collapse',
    )));

    expect(find.text('Song'), findsOneWidget);
    expect(find.text('Artist'), findsOneWidget);
    await tester.tap(find.byTooltip('Play'));
    await tester.pump();
    expect(playPause, 1);
    await tester.tap(find.byTooltip('Expand'));
    await tester.pump();
    expect(toggled, 1);
  });

  testWidgets('expanded island shows transport controls and dispatches commands', (tester) async {
    var next = 0;
    var prev = 0;
    await tester.pumpWidget(host(MusicIsland(
      title: 'Song',
      artist: 'Artist',
      artwork: const ColoredBox(color: Colors.black),
      playing: true,
      positionMs: 500,
      durationMs: 1000,
      expanded: true,
      onPlayPause: () {},
      onNext: () => next++,
      onPrevious: () => prev++,
      onOpenNowPlaying: () {},
      onToggleExpanded: () {},
      accent: Colors.red,
      reducedMotion: true,
      nextLabel: 'Next',
      previousLabel: 'Previous',
      pauseLabel: 'Pause',
    )));

    expect(find.byTooltip('Previous'), findsOneWidget);
    expect(find.byTooltip('Next'), findsOneWidget);
    await tester.tap(find.byTooltip('Next'));
    await tester.tap(find.byTooltip('Previous'));
    await tester.pump();
    expect(next, 1);
    expect(prev, 1);
  });
}
