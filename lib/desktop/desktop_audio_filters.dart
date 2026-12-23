/// Builds the mpv/FFmpeg audio filter chain for the DSP settings map.
///
/// Pure Dart on purpose: no Flutter imports, so the chain logic can be
/// reasoned about (and tested) on its own. The settings keys match the
/// Android DSP bridge in `lib/main.dart`, so both platforms share one schema.
library;

/// Center frequencies of the built-in 10-band graphic equalizer.
const List<double> eqBandFrequencies = <double>[
  31,
  62,
  125,
  250,
  500,
  1000,
  2000,
  4000,
  8000,
  16000,
];

double _num(Object? value, double fallback) =>
    value is num ? value.toDouble() : fallback;

bool _flag(Object? value) => value == true;

String _db(double value) => value.toStringAsFixed(2);

String _eq(double frequency, double gain, {double q = 1.41}) =>
    'equalizer=f=${frequency.toStringAsFixed(1)}:t=q:w=${q.toStringAsFixed(2)}:g=${_db(gain)}';

/// The `lavfi` filter list for [dsp]; empty when everything is neutral.
List<String> audioFilterSegments(Map<String, dynamic> dsp) {
  final filters = <String>[];

  // -- stereo image -------------------------------------------------------
  final width = _num(dsp['stereoWidth'], 1.0).clamp(0.0, 2.0);
  if ((width - 1.0).abs() > 0.01) {
    final a = (1 + width) / 2;
    final b = (1 - width) / 2;
    filters.add(
        'pan=stereo|c0=${a.toStringAsFixed(3)}*c0+${b.toStringAsFixed(3)}*c1'
        '|c1=${b.toStringAsFixed(3)}*c0+${a.toStringAsFixed(3)}*c1');
  }
  final balance = _num(dsp['balance'], 0.0).clamp(-1.0, 1.0);
  if (balance.abs() > 0.01) {
    final left = balance < 0 ? 1.0 : 1.0 - balance;
    final right = balance > 0 ? 1.0 : 1.0 + balance;
    filters.add('pan=stereo|c0=${left.toStringAsFixed(3)}*c0'
        '|c1=${right.toStringAsFixed(3)}*c1');
  }

  // -- mono bass: keep everything above 120 Hz, center the lows ------------
  if (_flag(dsp['bassMono'])) {
    filters.add(
      'asplit=2[mb0][mb1];'
      '[mb0]highpass=f=120[mbhi];'
      '[mb1]lowpass=f=120,pan=mono|c0=0.5*c0+0.5*c1[mblo];'
      '[mbhi][mblo]amix=inputs=2:normalize=0',
    );
  }

  // -- equalizer ----------------------------------------------------------
  if (_flag(dsp['eqEnabled'])) {
    final preamp = _num(dsp['eqPreamp'], 0.0).clamp(-24.0, 24.0);
    if (preamp.abs() > 0.01) filters.add('volume=${_db(preamp)}dB');
    final gains = dsp['eqGains'];
    if (gains is List) {
      for (var i = 0; i < eqBandFrequencies.length && i < gains.length; i++) {
        final gain = _num(gains[i], 0.0).clamp(-24.0, 24.0);
        if (gain.abs() < 0.05) continue;
        filters.add(_eq(eqBandFrequencies[i], gain));
      }
    }
    // Optional parametric extension: extra bands with their own frequency/Q.
    final extra = dsp['eqBands'];
    if (extra is List) {
      for (final band in extra) {
        if (band is! Map) continue;
        final frequency = _num(band['freq'], 0).clamp(20.0, 20000.0);
        final q = _num(band['q'], 1.0).clamp(0.1, 18.0);
        final gain = _num(band['gain'], 0).clamp(-24.0, 24.0);
        if (frequency <= 0 || gain.abs() < 0.05) continue;
        filters.add(_eq(frequency, gain, q: q));
      }
    }
  }

  // -- bass engine --------------------------------------------------------
  final bass = _num(dsp['bass'], 0.0).clamp(0.0, 1.0);
  final bassFrequency = _num(dsp['bassFrequency'], 105.0).clamp(30.0, 250.0);
  final harmonics = _num(dsp['bassHarmonics'], 0.0).clamp(0.0, 1.0);
  final subBass = _num(dsp['subBass'], 0.0).clamp(0.0, 1.0);
  if (bass > 0.001) {
    final boost = 4 + 8 * bass;
    // Headroom first so the boost never clips into the rest of the chain.
    filters.add('volume=${_db(-(boost * 0.55))}dB');
    filters.add('lowshelf=f=${bassFrequency.toStringAsFixed(1)}:g=${_db(boost / 2)}');
    filters.add('bass=g=${_db(boost / 2)}:f=${bassFrequency.toStringAsFixed(1)}:width_type=q:width=0.8');
    // Presence rises with the bass so vocals stay on top of it, and the mud
    // band is pulled down instead of being buried.
    filters.add(_eq(3200, 1.5 + 2.5 * bass, q: 1.1));
    filters.add(_eq(260, -(1.5 + 3.5 * bass), q: 1.2));
  }
  if (subBass > 0.001) {
    filters.add('lowshelf=f=45:g=${_db(subBass * 8)}');
  }
  if (harmonics > 0.001) {
    filters.add(
        'aexciter=level_in=1:level_out=1:amount=${harmonics.toStringAsFixed(2)}:freq=1000:ceil=12000');
  }

  // -- clarity ------------------------------------------------------------
  final clarity = _num(dsp['clarity'], 0.0).clamp(0.0, 1.0);
  if (clarity > 0.001) {
    filters.add('treble=g=${_db(clarity * 5)}:f=3000:width_type=q:width=1');
  }

  // -- karaoke (vocal removal) --------------------------------------------
  if (_flag(dsp['karaoke'])) {
    final amount = _num(dsp['karaokeAmount'], 0.8).clamp(0.0, 1.0);
    filters.add(
        'pan=stereo|c0=c0-${amount.toStringAsFixed(2)}*c1|c1=c1-${amount.toStringAsFixed(2)}*c0');
    filters.add('volume=${_db(1 + amount * 0.3)}dB');
  }

  // -- 8D rotation --------------------------------------------------------
  if (_flag(dsp['spatial'])) {
    final speed = _num(dsp['orbitSpeed'], 1.0).clamp(0.25, 3.0);
    final depth = _num(dsp['orbitDepth'], 0.6).clamp(0.0, 1.0);
    filters.add(
        'apulsator=hz=${speed.toStringAsFixed(2)}:mode=sine:amount=${depth.toStringAsFixed(2)}:width=1');
  }

  // -- crossfeed (headphones) ---------------------------------------------
  final crossfeed = _num(dsp['crossfeed'], 0.0).clamp(0.0, 1.0);
  if (crossfeed > 0.001) {
    filters.add('crossfeed=strength=${crossfeed.toStringAsFixed(2)}:range=0.5:level_in=1:level_out=1');
  }

  // -- noise tools --------------------------------------------------------
  final denoise = _num(dsp['denoise'], 0.0).clamp(0.0, 1.0);
  if (denoise > 0.001) {
    filters.add('afftdn=nr=${(denoise * 30).toStringAsFixed(1)}:nf=-30');
  }
  final gate = _num(dsp['noiseGate'], 0.0).clamp(0.0, 1.0);
  if (gate > 0.001) {
    filters.add(
        'agate=threshold=${(-60 + gate * 40).toStringAsFixed(1)}dB:ratio=2:attack=20:release=250');
  }

  // -- loudness -----------------------------------------------------------
  if (_flag(dsp['nightMode'])) {
    filters.add('acompressor=threshold=0.125:ratio=4:attack=20:release=250:makeup=2');
  }

  // -- skip silence -------------------------------------------------------
  if (_flag(dsp['skipSilence'])) {
    filters.add('silenceremove=stop_periods=-1:stop_duration=0.4:stop_threshold=-40dB');
  }

  // -- safety limiter (always last) ---------------------------------------
  if (filters.isNotEmpty) {
    filters.add('alimiter=limit=0.95:level=false:attack=5:release=50');
  }
  return filters;
}

/// The complete `af` value for mpv, or null when nothing is active.
String? buildAudioFilterChain(Map<String, dynamic> dsp) {
  final segments = audioFilterSegments(dsp);
  if (segments.isEmpty) return null;
  return 'lavfi=[${segments.join(',')}]';
}
