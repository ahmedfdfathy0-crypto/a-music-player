// ignore_for_file: deprecated_member_use
// window_manager 0.7 and tray_manager 0.9 moved their stable API to a
// "legacy" bridge while the nativeapi-based API settles. The desktop shell
// uses the stable one on purpose; the ignore keeps the analyzer clean.

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:hotkey_manager/hotkey_manager.dart';
import 'package:tray_manager/legacy.dart';
import 'package:window_manager/legacy.dart';

import 'desktop_player.dart';
import 'desktop_settings.dart';

/// Desktop shell around the Flutter window: sizing, tray icon and menu,
/// global media keys and close-to-tray behaviour.
class DesktopWindow with WindowListener, TrayListener {
  DesktopWindow({required this.player, required this.settings});

  final DesktopPlayer player;
  final DesktopSettings settings;
  bool _quitting = false;
  bool _hidden = false;

  static const _trayIcon = 'assets/brand/a_icon.ico';

  Future<void> init() async {
    await windowManager.ensureInitialized();
    await _restoreGeometry();
    const options = WindowOptions(
      size: Size(1180, 760),
      minimumSize: Size(760, 520),
      center: true,
      title: 'A Music Player',
      backgroundColor: Color(0xFF000000),
    );
    // Same pattern as the window_manager docs: start the setup, let
    // runApp paint the first frame, and show the window when it is ready.
    windowManager.waitUntilReadyToShow(options, () {
      unawaited(() async {
        await windowManager.setPreventClose(true);
        windowManager.addListener(this);
        await windowManager.show();
        await windowManager.focus();
        await _setupTray();
        await _registerMediaKeys();
      }());
    });
  }

  Future<void> _setupTray() async {
    trayManager.addListener(this);
    try {
      await trayManager.setIcon(_trayIcon);
      await trayManager.setToolTip('A Music Player');
      await trayManager.setContextMenu(
        Menu(
          items: [
            MenuItem(key: 'play_pause', label: 'Play / Pause'),
            MenuItem(key: 'next', label: 'Next'),
            MenuItem(key: 'previous', label: 'Previous'),
            MenuItem.separator(),
            MenuItem(key: 'show', label: 'Show A Music Player'),
            MenuItem(key: 'exit', label: 'Exit'),
          ],
        ),
      );
    } catch (_) {
      // A missing tray icon must not stop the app from opening.
    }
  }

  // -- geometry -------------------------------------------------------------

  Future<void> _restoreGeometry() async {
    final raw = await settings.desktopValueAsync<Map>('windowGeometry');
    if (raw == null) return;
    final x = (raw['x'] as num?)?.toDouble();
    final y = (raw['y'] as num?)?.toDouble();
    final width = (raw['width'] as num?)?.toDouble();
    final height = (raw['height'] as num?)?.toDouble();
    if (x == null || y == null || width == null || height == null) return;
    try {
      await windowManager.setBounds(Rect.fromLTWH(x, y, width, height));
    } catch (_) {}
  }

  Future<void> _saveGeometry() async {
    try {
      final bounds = await windowManager.getBounds();
      await settings.desktopSet('windowGeometry', {
        'x': bounds.left,
        'y': bounds.top,
        'width': bounds.width,
        'height': bounds.height,
      });
    } catch (_) {}
  }

  // -- show / hide / quit ---------------------------------------------------

  Future<void> show() async {
    _hidden = false;
    await windowManager.show();
    await windowManager.focus();
  }

  Future<void> hide() async {
    _hidden = true;
    await windowManager.hide();
  }

  Future<void> quit() async {
    _quitting = true;
    await _saveGeometry();
    try {
      await trayManager.destroy();
    } catch (_) {}
    await windowManager.setPreventClose(false);
    await windowManager.destroy();
  }

  @override
  void onWindowClose() {
    if (_quitting) return;
    // Closing the window keeps the music playing in the tray.
    unawaited(_saveGeometry().then((_) => hide()));
  }

  // -- tray -----------------------------------------------------------------

  @override
  void onTrayIconMouseDown() {
    if (_hidden) {
      unawaited(show());
    } else {
      unawaited(hide());
    }
  }

  @override
  void onTrayIconRightMouseDown() {
    unawaited(trayManager.popUpContextMenu());
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    switch (menuItem.key) {
      case 'play_pause':
        unawaited(player.handle(const MethodCall('togglePlay')));
        break;
      case 'next':
        unawaited(player.handle(const MethodCall('next')));
        break;
      case 'previous':
        unawaited(player.handle(const MethodCall('previous')));
        break;
      case 'show':
        unawaited(show());
        break;
      case 'exit':
        unawaited(quit());
        break;
    }
  }

  // -- global media keys ----------------------------------------------------

  Future<void> _registerMediaKeys() async {
    final bindings = <LogicalKeyboardKey, String>{
      LogicalKeyboardKey.mediaPlayPause: 'togglePlay',
      LogicalKeyboardKey.mediaTrackNext: 'next',
      LogicalKeyboardKey.mediaTrackPrevious: 'previous',
      LogicalKeyboardKey.mediaStop: 'stop',
    };
    for (final entry in bindings.entries) {
      try {
        await hotKeyManager.register(
          HotKey(key: entry.key, scope: HotKeyScope.system),
          keyDownHandler: (_) =>
              unawaited(player.handle(MethodCall(entry.value))),
        );
      } catch (_) {
        // Keys already owned by another app are skipped, not fatal.
      }
    }
  }
}
