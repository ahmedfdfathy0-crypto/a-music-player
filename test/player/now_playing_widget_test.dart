import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:a_music_player/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const player = MethodChannel('com.a.musicplayer/player');
  const dsp = MethodChannel('com.a.musicplayer/dsp');
  const settings = MethodChannel('com.a.musicplayer/settings');

  void mockChannels({
    List<Map<String, dynamic>> tracks = const [],
    Map<String, dynamic> state = const {'isPlaying': false},
  }) {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(player, (call) async {
      switch (call.method) {
        case 'getTracks':
          return tracks;
        case 'getState':
          return state;
        case 'getQueue':
          return <dynamic>[];
        default:
          return null;
      }
    });
    messenger.setMockMethodCallHandler(dsp, (call) async {
      if (call.method == 'getDspState') {
        return <String, dynamic>{
          'processed': false,
          'mode': 'airpods',
          'bass': 0.0,
          'clarity': 0.35,
          'spatial': false,
          'orbitSpeed': 1.0,
          'orbitDepth': 0.6,
          'orbitDirection': 1,
          'speed': 1.0,
          'lockPitch': true,
        };
      }
      return null;
    });
    messenger.setMockMethodCallHandler(settings, (call) async {
      if (call.method == 'getSettings') {
        return <String, dynamic>{
          'accentIndex': 0,
          'blend': 0.35,
          'pureBlack': false,
          'sortMode': 0,
          'favorites': <String>[],
          'isWelcomeSeen': true,
        };
      }
      if (call.method == 'isWelcomeSeen') return true;
      return null;
    });
  }

  void clearChannels() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(player, null);
    messenger.setMockMethodCallHandler(dsp, null);
    messenger.setMockMethodCallHandler(settings, null);
  }

  tearDown(clearChannels);

  testWidgets('Now Playing shows localized empty state when no track is selected',
      (tester) async {
    mockChannels();
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const AMusicApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Navigate to Playing tab.
    final playing = find.text('Playing');
    expect(playing, findsWidgets);
    await tester.tap(playing.first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(
      find.text('Choose a track from your library to start listening.'),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Now Playing renders current track metadata from authoritative state',
      (tester) async {
    mockChannels(
      tracks: [
        {
          'id': '1',
          'title': 'Test Song',
          'artist': 'Test Artist',
          'uri': 'content://media/1',
          'durationMs': 123000,
          'album': 'Test Album',
          'albumId': 10,
        }
      ],
      state: {
        'isPlaying': true,
        'trackId': '1',
        'positionMs': 1000,
        'durationMs': 123000,
        'shuffleEnabled': false,
        'repeatMode': 0,
      },
    );
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const AMusicApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final playing = find.text('Playing');
    expect(playing, findsWidgets);
    await tester.tap(playing.first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Test Song'), findsWidgets);
    expect(find.text('Test Artist'), findsWidgets);
    // Play/pause control should reflect playing state.
    expect(find.byIcon(Icons.pause_rounded), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
