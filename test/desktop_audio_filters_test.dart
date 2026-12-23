import 'package:a_music_player/desktop/desktop_audio_filters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('neutral settings produce no filter chain', () {
    expect(buildAudioFilterChain(const {}), isNull);
    expect(
      buildAudioFilterChain(const {
        'bass': 0.0,
        'eqEnabled': false,
        'stereoWidth': 1.0,
      }),
      isNull,
    );
  });

  test('equalizer bands map to their center frequencies', () {
    final chain = buildAudioFilterChain(const {
      'eqEnabled': true,
      'eqGains': <double>[6, 0, 0, 0, 0, 0, 0, 0, 0, -6],
    })!;
    expect(chain, startsWith('lavfi=['));
    expect(chain, contains('equalizer=f=31.0:t=q:w=1.41:g=6.00'));
    expect(chain, contains('equalizer=f=16000.0:t=q:w=1.41:g=-6.00'));
    expect(chain, isNot(contains('f=62.0')));
  });

  test('custom parametric bands extend the equalizer', () {
    final chain = buildAudioFilterChain(const {
      'eqEnabled': true,
      'eqBands': [
        {'freq': 63, 'q': 2.5, 'gain': 3},
      ],
    })!;
    expect(chain, contains('equalizer=f=63.0:t=q:w=2.50:g=3.00'));
  });

  test('bass adds headroom, shelf, presence, mud cut and a limiter', () {
    final chain =
        buildAudioFilterChain(const {'bass': 1.0, 'bassFrequency': 80.0})!;
    expect(chain, contains('volume=-6.60dB'));
    expect(chain, contains('lowshelf=f=80.0:g=6.00'));
    expect(chain, contains('bass=g=6.00:f=80.0'));
    expect(chain, contains('equalizer=f=3200.0:t=q:w=1.10:g=4.00'));
    expect(chain, contains('equalizer=f=260.0:t=q:w=1.20:g=-5.00'));
    expect(
      chain,
      endsWith('alimiter=limit=0.95:level=false:attack=5:release=50]'),
    );
  });

  test('mono bass inserts a balanced split graph', () {
    final chain = buildAudioFilterChain(const {'bassMono': true})!;
    expect(chain, contains('asplit=2[mb0][mb1]'));
    expect(chain, contains('amix=inputs=2:normalize=0'));
  });

  test('stereo width uses a mid/side matrix', () {
    final mono = buildAudioFilterChain(const {'stereoWidth': 0.0})!;
    expect(
      mono,
      contains('pan=stereo|c0=0.500*c0+0.500*c1|c1=0.500*c0+0.500*c1'),
    );
    final wide = buildAudioFilterChain(const {'stereoWidth': 2.0})!;
    expect(wide, contains('c0=1.500*c0+-0.500*c1'));
  });

  test('karaoke removes the center channel', () {
    final chain = buildAudioFilterChain(
        const {'karaoke': true, 'karaokeAmount': 0.8})!;
    expect(chain, contains('c0=c0-0.80*c1'));
  });
}
