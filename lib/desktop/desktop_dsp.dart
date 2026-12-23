import 'dart:convert';

import 'package:flutter/services.dart';

import 'desktop_player.dart';
import 'desktop_settings.dart';

/// Dart-side implementation of `com.a.musicplayer/dsp`.
///
/// Holds the full DSP settings map the UI sliders read, persists it with the
/// rest of the desktop settings, and (from M2 on) forwards the values to the
/// audio engine filters.
class DesktopDsp {
  DesktopDsp(this._settings, this._player);

  final DesktopSettings _settings;
  final DesktopPlayer _player;
  bool _loaded = false;
  Map<String, dynamic> _values = _defaults();

  static Map<String, dynamic> _defaults() => <String, dynamic>{
        'balance': 0.0,
        'bass': 0.0,
        'bassFrequency': 80.0,
        'bassHarmonics': 0.3,
        'bassMono': false,
        'clarity': 0.6,
        'crossfadeMs': 0,
        'crossfeed': 0.0,
        'denoise': false,
        'eqEnabled': false,
        'eqGains': <double>[0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
        'eqPreamp': 0.0,
        'gapless': true,
        'karaoke': false,
        'karaokeAmount': 0.5,
        'lockPitch': true,
        'mode': 0,
        'nightMode': false,
        'noiseGate': false,
        'orbitDepth': 0.5,
        'orbitDirection': 1,
        'orbitSpeed': 1.0,
        'processed': true,
        'replayGain': false,
        'replayGainAlbum': false,
        'skipSilence': false,
        'spatial': false,
        'speed': 1.0,
        'stereoWidth': 1.0,
        'subBass': 0.0,
      };

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    final raw = await _settings.desktopValueAsync<String>('dsp');
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        _values = {..._defaults(), ...Map<String, dynamic>.from(decoded)};
      }
    } catch (_) {}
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
