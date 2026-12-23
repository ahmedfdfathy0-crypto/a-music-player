import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';

import 'desktop_associations.dart';
import 'desktop_paths.dart';
import 'desktop_updater.dart';

/// App version injected at build time (`--dart-define=APP_VERSION=3.1.0`).
const String desktopAppVersion =
    String.fromEnvironment('APP_VERSION', defaultValue: '3.1.0');
const int desktopBuildNumber =
    int.fromEnvironment('APP_BUILD', defaultValue: 64);

/// Dart-side implementation of `com.a.musicplayer/settings`.
///
/// Settings live in a JSON file on disk: `{"app": {...}, "desktop": {...}}`.
/// `app` mirrors the Android settings map (same schema, so export/import keeps
/// working), while `desktop` keeps host-only bookkeeping.
class DesktopSettings {
  DesktopSettings({
    DesktopUpdater? updater,
    Future<Directory> Function()? dataDirectory,
  })  : updater = updater ??
            DesktopUpdater(
              currentVersion: desktopAppVersion,
              currentBuild: desktopBuildNumber,
            ),
        _dataDirectory = dataDirectory ?? ensureDesktopDataDirectory {
    // Make A visible in Windows "Open with" and Default apps. It never
    // changes the default player by itself, and tests must not touch the
    // registry of the machine running them.
    if (Platform.isWindows && Platform.environment['FLUTTER_TEST'] != 'true') {
      unawaited(registerWindowsAudioAssociations());
    }
  }

  /// Windows update pipeline shared with the existing in-app UI.
  final DesktopUpdater updater;

  /// Where settings, lyrics, caches and exports live; injectable for tests.
  final Future<Directory> Function() _dataDirectory;

  Map<String, dynamic> _app = <String, dynamic>{};
  Map<String, dynamic> _desktop = <String, dynamic>{};
  bool _loaded = false;
  Future<void>? _loading;
  Future<void> _writeChain = Future<void>.value();

  /// Desktop-only value (welcome flag, DSP snapshot, ...).
  T? desktopValue<T>(String key) {
    final value = _desktop[key];
    return value is T ? value : null;
  }

  /// Like [desktopValue] but waits for the settings file to be loaded first.
  Future<T?> desktopValueAsync<T>(String key) async {
    await _ensureLoaded();
    return desktopValue<T>(key);
  }

  Future<void> desktopSet(String key, Object? value) async {
    await _ensureLoaded();
    _desktop[key] = value;
    await _scheduleWrite();
  }

  /// Loads the settings file once. Concurrent callers share the same future,
  /// so none of them sees half-loaded settings (audit D1).
  Future<void> _ensureLoaded() {
    if (_loaded) return Future<void>.value();
    return _loading ??= _load();
  }

  Future<void> _load() async {
    try {
      final dir = await _dataDirectory();
      final file = File(desktopPath(dir, 'settings.json'));
      if (!await file.exists()) return;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is Map) {
        final app = decoded['app'];
        final desktop = decoded['desktop'];
        if (app is Map) _app = Map<String, dynamic>.from(app);
        if (desktop is Map) _desktop = Map<String, dynamic>.from(desktop);
      }
    } catch (_) {
      // A corrupt settings file must not stop the app from opening.
    } finally {
      _loaded = true;
    }
  }

  Future<void> _scheduleWrite() {
    final snapshot = jsonEncode({'app': _app, 'desktop': _desktop});
    _writeChain = _writeChain.then<void>((_) async {
      try {
        final dir = await _dataDirectory();
        await File(desktopPath(dir, 'settings.json'))
            .writeAsString(snapshot, flush: true);
      } catch (_) {}
    });
    return _writeChain;
  }

  /// Configured library folders (the desktop library scans these).
  List<String> _folders() {
    final raw = _desktop['libraryFolders'];
    if (raw is List) return raw.map((e) => '$e').toList();
    return <String>[];
  }

  Future<Object?> handle(MethodCall call) async {
    await _ensureLoaded();
    final args = call.arguments;
    switch (call.method) {
      case 'getSettings':
        return _app;
      case 'setSettings':
        if (args is Map) _app = Map<String, dynamic>.from(args);
        await _scheduleWrite();
        return null;
      case 'getDesktopValue':
        return _desktop['$args'];
      case 'setDesktopValue':
        if (args is Map) {
          await desktopSet('${args['key']}', args['value']);
        }
        return null;
      case 'isWelcomeSeen':
        return _desktop['welcomeSeen'] == true;
      case 'setWelcomeSeen':
        _desktop['welcomeSeen'] = true;
        await _scheduleWrite();
        return null;
      case 'isTelevision':
        return false;
      case 'getAppVersion':
        return {
          'versionName': desktopAppVersion,
          'versionCode': desktopBuildNumber,
        };
      case 'getLyrics':
        return _readLyrics('${args ?? ''}');
      case 'saveLyrics':
        if (args is Map) {
          await _writeLyrics('${args['uri'] ?? ''}', '${args['text'] ?? ''}');
        }
        return null;
      case 'getLibraryFolders':
        return _folders();
      case 'addLibraryFolder':
        {
          final path = await getDirectoryPath();
          if (path == null) return _folders();
          final folders = _folders();
          if (!folders.contains(path)) folders.add(path);
          _desktop['libraryFolders'] = folders;
          await _scheduleWrite();
          return folders;
        }
      case 'removeLibraryFolder':
        {
          final folders = _folders()..remove('${args ?? ''}');
          _desktop['libraryFolders'] = folders;
          await _scheduleWrite();
          return folders;
        }
      case 'getCacheInfo':
        return _cacheInfo();
      case 'clearCaches':
        await _clearCaches();
        return null;
      case 'checkForUpdates':
        return updater.check();
      case 'downloadUpdate':
        if (args is Map) {
          return updater.download('${args['url'] ?? ''}', '${args['version'] ?? ''}');
        }
        return updater.state;
      case 'getUpdateState':
        return updater.getState();
      case 'cancelUpdate':
        return updater.cancel();
      case 'installUpdate':
        return updater.install();
      case 'showUpdateNotification':
      case 'hideUpdateNotification':
        // The in-app banner and notification center already cover desktop.
        return null;
      case 'openUrl':
        await _openUrl('${args ?? ''}');
        return null;
      case 'shareText':
        await Clipboard.setData(ClipboardData(text: '${args ?? ''}'));
        return null;
      case 'shareImage':
        return _saveSharedImage(args);
      case 'exportSettings':
        return _exportSettings('${args ?? ''}');
      case 'importSettings':
      case 'pickCoverImage':
      case 'importPlaylistFile':
        return null;
      case 'pickCueFiles':
        return <dynamic>[];
      case 'updateMediaTags':
        return 'unchanged';
      case 'requestBatteryExemption':
      case 'openNotificationSettings':
      case 'openBatterySettings':
      case 'openOverlaySettings':
        return null;
      default:
        return null;
    }
  }

  // -- lyrics ---------------------------------------------------------------

  String _fileKey(String uri) {
    var h1 = 0x811c9dc5;
    var h2 = 0x01000193 ^ uri.length;
    for (final unit in uri.codeUnits) {
      h1 = ((h1 ^ unit) * 0x01000193) & 0xFFFFFFFF;
      h2 = ((h2 ^ unit) * 0x85ebca6b) & 0xFFFFFFFF;
    }
    return '${h1.toRadixString(16).padLeft(8, '0')}'
        '${h2.toRadixString(16).padLeft(8, '0')}';
  }

  Future<Directory> _lyricsDir() async {
    final dir = Directory(
      desktopPath(await _dataDirectory(), 'lyrics'),
    );
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<String?> _readLyrics(String uri) async {
    if (uri.isEmpty) return null;
    try {
      final file = File(desktopPath(await _lyricsDir(), '${_fileKey(uri)}.lrc'));
      if (!await file.exists()) return null;
      return await file.readAsString();
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeLyrics(String uri, String text) async {
    if (uri.isEmpty) return;
    try {
      final file = File(desktopPath(await _lyricsDir(), '${_fileKey(uri)}.lrc'));
      if (text.trim().isEmpty) {
        if (await file.exists()) await file.delete();
      } else {
        await file.writeAsString(text, flush: true);
      }
    } catch (_) {}
  }

  // -- caches ---------------------------------------------------------------

  Future<Map<String, dynamic>> _cacheInfo() async {
    var lyricsBytes = 0;
    var lyricsCount = 0;
    try {
      final dir = await _lyricsDir();
      await for (final entity in dir.list()) {
        if (entity is File) {
          lyricsBytes += await entity.length();
          lyricsCount++;
        }
      }
    } catch (_) {}
    var libraryBytes = 0;
    try {
      final file = File(desktopPath(await _dataDirectory(),
          'library_cache.json'));
      if (await file.exists()) libraryBytes = await file.length();
    } catch (_) {}
    return {
      'lyricsBytes': lyricsBytes,
      'lyricsCount': lyricsCount,
      'libraryBytes': libraryBytes,
    };
  }

  Future<void> _clearCaches() async {
    try {
      final dir = await _lyricsDir();
      await for (final entity in dir.list()) {
        await entity.delete(recursive: true);
      }
    } catch (_) {}
    try {
      final file = File(desktopPath(await _dataDirectory(),
          'library_cache.json'));
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  // -- shell / sharing ------------------------------------------------------

  Future<void> _openUrl(String url) async {
    if (url.isEmpty) return;
    try {
      if (Platform.isWindows) {
        await Process.start(
          'cmd',
          ['/c', 'start', '', url],
          mode: ProcessStartMode.detached,
        );
      } else if (Platform.isMacOS) {
        await Process.start('open', [url], mode: ProcessStartMode.detached);
      } else {
        await Process.start('xdg-open', [url], mode: ProcessStartMode.detached);
      }
    } catch (_) {}
  }

  Future<String?> _saveSharedImage(Object? args) async {
    if (args is! Map) return null;
    final bytes = args['bytes'];
    if (bytes is! Uint8List) return null;
    try {
      final dir = Directory(
        desktopPath(await _dataDirectory(), 'exports'),
      );
      if (!await dir.exists()) await dir.create(recursive: true);
      final stamp = DateTime.now()
          .toIso8601String()
          .replaceAll(RegExp(r'[^0-9]'), '')
          .substring(0, 14);
      final file = File(desktopPath(dir, 'A-share-$stamp.png'));
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _exportSettings(String json) async {
    if (json.isEmpty) return null;
    try {
      final dir = Directory(
        desktopPath(await _dataDirectory(), 'exports'),
      );
      if (!await dir.exists()) await dir.create(recursive: true);
      final file = File(desktopPath(dir, 'A-settings.json'));
      await file.writeAsString(json, flush: true);
      return file.path;
    } catch (_) {
      return null;
    }
  }
}
