# FOOBAR Output Device Research

Status: RESEARCH_FROM_SOURCE
Date: 2026-12-31

## Reference (desktop/Windows)

Foobar shows output devices (Null, Primary Sound Driver, Speakers, WASAPI shared/exclusive, XAudio2), per-device DSP, bit depth.

## A Music Android (verified)

- Output handled by Media3/ExoPlayer `DefaultAudioSink` to Android audio system.
- Audio attributes: USAGE_MEDIA, CONTENT_TYPE_MUSIC.
- `handleAudioBecomingNoisy(true)` enabled.
- Wake mode local enabled.
- No in-app output device selector.
- No WASAPI/ASIO/exclusive mode (Windows concepts).
- `AppSettings.outputDspMemory` field exists (JSON, "Last DSP settings per audio output") but no evidence of route-aware automatic switching in audited path.

## Android-feasible equivalents

| Desktop concept | Android equivalent | Status |
|---|---|---|
| Output device list | AudioManager/AudioDeviceInfo read-only listing | RESEARCH_REQUIRED |
| Current output route | AudioManager route callbacks / device info | RESEARCH_REQUIRED |
| Per-device DSP profile | Profile keyed by route type/device id | PARTIAL (storage field exists) |
| WASAPI exclusive | Not applicable | NOT_APPLICABLE |
| Bit depth selector | Not generally controllable; sink/platform decides | NOT_APPLICABLE/RESEARCH_REQUIRED |
| Buffer ms slider | DefaultLoadControl (limited) | RESEARCH_REQUIRED |

## Recommendation

- Do not claim exclusive/bit-perfect/hardware rate control.
- Consider read-only "Current output" diagnostics (route type) as safe future feature.
- Per-device profile switching needs careful lifecycle testing (no playback reset, no duplicate processors).