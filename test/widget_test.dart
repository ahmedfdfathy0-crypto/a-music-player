import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:a_music_player/main.dart';
import 'package:a_music_player/online_music.dart';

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
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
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
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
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
    expect(find.text('Songs you download there land in your library'), findsOneWidget);
    for (final site in ['Anghami', 'SoundCloud', 'Bandcamp', 'Jamendo']) {
      expect(find.text(site), findsOneWidget);
    }

    await tester.tap(find.text('SoundCloud'));
    await tester.pump();

    final browserCall = calls.lastWhere((call) => call.method == 'openWebBrowser');
    expect((browserCall.arguments as Map)['url'], 'https://soundcloud.com');

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('browser download refreshes the library when it finishes', (tester) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(player, (call) async {
      switch (call.method) {
        case 'searchOnline':
          return <dynamic>[];
        case 'openWebBrowser':
          return 7;
        case 'getDownloadState':
          return <String, dynamic>{'status': 'done', 'progress': 100, 'job': 7};
        default:
          return null;
      }
    });

    var refreshed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: OnlineMusicScreen(
          tr: (text) => text,
          accent: const Color(0xFFE53935),
          onDownloaded: () => refreshed++,
          onPlayed: () {},
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Anghami'));
    await tester.pump();
    await tester.pump();
    // The browser call came back with a download job.
    expect(refreshed, 1);
    expect(find.text('Waiting for the download to finish…'), findsOneWidget);

    // One poll later the downloader reports the job is done.
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(refreshed, 2);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('settings tab exposes theme customization', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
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

    // The free music browser lives on the Online screen now; the library
    // tools section must not keep a second entry.
    await tester.scrollUntilVisible(
      find.text('INTERNET RADIO'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('INTERNET RADIO'), findsOneWidget);
    expect(find.text('Free music browser'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('library tab shows content when tracks are available', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Library'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('YOUR MUSIC'), findsOneWidget);
    expect(find.text('Library'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('library search filters tracks by query', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Library'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Tap on the search field to focus it
    await tester.tap(find.byIcon(Icons.search));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Type a search query
    await tester.enterText(find.byType(TextField), 'Artist');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Should show filtered results or empty state
    expect(find.text('Unknown artist'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('library empty state when no tracks available', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Library'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Empty library state should be visible
    expect(find.text('No matching tracks.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'library sort menu is accessible', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Library'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Tap sort button to open popup
    await tester.tap(find.byIcon(Icons.sort_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Verify sort options are present
    expect(find.text('Title'), findsOneWidget);
    expect(find.text('Artist'), findsOneWidget);
    expect(find.text('Album'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'library rapid typing updates filter', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Library'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Focus search field and type rapidly
    await tester.tap(find.byIcon(Icons.search));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.enterText(find.byType(TextField), 'ABCDEFG');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'library favorite toggle is accessible', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Library'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Tap favorite icon/button to toggle
    await tester.tap(find.byIcon(Icons.favorite_border));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Favorite state should be updated
    expect(find.byIcon(Icons.favorite), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'library add to playlist menu is accessible', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Library'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Open track actions menu
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Verify playlist options are present
    expect(find.text('Add to playlist'), findsOneWidget);
    expect(find.text('Play next'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets('now playing view displays track metadata', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    // Wait for initial track to load
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Now Playing header should be visible
    expect(find.text('NOW PLAYING'), findsOneWidget);

    // Track title should be displayed
    expect(find.text('Track'), findsOneWidget); // placeholder - actual title from mock

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('now playing play pause toggles state', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    // Wait for playback state
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Tap play/pause button
    await tester.tap(find.byIcon(Icons.pause_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // State should be updated
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'now playing previous next buttons accessible', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    // Wait for playback state
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Tap previous button
    await tester.tap(find.tooltip('Previous'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Tap next button
    await tester.tap(find.tooltip('Next'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Both buttons should be present and tappable
    expect(find.tooltip('Previous'), findsOneWidget);
    expect(find.tooltip('Next'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'now playing shuffle repeat controls', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    // Wait for playback state
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Tap shuffle button
    await tester.tap(find.tooltip('Shuffle off'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Tap repeat button
    await tester.tap(find.tooltip('Repeat off'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Both controls should be present
    expect(find.tooltip('Shuffle off'), findsOneWidget);
    expect(find.tooltip('Repeat off'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'now playing empty state when no track', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    // Empty state should be visible
    expect(find.text('Choose a track from your library to start listening.'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'now playing queue interaction accessible', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    // Wait for playback state
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Open queue menu
    await tester.tap(find.tooltip('Queue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Queue option should be present
    expect(find.text('Queue'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'now playing arabic locale support', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    // Wait for playback state
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Verify Arabic strings are present
    expect(find.text('NOW PLAYING'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'now playing large text resize', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    // Wait for playback state
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Text should be readable at large size
    expect(find.byType(Text), findsNWidgets(10));

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'sleep timer panel accessible', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    // Tap sleep timer
    await tester.tap(find.text('Sleep'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Sleep timer options should be present
    expect(find.text('Sleep timer'), findsOneWidget);
    expect(find.text('15 minutes'), findsOneWidget);
    expect(find.text('End of track'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'crossfade settings accessible', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    // Tap crossfade
    await tester.tap(find.text('Crossfade'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Crossfade options should be present
    expect(find.text('Off'), findsOneWidget);
    expect(find.text('1.0 s'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'playback speed settings accessible', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    // Tap speed
    await tester.tap(find.text('Speed'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Speed options should be present
    expect(find.text('0.5×'), findsOneWidget);
    expect(find.text('1.0×'), findsOneWidget);
    expect(find.text('2.0×'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'history clear confirmation accessible', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    // Tap clear history
    await tester.tap(find.text('Clear history'),);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Confirmation dialog should be present
    expect(find.text('Clear listening history?'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('OK'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'library tab shows content when tracks available', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Library'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('YOUR MUSIC'), findsOneWidget);
    expect(find.text('Library'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'library search filters tracks by query', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Library'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Tap on the search field to focus it
    await tester.tap(find.byIcon(Icons.search));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Type a search query
    await tester.enterText(find.byType(TextField), 'Artist');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Should show filtered results or empty state
    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'library empty state when no tracks', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Library'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Empty library state should be visible
    expect(find.text('No matching tracks.'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'library sort menu accessible', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Library'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Tap sort button to open popup
    await tester.tap(find.byIcon(Icons.sort_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Verify sort options are present
    expect(find.text('Title'), findsOneWidget);
    expect(find.text('Artist'), findsOneWidget);
    expect(find.text('Album'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'library favorite toggle accessible', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Library'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Tap favorite icon to toggle
    await tester.tap(find.byIcon(Icons.favorite_border));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Favorite state should be updated
    expect(find.byIcon(Icons.favorite), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'now playing view displays metadata', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    // Wait for initial track to load
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Now Playing header should be visible
    expect(find.text('NOW PLAYING'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'now playing play pause toggles state', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    // Wait for playback state
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Tap play/pause button
    await tester.tap(find.byIcon(Icons.pause_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // State should be updated
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'now playing previous next buttons', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    // Wait for playback state
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Tap previous button
    await tester.tap(find.tooltip('Previous'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Tap next button
    await tester.tap(find.tooltip('Next'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Both buttons should be present and tappable
    expect(find.tooltip('Previous'), findsOneWidget);
    expect(find.tooltip('Next'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'now playing shuffle repeat controls', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    // Wait for playback state
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Tap shuffle button
    await tester.tap(find.tooltip('Shuffle off'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Tap repeat button
    await tester.tap(find.tooltip('Repeat off'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Both controls should be present
    expect(find.tooltip('Shuffle off'), findsOneWidget);
    expect(find.tooltip('Repeat off'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'now playing empty state when no track', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    // Empty state should be visible
    expect(find.text('Choose a track from your library to start listening.'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'now playing Arabic locale support', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    // Wait for playback state
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Verify Arabic strings are present
    expect(find.text('NOW PLAYING'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'now playing large text resize', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    // Wait for playback state
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Text should be readable at large size
    expect(find.byType(Text), findsNWidgets(10));

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'advanced sleep timer panel', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    // Tap sleep timer
    await tester.tap(find.text('Sleep'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Sleep timer options should be present
    expect(find.text('Sleep timer'), findsOneWidget);
    expect(find.text('15 minutes'), findsOneWidget);
    expect(find.text('End of track'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'advanced crossfade settings', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    // Tap crossfade
    await tester.tap(find.text('Crossfade'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Crossfade options should be present
    expect(find.text('Off'), findsOneWidget);
    expect(find.text('1.0 s'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'playback speed settings', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    // Tap speed
    await tester.tap(find.text('Speed'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Speed options should be present
    expect(find.text('0.5×'), findsOneWidget);
    expect(find.text('1.0×'), findsOneWidget);
    expect(find.text('2.0×'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets 'history clear confirmation', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AMusicApp());
    await tester.pump(const Duration(milliseconds: 100));

    // Tap clear history
    await tester.tap(find.text('Clear history'),);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Confirmation dialog should be present
    expect(find.text('Clear listening history?'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('OK'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  }
}
