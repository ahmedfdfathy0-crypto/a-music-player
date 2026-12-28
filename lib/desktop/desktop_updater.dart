import 'dart:async';
import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'desktop_paths.dart';

/// Recent releases, newest first. Drafts are only visible to their owner, so
/// an anonymous request never sees them.
const String _releasesApi =
    'https://api.github.com/repos/ahmedfdfathy0-crypto/a-music-player/releases?per_page=30';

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

/// Picks the Windows setup EXE (preferred) or ZIP that matches
/// [architecture] (`x64` or `arm64`).
///
/// ARM64 machines fall back to the x64 build, which Windows runs under
/// emulation, when no native ARM64 asset exists.
WindowsAsset? selectWindowsAsset(List<dynamic> assets, String architecture) {
  final installers = <WindowsAsset>[];
  final archives = <WindowsAsset>[];
  for (final asset in assets) {
    if (asset is! Map) continue;
    final name = '${asset['name'] ?? ''}';
    final lower = name.toLowerCase();
    if (!lower.contains('windows')) continue;
    final isInstaller = lower.endsWith('.exe');
    if (!isInstaller && !lower.endsWith('.zip')) continue;
    final entry = WindowsAsset(
      name: name,
      url: '${asset['browser_download_url'] ?? ''}',
      digest: normalizeDigest(asset['digest']),
      size: (asset['size'] as num?)?.toInt() ?? 0,
    );
    (isInstaller ? installers : archives).add(entry);
  }
  // The setup EXE is preferred: it also creates shortcuts and the uninstaller.
  final candidates = [...installers, ...archives];
  if (candidates.isEmpty) return null;
  final exact = candidates.where((a) => a.name.toLowerCase().contains(architecture));
  if (exact.isNotEmpty) return exact.first;
  if (architecture == 'arm64') {
    // Windows on ARM runs x64 apps under emulation.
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
  // The other direction is not possible: an ARM64 build cannot run on an x64
  // machine. Only an asset without an architecture in its name is acceptable
  // then (audit D4).
  final neutral = candidates.where((a) {
    final name = a.name.toLowerCase();
    return !name.contains('arm64') && !name.contains('aarch64');
  });
  return neutral.isNotEmpty ? neutral.first : null;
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

/// A dotted version with an optional semver prerelease (`3.2.0-beta.2`).
class _Version implements Comparable<_Version> {
  const _Version(this.core, this.prerelease);

  final List<int> core;
  final List<String> prerelease;

  static _Version parse(String text) {
    var value = text.trim();
    if (value.startsWith('v') || value.startsWith('V')) {
      value = value.substring(1);
    }
    // Build metadata (`+64`) never affects ordering.
    value = value.split('+').first;
    final dash = value.indexOf('-');
    final coreText = dash < 0 ? value : value.substring(0, dash);
    final preText = dash < 0 ? '' : value.substring(dash + 1);
    final core = coreText.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    while (core.length < 3) {
      core.add(0);
    }
    return _Version(
      core.take(3).toList(),
      preText.isEmpty ? const <String>[] : preText.split('.'),
    );
  }

  @override
  int compareTo(_Version other) {
    for (var i = 0; i < 3; i++) {
      final diff = core[i].compareTo(other.core[i]);
      if (diff != 0) return diff;
    }
    // A release is newer than any prerelease of the same version.
    if (prerelease.isEmpty && other.prerelease.isEmpty) return 0;
    if (prerelease.isEmpty) return 1;
    if (other.prerelease.isEmpty) return -1;
    final shared = prerelease.length < other.prerelease.length
        ? prerelease.length
        : other.prerelease.length;
    for (var i = 0; i < shared; i++) {
      final a = prerelease[i];
      final b = other.prerelease[i];
      final aNumber = int.tryParse(a);
      final bNumber = int.tryParse(b);
      int diff;
      if (aNumber != null && bNumber != null) {
        diff = aNumber.compareTo(bNumber);
      } else if (aNumber != null) {
        diff = -1; // numeric identifiers sort before alphanumeric ones
      } else if (bNumber != null) {
        diff = 1;
      } else {
        diff = a.compareTo(b);
      }
      if (diff != 0) return diff;
    }
    return prerelease.length.compareTo(other.prerelease.length);
  }
}

/// Compares version names with semver rules (`3.1.0` is newer than `3.0.9`,
/// `3.2.0` is newer than `3.2.0-beta.2`).
///
/// Mirrors the in-app UI comparison, so a build can never be offered an
/// update it already has (or an older one).
bool isNewerVersion(String latest, String current) =>
    _Version.parse(latest).compareTo(_Version.parse(current)) > 0;

/// Version of a release entry without the `v` prefix.
String releaseVersion(Map<dynamic, dynamic> release) =>
    '${release['tag_name'] ?? ''}'.replaceFirst(RegExp(r'^v'), '');

/// The newest non-prerelease version in [releases], or empty.
String stableReleaseVersion(List<dynamic> releases) {
  for (final release in releases) {
    if (release is! Map || release['prerelease'] == true) continue;
    final version = releaseVersion(release);
    if (version.isNotEmpty) return version;
  }
  return '';
}

/// A release that can update this build, with the asset for this machine.
class ReleaseChoice {
  const ReleaseChoice({
    required this.version,
    required this.url,
    required this.notes,
    required this.asset,
    required this.prerelease,
  });

  final String version;
  final String url;
  final String notes;
  final WindowsAsset asset;
  final bool prerelease;
}

/// Picks the newest release newer than [currentVersion] that has a Windows
/// asset for [architecture].
///
/// Stable builds only get stable releases. A build that is already ahead of
/// the newest stable release (a beta tester) may also get prereleases, so
/// Beta installs can update to the next Beta instead of being stuck forever.
ReleaseChoice? selectReleaseForUpdate(
  List<dynamic> releases, {
  required String architecture,
  required String currentVersion,
}) {
  final stable = stableReleaseVersion(releases);
  final allowPrerelease =
      stable.isEmpty || !isNewerVersion(stable, currentVersion);
  for (final release in releases) {
    if (release is! Map) continue;
    final version = releaseVersion(release);
    if (version.isEmpty || !isNewerVersion(version, currentVersion)) continue;
    final prerelease = release['prerelease'] == true;
    if (prerelease && !allowPrerelease) continue;
    final asset = selectWindowsAsset(
      (release['assets'] as List?) ?? const <dynamic>[],
      architecture,
    );
    if (asset == null) continue;
    return ReleaseChoice(
      version: version,
      url: '${release['html_url'] ?? ''}',
      notes: '${release['body'] ?? ''}',
      asset: asset,
      prerelease: prerelease,
    );
  }
  return null;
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
        Uri.parse(_releasesApi),
        headers: const {
          'Accept': 'application/vnd.github+json',
          'User-Agent': _userAgent,
        },
      ).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) {
        return {'error': 'HTTP ${res.statusCode}'};
      }
      final decoded = jsonDecode(res.body);
      final releases = decoded is List ? decoded : const <dynamic>[];
      if (releases.isEmpty) return {'error': 'No releases found.'};
      final choice = selectReleaseForUpdate(
        releases,
        architecture: architecture,
        currentVersion: currentVersion,
      );
      // Not an error: the newest release may simply have no Windows build
      // yet (the Android-only releases). Reporting an error here made the UI
      // claim there is no internet connection.
      final stable = stableReleaseVersion(releases);
      final info = <String, dynamic>{
        'latest': choice?.version ?? stable,
        'url': choice?.url ?? '',
        'notes': choice?.notes ?? '',
        // The UI reuses `apkUrl` for the package of any platform.
        'apkUrl': choice?.asset.url ?? '',
        'currentVersion': currentVersion,
        'currentCode': currentBuild,
        'architecture': architecture,
        'noWindowsAsset': choice == null,
        'prerelease': choice?.prerelease ?? false,
      };
      if (choice == null) return info;
      _pending = {
        'latest': choice.version,
        'url': choice.asset.url,
        'digest': choice.asset.digest,
        'asset': choice.asset.name,
      };
      await _savePending();
      info['assetName'] = choice.asset.name;
      info['assetSize'] = choice.asset.size;
      info['emulated'] = choice.asset.emulated;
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

  /// `.exe` for the setup installer, `.zip` for the portable archive.
  String _packageExtension(String url) {
    final asset = '${_pending['asset'] ?? ''}'.toLowerCase();
    if (asset.endsWith('.exe')) return '.exe';
    if (asset.endsWith('.zip')) return '.zip';
    final path = Uri.tryParse('${_pending['url'] ?? url}')?.path.toLowerCase() ?? '';
    return path.endsWith('.exe') ? '.exe' : '.zip';
  }

  Future<void> _runDownload(String url) async {
    final dir = Directory(desktopPath(await ensureDesktopDataDirectory(), 'updates'));
    // A restart between check and download loses the digest from memory.
    if (_pending['digest'] == null) await _loadPending();
    final safe = _latest.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
    final target = File(desktopPath(dir, 'A-$safe-windows${_packageExtension(url)}'));
    final part = File('${target.path}.part');
    try {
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

  /// After a restart a package downloaded earlier is still on disk: offer it
  /// as ready instead of downloading it again.
  Future<void> _restoreIfNeeded() async {
    if (_restored) return;
    _restored = true;
    if (_state['status'] == 'downloading') return;
    try {
      final dir = Directory(desktopPath(await ensureDesktopDataDirectory(), 'updates'));
      if (!await dir.exists()) return;
      final packages = <File>[];
      await for (final entity in dir.list()) {
        if (entity is! File) continue;
        final lower = entity.path.toLowerCase();
        if (lower.endsWith('.zip') || lower.endsWith('.exe')) {
          packages.add(entity);
        }
      }
      if (packages.isEmpty) return;
      packages.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
      await _loadPending();
      _latest = '${_pending['latest'] ?? ''}'.replaceFirst(RegExp(r'^v'), '');
      if (_latest.isEmpty || !isNewerVersion(_latest, currentVersion)) {
        // Stale file: already installed, or older than this build.
        await _deleteQuietly(packages.first);
        await _deleteQuietly(await _pendingFile());
        return;
      }
      _set({'status': 'ready', 'progress': 100, 'apkPath': packages.first.path, 'latest': _latest});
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

  /// Installs the downloaded build and restarts the app.
  ///
  /// A setup EXE (the normal release) runs silently in per-user mode. A ZIP
  /// is applied by a helper that waits for this process to exit, copies the
  /// new files next to the .exe and launches it again.
  ///
  /// Only call it after the user agreed.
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
    if (path.toLowerCase().endsWith('.exe')) {
      return _installSetup(zip);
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
      Timer(const Duration(milliseconds: 3000), () => exit(0));
      return {'started': true};
    } catch (e) {
      return {'error': '$e'};
    }
  }

  /// Runs the Inno Setup installer silently in per-user mode, then exits so
  /// it can replace the files.
  Future<Map<String, dynamic>> _installSetup(File setup) async {
    try {
      await Process.start(
        setup.path,
        ['/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/CLOSEAPPLICATIONS'],
        mode: ProcessStartMode.detached,
      );
      Timer(const Duration(milliseconds: 3000), () => exit(0));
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
