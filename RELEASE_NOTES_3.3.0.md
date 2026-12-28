# A Music Player 3.3.0 — Audio Engine

## Audio Engine upgrade (Android)

- Unified output-rate modes: Native / 48 kHz / 96 kHz polyphase resampling
  replacing the lone 96 kHz switch; an existing 96 kHz choice carries over.
- Engine quality (Eco / Balanced / Studio) sets the resampler length
  (16 / 32 / 64 taps) for battery-vs-quality trade-off.
- Optional true-peak lookahead limiter (~1 ms) that dips the gain before a
  transient peaks, plus a smoothed master gain slider (-12..+6 dB).
- Live engine HUD in Sound Studio: input/output rate, channels, encoding
  and resampler taps of the running pipeline.
- Click-free live tweaks: EQ coefficient changes keep filter state,
  bass/sub/master/crossfade amounts ramp per sample, and the dry/processed
  A/B crossfade widened to ~25 ms.
- The visualizer and haptic bass now work with DSP bypassed (raw PCM),
  the spectrum reads the post-limiter signal, night-mode makeup only
  replaces what compression took, balance can no longer boost a channel
  into clipping, and flush resets every filter state.
- DSP slider drags are coalesced into one channel call at a time, so
  dragging no longer floods the native settings writer.

## الإصدار

- رقم الإصدار: `3.3.0+67`.
- إعدادات الصوت المحفوظة تبقى كما هي بعد التحديث (ترحيل تلقائي).
