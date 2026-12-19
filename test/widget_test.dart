import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:a_music_player/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.a.musicplayer/player');

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'getTracks':
          return <dynamic>[];
        case 'getState':
          return <String, dynamic>{'isPlaying': false};
        default:
          return null;
      }
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('shows the A identity and three main destinations', (tester) async {
    await tester.pumpWidget(const AMusicApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('A'), findsOneWidget);
    expect(find.text('YOUR MUSIC'), findsOneWidget);
    expect(find.text('Library'), findsOneWidget);
    expect(find.text('Playing'), findsOneWidget);
    expect(find.text('Sound'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
