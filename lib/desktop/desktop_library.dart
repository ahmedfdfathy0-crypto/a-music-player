import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';

import 'desktop_paths.dart';
import 'desktop_settings.dart';

/// Audio file extensions indexed by the desktop library.
const Set<String> desktopAudioExtensions = {
  '.mp3', '.flac', '.m4a', '.aac', '.ogg', '.opus', '.wav', '.aiff', '.aif',
  '.ape', '.wv', '.wma', '.mp4', '.webm', '.mka', '.m4b',
};

/// Folders that never hold the user's music: skipped while walking so
/// pointing the library at a drive root cannot crawl the whole system.
const Set<String> _skippedFolderNames = {
  'windows',
  'program files',
  'program files (x86)',
  'programdata',
  'appdata',
  'node_modules',
  r'$recycle.bin',
  'system volume information',
  'android',
  'flutter',
  'pub-cache',
  '.git',
  '.dart_tool',
  'build',
};

/// Upper bound per scan: a weak machine must never freeze because a folder
/// turned out to be enormous.
const int _maxIndexedFiles = 50000;

/// Walks [dir] depth-first without following links, pruning system folders.
void _walkAudioFiles(
  Directory dir,
  void Function(File file) onFile,
  bool Function() shouldStop, [
  int depth = 0,
]) {
  if (depth > 32 || shouldStop()) return;
  List<FileSystemEntity> children;
  try {
    children = dir.listSync(followLinks: false);
  } catch (_) {
    return;
  }
  for (final child in children) {
    if (shouldStop()) return;
    if (child is Directory) {
      final name = child.path.split(Platform.pathSeparator).last.toLowerCase();
      if (_skippedFolderNames.contains(name)) continue;
      _walkAudioFiles(child, onFile, shouldStop, depth + 1);
    } else if (child is File) {
      onFile(child);
    }
  }
}

/// Library indexer for the desktop app: walks the configured folders, reads
/// tags once per file, keeps a per-file cache and writes cover art per album.
class DesktopLibrary {
  DesktopLibrary(this._settings);

  final DesktopSettings _settings;
  List<Map<String, dynamic>>? _tracks;
  Future<List<Map<String, dynamic>>>? _pending;

  // -- folders --------------------------------------------------------------

  Future<List<String>> folders() async {
    final stored = await _settings.desktopValueAsync<List>('libraryFolders');
    if (stored != null && stored.isNotEmpty) {
      return stored.map((e) => '$e').toList();
    }
    // First run: default to the user's Music folder.
    final home = Platform.environment['USERPROFILE'] ??
        Platform.environment['HOME'];
    if (home == null) return const [];
    final music = Directory('$home${Platform.pathSeparator}Music');
    if (!await music.exists()) return const [];
    await _settings.desktopSet('libraryFolders', [music.path]);
    return [music.path];
  }

  Future<List<String>> addFolder(String path) async {
    final list = [...await folders()];
    if (!list.contains(path)) list.add(path);
    await _settings.desktopSet('libraryFolders', list);
    _tracks = null;
    return list;
  }

  Future<List<String>> removeFolder(String path) async {
    final list = [...await folders()]..remove(path);
    await _settings.desktopSet('libraryFolders', list);
    _tracks = null;
    return list;
  }

  // -- indexing -------------------------------------------------------------

  Future<List<Map<String, dynamic>>> tracks({bool forceRescan = false}) {
    if (!forceRescan) {
      final cached = _tracks;
      if (cached != null) return Future.value(cached);
    }
    final running = _pending;
    if (running != null) return running;
    final future = _scan(forceRescan).whenComplete(() => _pending = null);
    _pending = future;
    return future;
  }

  Future<List<Map<String, dynamic>>> _scan(bool forceRescan) async {
    final dirs = await folders();
    final dataDir = await ensureDesktopDataDirectory();
    final args = <String, Object?>{
      'folders': dirs,
      'cachePath': desktopPath(dataDir, 'library_cache.json'),
      'coversPath': desktopPath(dataDir, 'covers'),
      'force': forceRescan,
    };
    final result = await Isolate.run(() => scanDesktopLibrary(args));
    _tracks = result;
    return result;
  }

  /// Embedded cover art for [albumId], or null when the album has none.
  Future<Uint8List?> albumArt(int albumId) async {
    if (albumId <= 0) return null;
    try {
      final dataDir = await ensureDesktopDataDirectory();
      final file = File(desktopPath(
          Directory(desktopPath(dataDir, 'covers')), '$albumId.img'));
      if (!await file.exists()) return null;
      return await file.readAsBytes();
    } catch (_) {
      return null;
    }
  }

  /// Deletes an indexed file (only inside a configured library folder).
  Future<bool> deleteTrack(String uri) async {
    final file = File(uri);
    if (!desktopAudioExtensions
        .contains(_extensionOf(uri))) {
      return false;
    }
    final dirs = await folders();
    final inside = dirs.any((dir) => isPathInside(uri, dir));
    if (!inside || !await file.exists()) return false;
    try {
      await file.delete();
      _tracks = null;
      return true;
    } catch (_) {
      return false;
    }
  }
}

String _extensionOf(String path) {
  final dot = path.lastIndexOf('.');
  return dot < 0 ? '' : path.substring(dot).toLowerCase();
}

/// True when [path] is [folder] itself or something below it.
///
/// Compares whole path segments, so `C:\Music2\x.mp3` is not inside
/// `C:\Music`, and resolves `.`/`..` first so a path cannot escape through
/// them. Like the filesystem, the comparison ignores case on Windows and
/// macOS; pass [caseSensitive] to force either behaviour.
bool isPathInside(String path, String folder, {bool? caseSensitive}) {
  final sensitive = caseSensitive ?? !(Platform.isWindows || Platform.isMacOS);
  final target = _pathSegments(path);
  final root = _pathSegments(folder);
  if (root.isEmpty || target.length < root.length) return false;
  for (var i = 0; i < root.length; i++) {
    final a = sensitive ? target[i] : target[i].toLowerCase();
    final b = sensitive ? root[i] : root[i].toLowerCase();
    if (a != b) return false;
  }
  return true;
}

List<String> _pathSegments(String path) {
  final segments = <String>[];
  for (final part in path.replaceAll('\\', '/').split('/')) {
    if (part.isEmpty || part == '.') continue;
    if (part == '..') {
      if (segments.isNotEmpty && segments.last != '..') {
        segments.removeLast();
      } else {
        segments.add('..');
      }
      continue;
    }
    segments.add(part);
  }
  return segments;
}

int _stableId(String key) {
  var hash = 0x811c9dc5;
  for (final unit in key.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xFFFFFFFF;
  }
  final id = hash & 0x7FFFFFFF;
  return id == 0 ? 1 : id;
}

/// Runs inside [Isolate.run]: no Flutter bindings are available here.
List<Map<String, dynamic>> scanDesktopLibrary(Map<String, Object?> args) {
  final folders = (args['folders'] as List?)?.map((e) => '$e') ?? const [];
  final cacheFile = File('${args['cachePath']}');
  final coversDir = Directory('${args['coversPath']}');
  final force = args['force'] == true;

  final previous = <String, dynamic>{};
  if (!force && cacheFile.existsSync()) {
    try {
      final decoded = jsonDecode(cacheFile.readAsStringSync());
      if (decoded is Map) previous.addAll(Map<String, dynamic>.from(decoded));
    } catch (_) {
      // A corrupt cache only means a full rescan.
    }
  }

  final entries = <String, dynamic>{};
  var indexed = 0;
  var changed = force;
  for (final root in folders) {
    final dir = Directory(root);
    if (!dir.existsSync()) continue;
    _walkAudioFiles(dir, (entity) {
      final path = entity.path;
      if (!desktopAudioExtensions.contains(_extensionOf(path))) return;
      final stat = entity.statSync();
      final cached = previous[path];
      if (!force &&
          cached is Map &&
          cached['size'] == stat.size &&
          cached['modified'] == stat.modified.millisecondsSinceEpoch &&
          cached['track'] is Map) {
        entries[path] = cached;
        indexed++;
        return;
      }
      final track = _readTrack(entity, stat, coversDir);
      if (track == null) return;
      entries[path] = {
        'size': stat.size,
        'modified': stat.modified.millisecondsSinceEpoch,
        'track': track,
      };
      indexed++;
      changed = true;
    }, () => indexed >= _maxIndexedFiles);
  }

  if (changed || entries.length != previous.length) {
    try {
      cacheFile.parent.createSync(recursive: true);
      // Write to a sibling first: a crash mid-write must not corrupt the cache.
      final tmp = File('${cacheFile.path}.tmp');
      tmp.writeAsStringSync(jsonEncode(entries), flush: true);
      if (cacheFile.existsSync()) cacheFile.deleteSync();
      tmp.renameSync(cacheFile.path);
    } catch (_) {}
  }

  final tracks = <Map<String, dynamic>>[];
  for (final entry in entries.values) {
    if (entry is Map && entry['track'] is Map) {
      tracks.add(Map<String, dynamic>.from(entry['track'] as Map));
    }
  }
  tracks.sort((a, b) =>
      '${a['title']}'.toLowerCase().compareTo('${b['title']}'.toLowerCase()));
  return tracks;
}

Map<String, dynamic>? _readTrack(File file, FileStat stat, Directory coversDir) {
  String? title;
  String? artist;
  String? album;
  String? albumArtist;
  var durationMs = 0;
  var bitrate = 0;
  var year = 0;
  try {
    // Tags only: decoding cover art for every file was the memory hog that
    // froze weak machines. Art is read once per album below.
    final meta = readMetadata(file, getImage: false);
    title = meta.title;
    artist = meta.artist;
    album = meta.album;
    albumArtist = meta.albumArtist;
    durationMs = meta.duration?.inMilliseconds ?? 0;
    bitrate = meta.bitrate ?? 0;
    year = meta.year?.year ?? 0;
  } catch (_) {
    // Unsupported or corrupt tags: fall back to the file name.
  }
  // Same rule as the Android library: very short clips are not music.
  if (durationMs > 0 && durationMs < 30 * 1000) return null;

  final name = file.path.split(Platform.pathSeparator).last;
  final fallback = name.replaceFirst(RegExp(r'\.[^.]+$'), '');
  final cleanTitle =
      (title == null || title.trim().isEmpty) ? fallback : title.trim();
  final cleanArtist = (artist == null || artist.trim().isEmpty)
      ? 'Unknown artist'
      : artist.trim();
  final cleanAlbum = album?.trim() ?? '';
  final albumKey = cleanAlbum.isEmpty
      ? 'Unknown album|$cleanArtist'
      : '$cleanAlbum|${albumArtist?.trim().isNotEmpty == true ? albumArtist!.trim() : cleanArtist}';
  final albumId = _stableId(albumKey);

  final cover = File('${coversDir.path}${Platform.pathSeparator}$albumId.img');
  if (!cover.existsSync()) {
    try {
      final withArt = readMetadata(file, getImage: true);
      if (withArt.pictures.isNotEmpty) {
        coversDir.createSync(recursive: true);
        cover.writeAsBytesSync(withArt.pictures.first.bytes);
      }
    } catch (_) {}
  }

  return <String, dynamic>{
    'id': file.path,
    'title': cleanTitle,
    'artist': cleanArtist,
    'uri': file.path,
    'durationMs': durationMs,
    'album': cleanAlbum,
    'albumId': albumId,
    'mimeType': _extensionOf(file.path).replaceFirst('.', ''),
    'bitrateBps': bitrate,
    'dateAdded': stat.modified.millisecondsSinceEpoch,
    'folder': file.parent.path,
    'year': year,
    'fileName': name,
  };
}
