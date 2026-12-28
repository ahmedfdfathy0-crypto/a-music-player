import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';

import 'desktop_audio_filters.dart';
import 'desktop_library.dart';
import 'desktop_paths.dart';

/// Dart-side implementation of `com.a.musicplayer/player`.
///
/// The Android build talks to a Media3 service; on desktop the same channel
/// is answered here, backed by media_kit (mpv/libmpv). The mpv playlist is the
/// source of truth for playback order, and [_queue] mirrors it for the UI.
class DesktopPlayer {
  DesktopPlayer(this._library);

  final DesktopLibrary _library;
  final List<Map<String, dynamic>> _queue = <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> _recent = <Map<String, dynamic>>[];
  final Map<String, int> _playCounts = <String, int>{};
  Player? _engine;
  Timer? _sleepTimer;
  Map<String, dynamic> _dsp = const <String, dynamic>{};
  int _index = 0;
  int _positionMs = 0;
  int _durationMs = 0;
  bool _playing = false;
  bool _shuffle = false;
  int _repeat = 0;
  int _abA = -1;
  int _abB = -1;
  // Number of playlist commands of ours that mpv has not mirrored yet: the
  // playlist stream must not update [_queue] in the middle of one (D7).
  int _mpvMutations = 0;
  // Whether 96 kHz resampling is currently applied to the engine.
  bool _resample96k = false;
  // Real output figures reported by mpv for the status bar.
  String _audioFormat = '';
  int _sampleRate = 0;
  String _audioChannels = '';
  int _channelCount = 0;
  double _volume = 100;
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

  // -- engine ---------------------------------------------------------------

  Player get _mpv => _engine ??= _createEngine();

  Player _createEngine() {
    MediaKit.ensureInitialized();
    final player = Player();
    player.stream.position.listen((value) {
      _positionMs = value.inMilliseconds;
    });
    player.stream.duration.listen((value) {
      _durationMs = value.inMilliseconds;
    });
    player.stream.playing.listen((value) {
      _playing = value;
    });
    player.stream.playlist.listen((value) {
      if (_mpvMutations > 0) return;
      _mirrorPlaylist(value);
    });
    player.stream.audioParams.listen((params) {
      _audioFormat = params.format ?? '';
      _sampleRate = params.sampleRate ?? 0;
      _audioChannels = params.channels ?? '';
      _channelCount = params.channelCount ?? 0;
    });
    player.stream.error.listen((message) {
      appendDesktopCrashLog('audio engine: $message');
    });
    return player;
  }

  String _uriOf(Map<String, dynamic> track) => '${track['uri'] ?? ''}';

  /// Mirrors mpv's playlist (the real playback order, shuffled or not) into
  /// [_queue], so [_index] always indexes the list the UI shows.
  void _mirrorPlaylist(Playlist playlist) {
    final previous = _current;
    final reordered = reorderQueueByUri(
      _queue,
      [for (final media in playlist.medias) media.uri],
    );
    if (reordered != null) {
      _queue
        ..clear()
        ..addAll(reordered);
    }
    final index = playlist.index;
    if (index < 0 || index >= _queue.length) return;
    _index = index;
    final current = _current;
    if (!identical(previous, current)) {
      _positionMs = 0;
      if (current != null) _remember(current);
    }
  }

  /// Applies playback-level DSP values to the engine.
  ///
  /// The full mpv filter chain (bass, EQ, 96 kHz, 7.1) is built in M5; speed
  /// and pitch locking already work now.
  Future<void> applyDsp(Map<String, dynamic> values) async {
    _dsp = Map<String, dynamic>.from(values);
    final engine = _engine;
    if (engine == null) return;
    final speed =
        ((values['speed'] as num?)?.toDouble() ?? 1.0).clamp(0.25, 4.0);
    try {
      await engine.setRate(speed);
    } catch (_) {
      // Keep the rest of the DSP chain usable.
    }
    final platform = engine.platform;
    if (platform is! NativePlayer) return;
    // A property this mpv build does not know must not abort the others
    // (audit D15).
    await _setProperty(
        platform, 'audio-pitch-correction', values['lockPitch'] != false ? 'yes' : 'no');
    await _setProperty(platform, 'af', buildAudioFilterChain(values) ?? '');
    final outputRate = (values['outputRate'] as num?)?.toInt() ??
        (values['resample96k'] == true ? 2 : 0);
    if (outputRate == 1 || outputRate == 2) {
      await _setProperty(
          platform, 'audio-samplerate', outputRate == 1 ? '48000' : '96000');
      _resample96k = true;
    } else if (_resample96k) {
      await _setProperty(platform, 'audio-samplerate', '0');
      _resample96k = false;
    }
    await _setProperty(platform, 'audio-channels',
        values['upmix71'] == true ? '7.1' : 'auto-safe');
    await _setProperty(platform, 'audio-exclusive',
        values['exclusive'] == true ? 'yes' : 'no');
    final replayGain = values['replayGain'] == true;
    await _setProperty(
        platform,
        'replaygain',
        !replayGain
            ? 'no'
            : (values['replayGainAlbum'] == true ? 'album' : 'track'));
  }

  Future<void> _setProperty(
      NativePlayer platform, String name, String value) async {
    try {
      await platform.setProperty(name, value);
    } catch (_) {
      // Unsupported property or value on this mpv: ignore it.
    }
  }

  // -- state ----------------------------------------------------------------

  Map<String, dynamic> get _state {
    final current = _current;
    final next = _next;
    final trackDuration =
        (current?['durationMs'] as num?)?.toInt() ?? 0;
    return <String, dynamic>{
      'trackId': '${current?['id'] ?? ''}',
      'title': '${current?['title'] ?? ''}',
      'artist': '${current?['artist'] ?? ''}',
      'durationMs': _durationMs > 0 ? _durationMs : trackDuration,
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
      'audioFormat': _audioFormat,
      'sampleRate': _sampleRate,
      'audioChannels': _audioChannels,
      'channelCount': _channelCount,
      'volume': _volume,
    };
  }

  // -- library / history ----------------------------------------------------

  Future<List<Map<String, dynamic>>> _loadLibrary(Object? args) =>
      _library.tracks(
        forceRescan: args is Map && args['forceRescan'] == true,
      );

  Future<Uint8List?> _albumArt(Object? args) {
    final albumId =
        args is Map ? (args['albumId'] as num?)?.toInt() ?? -1 : -1;
    return _library.albumArt(albumId);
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
    _recent.insert(
        0, {...track, 'playedAtMs': DateTime.now().millisecondsSinceEpoch});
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

  // -- controls -------------------------------------------------------------

  Future<void> _playQueue(Object? args) async {
    if (args is! Map) return;
    final raw = args['tracks'];
    if (raw is! List) return;
    final tracks = raw
        .map(_trackFrom)
        .where((track) => _uriOf(track).isNotEmpty)
        .toList();
    if (tracks.isEmpty) return;
    _queue
      ..clear()
      ..addAll(tracks);
    final start = (args['index'] ?? args['startIndex']) as num?;
    _index = (start?.toInt() ?? 0).clamp(0, _queue.length - 1);
    _remember(_queue[_index]);
    await _mpv.open(
      Playlist(
        [for (final track in _queue) Media(_uriOf(track))],
        index: _index,
      ),
    );
    await _mpv.setShuffle(_shuffle);
    await _setRepeat(_repeat);
    if (_dsp.isNotEmpty) await applyDsp(_dsp);
  }

  Future<void> _playNext(Object? args) async {
    if (args is! Map) return;
    final track = _trackFrom(args['track']);
    final uri = _uriOf(track);
    if (uri.isEmpty) return;
    final at = (_index + 1).clamp(0, _queue.length);
    final platform = _engine?.platform;
    if (platform is NativePlayer) {
      _mpvMutations++;
      try {
        // mpv: loadfile <url> insert-at <index> (playlist-insert is not a command).
        await platform.command(['loadfile', uri, 'insert-at', '$at']);
        // Only mirror the insert once mpv accepted it (audit D16).
        _queue.insert(at, track);
      } catch (_) {
        // mpv refused: the queue stays as it was.
      } finally {
        _mpvMutations--;
      }
    } else {
      _queue.insert(at, track);
    }
  }

  Future<void> _move(Object? from, Object? to) async {
    if (from is! num || to is! num) return;
    final a = from.toInt();
    final b = to.toInt();
    if (a < 0 || a >= _queue.length || b < 0 || b >= _queue.length) return;
    final platform = _engine?.platform;
    _mpvMutations++;
    try {
      if (platform is NativePlayer) {
        await platform.command(['playlist-move', '$a', '$b']);
      }
      final current = _current;
      final track = _queue.removeAt(a);
      _queue.insert(b, track);
      if (current != null) {
        final index = _queue.indexOf(current);
        if (index >= 0) _index = index;
      }
    } catch (_) {
      // mpv refused: the queue keeps its order.
    } finally {
      _mpvMutations--;
    }
  }

  Future<void> _remove(Object? index) async {
    if (index is! num) return;
    final i = index.toInt();
    if (i < 0 || i >= _queue.length) return;
    final platform = _engine?.platform;
    _mpvMutations++;
    try {
      if (platform is NativePlayer) {
        await platform.command(['playlist-remove', '$i']);
      }
      _queue.removeAt(i);
      // Removing an entry before the current one shifts it down by one.
      if (i < _index) _index--;
      if (_index >= _queue.length) _index = _queue.length - 1;
      if (_index < 0) _index = 0;
      if (i == _index && _queue.isNotEmpty) _remember(_queue[_index]);
    } catch (_) {
      // mpv refused: the queue keeps its entries.
    } finally {
      _mpvMutations--;
    }
  }

  void _setSleepTimer(Object? args) {
    final map = args is Map ? args : const <String, dynamic>{};
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepMinutes = (map['minutes'] as num?)?.toInt() ?? 0;
    _sleepEndOfTrack = map['endOfTrack'] == true;
    _sleepAfterTracks = (map['afterTracks'] as num?)?.toInt() ?? 0;
    _sleepEndOfAlbum = map['endOfAlbum'] == true;
    _sleepEndsAt = _sleepMinutes > 0
        ? DateTime.now().add(Duration(minutes: _sleepMinutes))
        : null;
    if (_sleepMinutes > 0) {
      _sleepTimer = Timer(Duration(minutes: _sleepMinutes), () {
        _sleepTimer = null;
        _sleepEndsAt = null;
        _sleepMinutes = 0;
        if (_engine != null) unawaited(_engine!.pause());
      });
    }
  }

  Future<void> _setRepeat(int value) async {
    _repeat = value;
    final engine = _engine;
    if (engine == null) return;
    await engine.setPlaylistMode(switch (value) {
      1 => PlaylistMode.loop,
      2 => PlaylistMode.single,
      _ => PlaylistMode.none,
    });
  }

  Future<Object?> handle(MethodCall call) async {
    final args = call.arguments;
    switch (call.method) {
      case 'getTracks':
        return _loadLibrary(args);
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
        return _albumArt(args);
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
        await _playQueue(args);
        return null;
      case 'playNext':
        await _playNext(args);
        return null;
      case 'playStream':
        await _playQueue({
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
          await _mpv.jump(_index);
        }
        return null;
      case 'moveInQueue':
        if (args is Map) await _move(args['from'], args['to']);
        return null;
      case 'removeFromQueue':
        await _remove(args);
        return null;
      case 'seekTo':
        if (args is num) {
          _positionMs = args.toInt();
          await _mpv.seek(Duration(milliseconds: _positionMs));
        }
        return null;
      case 'getVolume':
        return _volume;
      case 'setVolume':
        if (args is num) {
          _volume = args.toDouble().clamp(0.0, 100.0).toDouble();
          await _mpv.setVolume(_volume);
        }
        return null;
      case 'togglePlay':
        await _mpv.playOrPause();
        return null;
      case 'play':
        await _mpv.play();
        return null;
      case 'pause':
        await _mpv.pause();
        return null;
      case 'stop':
        await _mpv.stop();
        return null;
      case 'next':
        await _mpv.next();
        return null;
      case 'previous':
        await _mpv.previous();
        return null;
      case 'toggleShuffle':
        _shuffle = !_shuffle;
        await _mpv.setShuffle(_shuffle);
        return null;
      case 'cycleRepeat':
        await _setRepeat((_repeat + 1) % 3);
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
        return _library.deleteTrack('${args ?? ''}');
      case 'trimAudio':
      case 'shareFile':
      case 'showCastDialog':
      default:
        return null;
    }
  }
}

/// Reorders [queue] to match [uris] (mpv's playlist order), pairing entries by
/// URI. Duplicate URIs are paired in their queue order. Returns null when
/// [uris] is not a pure reorder of [queue], so callers keep what they have.
List<Map<String, dynamic>>? reorderQueueByUri(
  List<Map<String, dynamic>> queue,
  List<String> uris,
) {
  if (uris.length != queue.length) return null;
  final byUri = <String, List<int>>{};
  for (var i = 0; i < queue.length; i++) {
    byUri.putIfAbsent('${queue[i]['uri'] ?? ''}', () => <int>[]).add(i);
  }
  final reordered = <Map<String, dynamic>>[];
  for (final uri in uris) {
    final indices = byUri[uri];
    if (indices == null || indices.isEmpty) return null;
    reordered.add(queue[indices.removeAt(0)]);
  }
  return reordered;
}
