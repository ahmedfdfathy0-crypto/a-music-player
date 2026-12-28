import 'dart:convert';

import 'package:flutter/services.dart';

import 'desktop_player.dart';
import 'desktop_settings.dart';

/// Dart-side implementation of `com.a.musicplayer/dsp`.
///
/// Holds the full DSP settings map the UI sliders read (same schema as the
/// Android Kotlin processor), persists it with the desktop settings, and
/// forwards it to the mpv filter chain built in [desktop_audio_filters.dart].
class DesktopDsp {
  DesktopDsp(this._settings, this._player);

  final DesktopSettings _settings;
  final DesktopPlayer _player;
  bool _loaded = false;
  Future<void>? _loading;
  Map<String, dynamic> _values = _defaults();

  /// Mirrors the defaults of `_dsp` in lib/main.dart, plus the desktop-only
  /// extension keys (`eqBands`, `exclusive`).
  static Map<String, dynamic> _defaults() => <String, dynamic>{
        'processed': false,
        'mode': 'airpods',
        'bass': 0.0,
        'clarity': 0.35,
        'spatial': false,
        'orbitSpeed': 1.0,
        'orbitDepth': 0.6,
        'orbitDirection': 1,
        'eqEnabled': false,
        'eqGains': <double>[0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
        'eqBands': <Map<String, dynamic>>[],
        'eqPreamp': 0.0,
        'resample96k': false,
        'upmix71': false,
        'bassMono': false,
        'stereoWidth': 1.0,
        'karaoke': false,
        'karaokeAmount': 0.8,
        'subBass': 0.0,
        'noiseGate': 0.0,
        'denoise': 0.0,
        'crossfeed': 0.0,
        'nightMode': false,
        'skipSilence': false,
        'crossfadeMs': 0,
        'gapless': true,
        'replayGain': false,
        'replayGainAlbum': false,
        'bassFrequency': 105.0,
        'bassHarmonics': 0.0,
        'balance': 0.0,
        'outputRate': 0,
        'masterGainDb': 0.0,
        'lookaheadLimiter': false,
        'engineQuality': 1,
        'engineInputRate': 0,
        'engineOutputRate': 0,
        'engineChannels': 0,
        'engineEncoding': '',
        'engineResampling': false,
        'engineTaps': 0,
        'speed': 1.0,
        'lockPitch': true,
        'exclusive': false,
      };

  /// Loads the persisted DSP map once; concurrent callers wait for the same
  /// load instead of reading the defaults (audit D2).
  Future<void> _ensureLoaded() {
    if (_loaded) return Future<void>.value();
    return _loading ??= _load();
  }

  Future<void> _load() async {
    try {
      final raw = await _settings.desktopValueAsync<String>('dsp');
      if (raw == null) return;
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        _values = {..._defaults(), ...Map<String, dynamic>.from(decoded)};
      }
    } catch (_) {
      // Corrupt DSP JSON falls back to the defaults.
    } finally {
      _loaded = true;
    }
  }

  Future<void> _persist() =>
      _settings.desktopSet('dsp', jsonEncode(_values));

  Future<Map<String, dynamic>> _apply(Object? args) async {
    if (args is Map) _values = {..._values, ...Map<String, dynamic>.from(args)};
    await _persist();
    await _player.applyDsp(_values);
    return _values;
  }

  Future<Object?> handle(MethodCall call) async {
    await _ensureLoaded();
    switch (call.method) {
      case 'getDspState':
        return _values;
      case 'setDsp':
      case 'setPlayback':
        return _apply(call.arguments);
      case 'setSkipSilence':
        return _apply({'skipSilence': call.arguments == true});
      default:
        return null;
    }
  }
}
