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
}
