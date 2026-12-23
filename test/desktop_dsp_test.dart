import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:a_music_player/desktop/desktop_dsp.dart';
import 'package:a_music_player/desktop/desktop_library.dart';
import 'package:a_music_player/desktop/desktop_player.dart';
import 'package:a_music_player/desktop/desktop_settings.dart';

void main() {
  test('concurrent DSP reads wait for the persisted map', () async {
    final dir = Directory.systemTemp.createTempSync('a-dsp-');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    File('${dir.path}${Platform.pathSeparator}settings.json').writeAsStringSync(
      jsonEncode({
        'desktop': {
          'dsp': jsonEncode({'bass': 0.8, 'mode': 'studio'}),
        },
      }),
    );

    final gate = Completer<Directory>();
    final settings = DesktopSettings(dataDirectory: () => gate.future);
    final dsp = DesktopDsp(
      settings,
      DesktopPlayer(DesktopLibrary(settings)),
    );

    // The second call starts while the file is still loading: it must not
    // return the defaults (D2).
    final first = dsp.handle(const MethodCall('getDspState'));
    final second = dsp.handle(const MethodCall('getDspState'));
    gate.complete(dir);

    final a = await first as Map;
    final b = await second as Map;
    expect(a['bass'], 0.8);
    expect(b['bass'], 0.8);
    expect(b['mode'], 'studio');
  });
}
