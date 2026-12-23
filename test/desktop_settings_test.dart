import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:a_music_player/desktop/desktop_settings.dart';

void main() {
  test('getAppVersion reports the compiled version and build', () async {
    final settings = DesktopSettings();
    final result = await settings.handle(const MethodCall('getAppVersion'));
    expect(result, isA<Map>());
    final map = result as Map;
    expect(map['versionName'], desktopAppVersion);
    expect(map['versionCode'], desktopBuildNumber);
    expect('${map['versionName']}', isNot('0.0.0'));
  });

  test('concurrent reads share one load and never see half-loaded settings',
      () async {
    final dir = Directory.systemTemp.createTempSync('a-settings-');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    File('${dir.path}${Platform.pathSeparator}settings.json').writeAsStringSync(
      '{"app":{"accentIndex":7},"desktop":{"probe":"ready"}}',
    );

    final gate = Completer<Directory>();
    var loads = 0;
    final settings = DesktopSettings(dataDirectory: () {
      loads++;
      return gate.future;
    });

    // Both calls start before the file is available: the second one must wait
    // for the first load instead of returning the empty defaults (D1).
    final first = settings.desktopValueAsync<String>('probe');
    final second = settings.desktopValueAsync<String>('probe');
    expect(loads, 1);

    gate.complete(dir);
    expect(await first, 'ready');
    expect(await second, 'ready');
    final app = await settings.handle(const MethodCall('getSettings')) as Map;
    expect(app['accentIndex'], 7);
    expect(loads, 1);
  });
}
