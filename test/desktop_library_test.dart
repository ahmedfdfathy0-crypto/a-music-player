import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:a_music_player/desktop/desktop_library.dart';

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
}
