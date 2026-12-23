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

  void mockChannels() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(player, (call) async {
      switch (call.method) {
        case 'getTracks':
          return <dynamic>[];
        case 'getState':
          return <String, dynamic>{'isPlaying': false};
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
        };
      }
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

  setUp(mockChannels);
  tearDown(clearChannels);

  testWidgets('shows the A identity and four main destinations', (tester) async {
    await tester.pumpWidget(const AMusicApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('A'), findsAtLeastNWidgets(1));
    expect(find.text('YOUR MUSIC'), findsOneWidget);
    expect(find.text('Library'), findsOneWidget);
    expect(find.text('Playing'), findsOneWidget);
    expect(find.text('Sound'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('sound tab exposes bass and 8D controls together', (tester) async {
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Sound'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.scrollUntilVisible(
      find.text('BASS'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('BASS'), findsOneWidget);
    // The 8D card is further down the scrollable sound view.
    await tester.scrollUntilVisible(
      find.text('8D ORBIT'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('8D ORBIT'), findsOneWidget);
    expect(find.text('DIRECTION'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('online screen hosts the browser card with site shortcuts', (tester) async {
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(player, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'getTracks':
          return <dynamic>[];
        case 'getState':
          return <String, dynamic>{'isPlaying': false};
        case 'searchOnline':
          return <dynamic>[];
        default:
          return null;
      }
    });

    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Online'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Free music browser'), findsOneWidget);
    expect(find.text('SoundCloud'), findsOneWidget);

    await tester.tap(find.text('SoundCloud'));
    await tester.pump();

    final browserCall = calls.lastWhere((call) => call.method == 'openWebBrowser');
    expect((browserCall.arguments as Map)['url'], 'https://soundcloud.com');

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('settings tab exposes theme customization', (tester) async {
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Settings'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.scrollUntilVisible(
      find.text('THEME'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('THEME'), findsOneWidget);
    expect(find.text('BACKGROUND BLEND'), findsOneWidget);
    // The OLED switch sits lower in the theme card.
    await tester.scrollUntilVisible(
      find.text('Pure OLED black'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Pure OLED black'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
