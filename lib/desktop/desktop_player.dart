import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'desktop_paths.dart';

/// Dart-side implementation of `com.a.musicplayer/player`.
///
/// M1 keeps the queue, history and playback state; the real audio engine
/// (media_kit) plugs into the playback methods during M2.
class DesktopPlayer {
  final List<Map<String, dynamic>> _queue = <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> _recent = <Map<String, dynamic>>[];
  final Map<String, int> _playCounts = <String, int>{};
  List<Map<String, dynamic>>? _library;
  int _index = 0;
  int _positionMs = 0;
  bool _playing = false;
  bool _shuffle = false;
  int _repeat = 0;
  int _abA = -1;
  int _abB = -1;
  int _sleepMinutes = 0;
  bool _sleepEndOfTrack = false;
  int _sleepAfterTracks = 0;
  bool _sleepEndOfAlbum = false;
  DateTime? _sleepEndsAt;
  int _listenedMs = 0;

  Map<String, dynamic>? get _current =>
      _index >= 0 && _index < _queue.length ? _queue[_index] : null;

  Map<String, dynamic>? get _next {
    if (_queue.isEmpty) return null;
    final i = _index + 1;
    if (i < _queue.length) return _queue[i];
    return _repeat == 1 ? _queue.first : null;
  }

  bool get _sleepActive =>
      _sleepEndsAt != null ||
      _sleepAfterTracks > 0 ||
      _sleepEndOfTrack ||
      _sleepEndOfAlbum;

  int get _sleepRemainingMs {
    final at = _sleepEndsAt;
    if (at == null) return 0;
    final ms = at.difference(DateTime.now()).inMilliseconds;
    return ms < 0 ? 0 : ms;
  }

  Map<String, dynamic> get _state {
    if (_sleepEndsAt != null && _sleepRemainingMs == 0) {
      _sleepEndsAt = null;
      _sleepMinutes = 0;
      _playing = false;
    }
    final current = _current;
    final next = _next;
    return <String, dynamic>{
      'trackId': '${current?['id'] ?? ''}',
      'title': '${current?['title'] ?? ''}',
      'artist': '${current?['artist'] ?? ''}',
      'durationMs': (current?['durationMs'] as num?)?.toInt() ?? 0,
      'positionMs': _positionMs,
      'isPlaying': _playing,
      'isReady': current != null,
      'hasQueue': _queue.isNotEmpty,
      'nextTitle': '${next?['title'] ?? ''}',
      'nextArtist': '${next?['artist'] ?? ''}',
      'shuffleEnabled': _shuffle,
      'repeatMode': _repeat,
      'batteryPct': -1,
      'powerSaveMode': false,
      'sleepActive': _sleepActive,
      'sleepRemainingMs': _sleepRemainingMs,
      'sleepMinutes': _sleepMinutes,
      'sleepAfterTracks': _sleepAfterTracks,
      'sleepEndsAtTrackEnd': _sleepEndOfTrack,
      'sleepEndsAtAlbum': _sleepEndOfAlbum,
      'abA': _abA,
      'abB': _abB,
      'remoteUrl': '',
      'bassEnergy': 0.0,
    };
  }

  Future<List<Map<String, dynamic>>> _loadLibrary() async {
    final cached = _library;
    if (cached != null) return cached;
    final tracks = <Map<String, dynamic>>[];
    try {
      final file = File(desktopPath(
          await ensureDesktopDataDirectory(), 'library_cache.json'));
      if (await file.exists()) {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is List) {
          for (final row in decoded) {
            if (row is Map) tracks.add(Map<String, dynamic>.from(row));
          }
        }
      }
    } catch (_) {}
    return _library = tracks;
  }

  Map<String, dynamic> _trackFrom(Object? value) {
    if (value is Map) return Map<String, dynamic>.from(value);
    return <String, dynamic>{
      'id': '$value',
      'title': '$value',
      'artist': '',
      'uri': '$value',
      'durationMs': 0,
    };
  }

  void _remember(Map<String, dynamic> track) {
    final id = '${track['id'] ?? track['uri'] ?? ''}';
    if (id.isEmpty) return;
    _playCounts[id] = (_playCounts[id] ?? 0) + 1;
    _recent.insert(0, {...track, 'playedAtMs': DateTime.now().millisecondsSinceEpoch});
    if (_recent.length > 200) _recent.removeLast();
  }

  Map<String, dynamic> _history() => <String, dynamic>{
        'recent': jsonEncode(_recent),
        'counts': jsonEncode(_playCounts),
        'daily': '{}',
        'listenedMs': _listenedMs,
      };

  Future<String> _readCrashLog() async {
    try {
      final file = await desktopCrashLogFile();
      if (await file.exists()) return await file.readAsString();
    } catch (_) {}
    return '';
  }

  Future<void> _clearCrashLog() async {
    try {
      final file = await desktopCrashLogFile();
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  Future<void> _openInBrowser(Object? args) async {
    final url = args is Map ? '${args['url'] ?? ''}' : '${args ?? ''}';
    if (url.isEmpty) return;
    try {
      if (Platform.isWindows) {
        await Process.start('cmd', ['/c', 'start', '', url],
            mode: ProcessStartMode.detached);
      } else if (Platform.isMacOS) {
        await Process.start('open', [url], mode: ProcessStartMode.detached);
      } else {
        await Process.start('xdg-open', [url], mode: ProcessStartMode.detached);
      }
    } catch (_) {}
  }

  void _playQueue(Object? args) {
    if (args is! Map) return;
    final raw = args['tracks'];
    final tracks = raw is List
        ? raw.map(_trackFrom).toList()
        : <Map<String, dynamic>>[];
    if (tracks.isEmpty) return;
    _queue
      ..clear()
      ..addAll(tracks);
    final start = (args['index'] ?? args['startIndex']) as num?;
    _index = (start?.toInt() ?? 0).clamp(0, _queue.length - 1);
    _positionMs = 0;
    _playing = true;
    _remember(_queue[_index]);
  }

  void _playNext(Object? args) {
    if (args is! Map) return;
    final track = _trackFrom(args['track']);
    _queue.insert((_index + 1).clamp(0, _queue.length), track);
  }

  void _move(Object? from, Object? to) {
    if (from is! num || to is! num) return;
    final a = from.toInt();
    final b = to.toInt();
    if (a < 0 || a >= _queue.length || b < 0 || b >= _queue.length) return;
    final current = _current;
    final track = _queue.removeAt(a);
    _queue.insert(b, track);
    if (current != null) {
      final newIndex = _queue.indexOf(current);
      if (newIndex >= 0) _index = newIndex;
    }
  }

  void _skip(int delta) {
    if (_queue.isEmpty) return;
    if (_repeat == 2) {
      _positionMs = 0;
      return;
    }
    var next = _index + delta;
    if (next >= _queue.length) next = _repeat == 1 ? 0 : _queue.length - 1;
    if (next < 0) next = 0;
    _index = next;
    _positionMs = 0;
    _playing = true;
    _remember(_queue[_index]);
  }

  void _setSleepTimer(Object? args) {
    final map = args is Map ? args : const <String, dynamic>{};
    _sleepMinutes = (map['minutes'] as num?)?.toInt() ?? 0;
    _sleepEndOfTrack = map['endOfTrack'] == true;
    _sleepAfterTracks = (map['afterTracks'] as num?)?.toInt() ?? 0;
    _sleepEndOfAlbum = map['endOfAlbum'] == true;
    _sleepEndsAt = _sleepMinutes > 0
        ? DateTime.now().add(Duration(minutes: _sleepMinutes))
        : null;
  }

  Future<Object?> handle(MethodCall call) async {
    final args = call.arguments;
    switch (call.method) {
      case 'getTracks':
        return _loadLibrary();
      case 'getState':
        return _state;
      case 'getQueue':
        return _queue;
      case 'getHistory':
        return _history();
      case 'clearHistory':
        _recent.clear();
        _playCounts.clear();
        _listenedMs = 0;
        return null;
      case 'getGenres':
        return <dynamic>[];
      case 'getAudioOutput':
        return <String, dynamic>{
          'type': 'speakers',
          'name': 'Default output',
        };
      case 'getAlbumArt':
      case 'getAlbumMood':
        return null;
      case 'getSpectrum':
        return List<double>.filled(16, 0);
      case 'setSpectrumEnabled':
        return null;
      case 'getCrashLog':
        return _readCrashLog();
      case 'clearCrashLog':
        await _clearCrashLog();
        return null;
      case 'openWebBrowser':
        await _openInBrowser(args);
        return null;
      case 'playQueue':
        _playQueue(args);
        return null;
      case 'playNext':
        _playNext(args);
        return null;
      case 'playStream':
        _playQueue({
          'tracks': [
            if (args is Map)
              {
                'id': '${args['url'] ?? ''}',
                'title': '${args['title'] ?? ''}',
                'artist': 'Stream',
                'uri': '${args['url'] ?? ''}',
                'durationMs': 0,
              },
          ],
          'index': 0,
        });
        return null;
      case 'jumpTo':
        if (args is num && _queue.isNotEmpty) {
          _index = args.toInt().clamp(0, _queue.length - 1);
          _positionMs = 0;
          _playing = true;
        }
        return null;
      case 'moveInQueue':
        if (args is Map) _move(args['from'], args['to']);
        return null;
      case 'removeFromQueue':
        if (args is num) {
          final i = args.toInt();
          if (i >= 0 && i < _queue.length) {
            _queue.removeAt(i);
            if (_index >= _queue.length) _index = _queue.length - 1;
            if (_index < 0) _index = 0;
          }
        }
        return null;
      case 'seekTo':
        if (args is num) _positionMs = args.toInt();
        return null;
      case 'togglePlay':
        _playing = !_playing;
        return null;
      case 'play':
        _playing = true;
        return null;
      case 'pause':
        _playing = false;
        return null;
      case 'stop':
        _playing = false;
        _positionMs = 0;
        return null;
      case 'next':
        _skip(1);
        return null;
      case 'previous':
        _skip(-1);
        return null;
      case 'toggleShuffle':
        _shuffle = !_shuffle;
        return null;
      case 'cycleRepeat':
        _repeat = (_repeat + 1) % 3;
        return null;
      case 'setAbRepeat':
        if (args is Map) {
          _abA = (args['a'] as num?)?.toInt() ?? -1;
          _abB = (args['b'] as num?)?.toInt() ?? -1;
        }
        return null;
      case 'setSleepTimer':
        _setSleepTimer(args);
        return null;
      case 'deleteTrack':
        return false;
      case 'trimAudio':
      case 'shareFile':
      case 'showCastDialog':
      default:
        return null;
    }
  }
}
