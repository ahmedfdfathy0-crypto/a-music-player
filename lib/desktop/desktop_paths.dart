import 'dart:io';

/// Root folder for desktop data files (settings, lyrics, caches, updates).
///
/// Windows: %APPDATA%\A Music, with LOCALAPPDATA/HOME/temp as fallbacks so
/// the same code keeps working on Linux and macOS during development.
Directory desktopDataDirectory() {
  final env = Platform.environment;
  final base = env['APPDATA'] ??
      env['LOCALAPPDATA'] ??
      env['HOME'] ??
      Directory.systemTemp.path;
  return Directory('$base${Platform.pathSeparator}A Music');
}

Future<Directory> ensureDesktopDataDirectory() async {
  final dir = desktopDataDirectory();
  if (!await dir.exists()) await dir.create(recursive: true);
  return dir;
}

/// Joins [child] onto [dir] with the platform separator.
String desktopPath(Directory dir, String child) =>
    '${dir.path}${Platform.pathSeparator}$child';

/// File that mirrors the Android crash log the UI can display and clear.
Future<File> desktopCrashLogFile() async =>
    File(desktopPath(await ensureDesktopDataDirectory(), 'crash.log'));

Future<void> appendDesktopCrashLog(Object error, [StackTrace? stack]) async {
  try {
    final file = await desktopCrashLogFile();
    await file.writeAsString(
      '${DateTime.now().toIso8601String()} $error\n${stack ?? ''}\n',
      mode: FileMode.append,
      flush: true,
    );
  } catch (_) {
    // Logging must never take the app down.
  }
}
