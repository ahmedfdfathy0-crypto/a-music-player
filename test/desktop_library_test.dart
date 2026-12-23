import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:a_music_player/desktop/desktop_library.dart';
import 'package:a_music_player/desktop/desktop_settings.dart';

void main() {
  test('scan indexes audio files, skips system folders and writes the cache',
      () {
    final root = Directory.systemTemp.createTempSync('a-lib-');
    addTearDown(() {
      if (root.existsSync()) root.deleteSync(recursive: true);
    });
    final music = Directory('${root.path}${Platform.pathSeparator}Music')
      ..createSync();
    final sep = Platform.pathSeparator;
    File('${music.path}${sep}one.mp3').writeAsBytesSync([1, 2, 3]);
    File('${music.path}${sep}two.flac').writeAsBytesSync([4, 5]);
    File('${music.path}${sep}notes.txt').writeAsStringSync('not music');
    final system = Directory('${music.path}${sep}Windows')..createSync();
    File('${system.path}${sep}system.mp3').writeAsBytesSync([9]);

    final cache = File('${root.path}${sep}cache.json');
    final covers = Directory('${root.path}${sep}covers');
    final tracks = scanDesktopLibrary({
      'folders': [music.path],
      'cachePath': cache.path,
      'coversPath': covers.path,
      'force': true,
    });

    expect(tracks.length, 2);
    expect(tracks.map((t) => t['title']).toSet(), {'one', 'two'});
    expect(tracks.every((t) => t['uri'] is String), isTrue);
    expect(cache.existsSync(), isTrue);
    final decoded = jsonDecode(cache.readAsStringSync()) as Map;
    expect(decoded.length, 2);
  });

  group('isPathInside', () {
    test('compares whole path segments', () {
      expect(isPathInside(r'C:\Music\song.mp3', r'C:\Music'), isTrue);
      expect(isPathInside(r'C:\Music2\song.mp3', r'C:\Music'), isFalse);
      expect(isPathInside('/music/song.mp3', '/music'), isTrue);
      expect(isPathInside('/music2/song.mp3', '/music'), isFalse);
      expect(isPathInside('/music', '/music'), isTrue);
      expect(isPathInside('/music/sub/song.mp3', '/music/'), isTrue);
    });

    test('resolves dot segments before checking', () {
      expect(isPathInside('/music/../other/song.mp3', '/music'), isFalse);
      expect(isPathInside('/music/sub/../song.mp3', '/music'), isTrue);
      expect(isPathInside('/music/./sub/song.mp3', '/music'), isTrue);
    });

    test('ignores case only where asked', () {
      expect(
        isPathInside(r'c:\MUSIC\x.mp3', r'C:\Music', caseSensitive: false),
        isTrue,
      );
      expect(
        isPathInside(r'c:\MUSIC\x.mp3', r'C:\Music', caseSensitive: true),
        isFalse,
      );
    });

    test('an empty folder never matches', () {
      expect(isPathInside('/music/song.mp3', ''), isFalse);
    });
  });

  test('deleteTrack refuses a sibling folder sharing the prefix', () async {
    final root = Directory.systemTemp.createTempSync('a-delete-');
    addTearDown(() {
      if (root.existsSync()) root.deleteSync(recursive: true);
    });
    final sep = Platform.pathSeparator;
    final music = Directory('${root.path}${sep}Music')..createSync();
    final sibling = Directory('${root.path}${sep}Music2')..createSync();
    final outside = File('${sibling.path}${sep}keep.mp3')
      ..writeAsBytesSync([1]);
    final data = Directory('${root.path}${sep}data')..createSync();
    File('${data.path}${sep}settings.json').writeAsStringSync(
      jsonEncode({
        'desktop': {
          'libraryFolders': [music.path],
        },
      }),
    );
    final settings = DesktopSettings(dataDirectory: () async => data);
    final library = DesktopLibrary(settings);

    expect(await library.deleteTrack(outside.path), isFalse);
    expect(outside.existsSync(), isTrue);
  });
}
