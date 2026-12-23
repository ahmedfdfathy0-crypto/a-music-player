import 'dart:async';
import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'desktop_paths.dart';

/// Latest stable release only: GitHub returns the most recent release that is
/// neither a draft nor a prerelease, so beta builds are never offered.
const String _repoApi =
    'https://api.github.com/repos/ahmedfdfathy0-crypto/a-music-player/releases/latest';

const String _userAgent = 'A-Music-Player';

/// A Windows asset attached to a GitHub release.
class WindowsAsset {
  const WindowsAsset({
    required this.name,
    required this.url,
    required this.digest,
    required this.size,
    this.emulated = false,
  });

  final String name;
  final String url;

  /// Hex SHA-256, empty when GitHub did not report one.
  final String digest;
  final int size;

  /// True when this is an x64 build picked for an ARM64 machine (Windows
  /// emulates x64 apps on ARM, so it still runs).
  final bool emulated;
}

/// Picks the Windows ZIP that matches [architecture] (`x64` or `arm64`).
///
/// ARM64 machines fall back to the x64 build, which Windows runs under
/// emulation, when no native ARM64 asset exists.
WindowsAsset? selectWindowsAsset(List<dynamic> assets, String architecture) {
  final candidates = <WindowsAsset>[];
  for (final asset in assets) {
    if (asset is! Map) continue;
    final name = '${asset['name'] ?? ''}';
    final lower = name.toLowerCase();
    if (!lower.endsWith('.zip') || !lower.contains('windows')) continue;
    candidates.add(WindowsAsset(
      name: name,
      url: '${asset['browser_download_url'] ?? ''}',
      digest: normalizeDigest(asset['digest']),
      size: (asset['size'] as num?)?.toInt() ?? 0,
    ));
  }
  if (candidates.isEmpty) return null;
  final exact = candidates.where((a) => a.name.toLowerCase().contains(architecture));
  if (exact.isNotEmpty) return exact.first;
  if (architecture == 'arm64') {
    final x64 = candidates.where((a) => a.name.toLowerCase().contains('x64'));
    if (x64.isNotEmpty) {
      final base = x64.first;
      return WindowsAsset(
        name: base.name,
        url: base.url,
        digest: base.digest,
        size: base.size,
        emulated: true,
      );
    }
  }
  return candidates.first;
}

/// `sha256:abc...` -> `abc...`, lower-case; empty stays empty.
String normalizeDigest(Object? value) {
  final text = '${value ?? ''}'.trim().toLowerCase();
  if (text.startsWith('sha256:')) return text.substring('sha256:'.length);
  return text;
}

/// True when a ZIP entry name stays inside the extraction folder.
bool isSafeArchivePath(String name) {
  final normalized = name.replaceAll('\\', '/');
  if (normalized.isEmpty) return false;
  if (normalized.startsWith('/')) return false;
  if (RegExp(r'^[A-Za-z]:').hasMatch(normalized)) return false;
  return !normalized.split('/').contains('..');
}

/// Download percent for a byte counter; 0 while the total is unknown.
int downloadPercent(int downloaded, int total) =>
    total > 0 ? (downloaded * 100 ~/ total).clamp(0, 100) : 0;

/// Compares dotted version names (`3.1.0` is newer than `3.0.9`).
///
/// Mirrors the in-app UI comparison, so a build can never be offered an
/// update it already has (or an older one).
bool isNewerVersion(String latest, String current) {
  final a = latest
      .replaceFirst(RegExp(r'^v'), '')
      .split('.')
      .map((e) => int.tryParse(e) ?? 0)
      .toList();
  final b = current
      .replaceFirst(RegExp(r'^v'), '')
      .split('.')
      .map((e) => int.tryParse(e) ?? 0)
      .toList();
  for (var i = 0; i < 3; i++) {
    final x = i < a.length ? a[i] : 0;
    final y = i < b.length ? b[i] : 0;
    if (x != y) return x > y;
  }
  return false;
}

class _Cancelled implements Exception {
  const _Cancelled();
}

/// Windows update pipeline for the desktop build.
///
/// Mirrors the Android UpdateManager contract that the existing UI already
/// calls: check -> download (pollable progress) -> install. The Windows app is
/// a portable ZIP, so installing replaces the files next to the running .exe
/// from a small PowerShell helper that waits for this process to exit first.
class DesktopUpdater {
  DesktopUpdater({
    required this.currentVersion,
    required this.currentBuild,
    String? architecture,
  }) : architecture = architecture ?? _hostArchitecture();

  final String currentVersion;
  final int currentBuild;

  /// `x64` or `arm64`: the machine's real CPU, not the asset's architecture.
  final String architecture;

  Map<String, dynamic> _state = <String, dynamic>{
    'status': 'idle',
    'progress': 0,
  };

  Map<String, dynamic> _pending = <String, dynamic>{};
  bool _cancelRequested = false;
  bool _restored = false;
  String _latest = '';

  static String _hostArchitecture() {
    try {
      if (Abi.current() == Abi.windowsArm64) return 'arm64';
    } catch (_) {}
    return 'x64';
  }

  Map<String, dynamic> get state => _state;

  void _set(Map<String, dynamic> values) {
    _state = <String, dynamic>{..._state, ...values};
  }

  // -- check ----------------------------------------------------------------

  Future<Map<String, dynamic>> check() async {
    if (!Platform.isWindows) {
      return {'error': 'Updates are available in the Windows build only.'};
    }
    try {
      final res = await http.get(
        Uri.parse(_repoApi),
        headers: const {
          'Accept': 'application/vnd.github+json',
          'User-Agent': _userAgent,
        },
      ).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) {
        return {'error': 'HTTP ${res.statusCode}'};
      }
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      final latest =
          '${json['tag_name'] ?? ''}'.replaceFirst(RegExp(r'^v'), '');
      final assets = (json['assets'] as List?) ?? const <dynamic>[];
      final asset = selectWindowsAsset(assets, architecture);
      // Not an error: the newest stable release may simply have no Windows
      // build yet (the Android-only releases). Reporting an error here made
      // the UI claim there is no internet connection.
      final info = <String, dynamic>{
        'latest': latest,
        'url': '${json['html_url'] ?? ''}',
        'notes': '${json['body'] ?? ''}',
        // The UI reuses `apkUrl` for the package of any platform.
        'apkUrl': asset?.url ?? '',
        'currentVersion': currentVersion,
        'currentCode': currentBuild,
        'architecture': architecture,
        'noWindowsAsset': asset == null,
      };
      if (asset == null) return info;
      _pending = {
        'latest': latest,
        'url': asset.url,
        'digest': asset.digest,
        'asset': asset.name,
      };
      await _savePending();
      info['assetName'] = asset.name;
      info['assetSize'] = asset.size;
      info['emulated'] = asset.emulated;
      return info;
    } catch (e) {
      return {'error': '$e'};
    }
  }

  // -- download -------------------------------------------------------------

  Future<Map<String, dynamic>> download(String url, String version) async {
    if (_state['status'] == 'downloading') return _state;
    if (!Platform.isWindows) {
      _set({'status': 'error', 'error': 'Updates are available in the Windows build only.'});
      return _state;
    }
    _latest = version.replaceFirst(RegExp(r'^v'), '');
    _cancelRequested = false;
    _set({
      'status': 'downloading',
      'progress': 0,
      'downloadedBytes': 0,
      'totalBytes': 0,
      'latest': _latest,
      'error': null,
      'apkPath': null,
    });
    unawaited(_runDownload(url));
    return _state;
  }

  Future<void> _runDownload(String url) async {
    final dir = Directory(desktopPath(await ensureDesktopDataDirectory(), 'updates'));
    final safe = _latest.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
    final target = File(desktopPath(dir, 'A-$safe-windows.zip'));
    final part = File('${target.path}.part');
    try {
      // A restart between check and download loses the digest from memory.
      if (_pending['digest'] == null) await _loadPending();
      await dir.create(recursive: true);
      await _downloadOnce(url, part);
      if (_cancelRequested) {
        await _deleteQuietly(part);
        _set({'status': 'idle', 'progress': 0});
        return;
      }
      final expected = '${_pending['digest'] ?? ''}';
      if (expected.isNotEmpty) {
        final actual = '${await sha256.bind(part.openRead()).first}';
        if (actual != expected) {
          await _deleteQuietly(part);
          _set({'status': 'error', 'error': 'Update file failed its SHA-256 check.'});
          return;
        }
      }
      if (await target.exists()) await target.delete();
      await part.rename(target.path);
      _set({'status': 'ready', 'progress': 100, 'apkPath': target.path, 'latest': _latest, 'error': null});
    } catch (e) {
      if (_cancelRequested) {
        await _deleteQuietly(part);
        _set({'status': 'idle', 'progress': 0});
      } else {
        // Keep the partial file so the next try resumes instead of restarting.
        _set({'status': 'error', 'error': '$e'});
      }
    }
  }

  Future<void> _downloadOnce(String url, File part) async {
    final client = HttpClient();
    try {
      final existing = await part.exists() ? await part.length() : 0;
      final request = await client.getUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.userAgentHeader, _userAgent);
      if (existing > 0) {
        request.headers.set(HttpHeaders.rangeHeader, 'bytes=$existing-');
      }
      final response = await request.close();
      if (response.statusCode != 200 && response.statusCode != 206) {
        throw HttpException('HTTP ${response.statusCode}');
      }
      final resuming = response.statusCode == 206 && existing > 0;
      var downloaded = resuming ? existing : 0;
      final total = resuming ? existing + response.contentLength : response.contentLength;
      final sink = part.openWrite(mode: resuming ? FileMode.append : FileMode.write);
      var lastPercent = -1;
      try {
        await for (final chunk in response) {
          if (_cancelRequested) throw const _Cancelled();
          sink.add(chunk);
          downloaded += chunk.length;
          final percent = downloadPercent(downloaded, total);
          if (percent != lastPercent) {
            lastPercent = percent;
            _set({
              'progress': percent,
              'downloadedBytes': downloaded,
              'totalBytes': total > 0 ? total : 0,
            });
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }
    } finally {
      client.close(force: true);
    }
  }

  static Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  // -- state ----------------------------------------------------------------

  Future<Map<String, dynamic>> getState() async {
    await _restoreIfNeeded();
    return _state;
  }

  Map<String, dynamic> cancel() {
    if (_state['status'] == 'downloading') _cancelRequested = true;
    return _state;
  }

  /// After a restart a ZIP downloaded earlier is still on disk: offer it as
  /// ready instead of downloading it again.
  Future<void> _restoreIfNeeded() async {
    if (_restored) return;
    _restored = true;
    if (_state['status'] == 'downloading') return;
    try {
      final dir = Directory(desktopPath(await ensureDesktopDataDirectory(), 'updates'));
      if (!await dir.exists()) return;
      final zips = <File>[];
      await for (final entity in dir.list()) {
        if (entity is File && entity.path.toLowerCase().endsWith('.zip')) {
          zips.add(entity);
        }
      }
      if (zips.isEmpty) return;
      zips.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
      await _loadPending();
      _latest = '${_pending['latest'] ?? ''}'.replaceFirst(RegExp(r'^v'), '');
      if (_latest.isEmpty || !isNewerVersion(_latest, currentVersion)) {
        // Stale file: already installed, or older than this build.
        await _deleteQuietly(zips.first);
        await _deleteQuietly(await _pendingFile());
        return;
      }
      _set({'status': 'ready', 'progress': 100, 'apkPath': zips.first.path, 'latest': _latest});
    } catch (_) {}
  }

  Future<File> _pendingFile() async {
    final dir = Directory(desktopPath(await ensureDesktopDataDirectory(), 'updates'));
    return File(desktopPath(dir, 'pending.json'));
  }

  Future<void> _savePending() async {
    try {
      final file = await _pendingFile();
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(_pending), flush: true);
    } catch (_) {}
  }

  Future<void> _loadPending() async {
    try {
      final file = await _pendingFile();
      if (!await file.exists()) return;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is Map) _pending = Map<String, dynamic>.from(decoded);
    } catch (_) {}
  }

  // -- install --------------------------------------------------------------

  /// Replaces the app files with the downloaded build and restarts the app.
  ///
  /// Only call it after the user agreed: the helper waits for this process to
  /// exit, copies the new files next to the .exe and launches it again.
  Future<Map<String, dynamic>> install() async {
    if (!Platform.isWindows) {
      return {'error': 'Updates are available in the Windows build only.'};
    }
    await _restoreIfNeeded();
    final path = '${_state['apkPath'] ?? ''}';
    if (path.isEmpty) return {'error': 'No downloaded update.'};
    final zip = File(path);
    if (!await zip.exists()) {
      _set({'status': 'idle', 'apkPath': null});
      return {'error': 'Update file is missing.'};
    }
    final exe = File(Platform.resolvedExecutable);
    final target = exe.parent;
    try {
      final probe = File(desktopPath(target, '.a-update-write-test'));
      await probe.writeAsString('1');
      await probe.delete();
    } catch (_) {
      return {
        'error': 'Install folder is not writable. Move A to a folder inside '
            'your user profile and try again.',
      };
    }
    try {
      final updates = Directory(desktopPath(await ensureDesktopDataDirectory(), 'updates'));
      final staging = Directory(desktopPath(updates, 'staging'));
      if (await staging.exists()) await staging.delete(recursive: true);
      await staging.create(recursive: true);
      final archive = ZipDecoder().decodeBytes(await zip.readAsBytes());
      for (final entry in archive.files) {
        if (!entry.isFile) continue;
        final name = entry.name.replaceAll('\\', '/');
        if (!isSafeArchivePath(name)) continue;
        final out = File(desktopPath(staging, name));
        await out.parent.create(recursive: true);
        await out.writeAsBytes(entry.content, flush: true);
      }
      final script = File(desktopPath(updates, 'apply-update.ps1'));
      await script.writeAsString(_applyScript, flush: true);
      await Process.start(
        'powershell.exe',
        [
          '-NoProfile',
          '-ExecutionPolicy',
          'Bypass',
          '-WindowStyle',
          'Hidden',
          '-File',
          script.path,
          '-ParentPid',
          '$pid',
          '-Source',
          staging.path,
          '-Target',
          target.path,
          '-Exe',
          exe.path,
          '-Zip',
          zip.path,
        ],
        mode: ProcessStartMode.detached,
      );
      // Give the helper a moment to start, then release the exe file locks.
      Timer(const Duration(milliseconds: 900), () => exit(0));
      return {'started': true};
    } catch (e) {
      return {'error': '$e'};
    }
  }

  static const String _applyScript = r'''
param([int]$ParentPid, [string]$Source, [string]$Target, [string]$Exe, [string]$Zip)
$ErrorActionPreference = 'SilentlyContinue'
Wait-Process -Id $ParentPid -Timeout 120
Start-Sleep -Milliseconds 700
robocopy $Source $Target /E /IS /IT /R:2 /W:1 | Out-Null
if (Test-Path -LiteralPath $Exe) {
  Start-Process -FilePath $Exe
  Remove-Item -LiteralPath $Zip -Force
}
Remove-Item -LiteralPath $Source -Recurse -Force
''';
}
