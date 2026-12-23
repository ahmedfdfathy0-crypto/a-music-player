import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'desktop_dsp.dart';
import 'desktop_library.dart';
import 'desktop_paths.dart';
import 'desktop_player.dart';
import 'desktop_settings.dart';
import 'desktop_window.dart';
/// Channel names shared with the Android native bridge.
const String playerChannelName = 'com.a.musicplayer/player';
const String dspChannelName = 'com.a.musicplayer/dsp';
const String settingsChannelName = 'com.a.musicplayer/settings';

DesktopPlatform? _current;

/// The running desktop platform implementation, if [initDesktopPlatform] ran.
DesktopPlatform? get desktopPlatform => _current;

/// Registers Dart handlers for the native channels used by the Android build.
///
/// Call it from `main()` after the binding is initialized and before
/// `runApp` on desktop hosts, so the first screen already has a working
/// bridge. Android keeps its native Media3 implementation.
void initDesktopPlatform() {
  if (_current != null) return;
  final settings = DesktopSettings();
  final library = DesktopLibrary(settings);
  final player = DesktopPlayer(library);
  final platform = DesktopPlatform(
    settings: settings,
    player: player,
    dsp: DesktopDsp(settings, player),
    window: DesktopWindow(player: player, settings: settings),
  );
  _current = platform;
  MethodChannel(settingsChannelName)
      .setMethodCallHandler(platform.settings.handle);
  MethodChannel(playerChannelName).setMethodCallHandler(platform.player.handle);
  MethodChannel(dspChannelName).setMethodCallHandler(platform.dsp.handle);

  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    appendDesktopCrashLog(details.exception, details.stack);
    previous?.call(details);
  };
}

/// Groups the desktop implementations of the three native channels.
class DesktopPlatform {
  DesktopPlatform({
    required this.settings,
    required this.player,
    required this.dsp,
    required this.window,
  });

  final DesktopSettings settings;
  final DesktopPlayer player;
  final DesktopDsp dsp;
  final DesktopWindow window;
}
