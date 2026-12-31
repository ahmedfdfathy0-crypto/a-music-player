# FOOBAR Decoder / Format Inventory

Status: SOURCE_AUDIT (not device-tested)
Date: 2026-12-31

## Android

- Playback engine: Media3 ExoPlayer (`androidx.media3.exoplayer.ExoPlayer`).
- Renderer factory: `DefaultRenderersFactory` with `EXTENSION_RENDERER_MODE_OFF`.
- Audio sink: `DefaultAudioSink` with custom `AMusicDspProcessor` + `SilenceSkippingAudioProcessor`.
- No FFmpeg extension/decoder usage found in Kotlin source (`rg "FFmpeg|Ffmpeg" android/app/src` => no matches in source; FFmpeg name appears only in docs/UI strings on desktop filter mapping).
- Actual codec/container support is primarily determined by device platform codecs + Media3.

| Format | Container/codec (typical) | A Music Android path | Evidence | Status |
|---|---|---|---|---|
| MP3 | MPEG audio | Media3/platform decoder | ExoPlayer default renderers | EXPECTED_SUPPORTED (device-dependent) |
| AAC/M4A | MP4/AAC | Media3/platform decoder | ExoPlayer default renderers | EXPECTED_SUPPORTED |
| FLAC | FLAC | Media3/platform decoder | ExoPlayer + ReplayGainReader FLAC comment parsing | EXPECTED_SUPPORTED |
| WAV | WAV/PCM | Media3/platform decoder | ExoPlayer | EXPECTED_SUPPORTED |
| OGG Vorbis | OGG/Vorbis | Media3/platform decoder | ExoPlayer | EXPECTED_SUPPORTED |
| Opus | OGG/Opus | Media3/platform decoder (device/API dependent) | ExoPlayer | DEVICE_DEPENDENT |
| ALAC | MP4/ALAC | platform/Media3 dependent | no special handling | DEVICE_DEPENDENT |
| WMA | ASF/WMA | device dependent | no extension | DEVICE_DEPENDENT / MAYBE_UNSUPPORTED |
| APE | APE | not evidenced | no extension | LIKELY_UNSUPPORTED |
| MIDI | MIDI | not evidenced | no extension | NOT_SUPPORTED |
| DSD/DSF | DSD | not evidenced | no extension | NOT_SUPPORTED |

## ReplayGain metadata parsing

- MP3: ID3v2 TXXX frames (REPLAYGAIN_*).
- FLAC: Vorbis comments (type 4 metadata block).
- Other containers: returns null (normal playback level).

Evidence: `android/app/src/main/kotlin/com/a/musicplayer/ReplayGainReader.kt`.

## Desktop

- Engine: `media_kit` / mpv backend (`lib/desktop/desktop_player.dart`).
- Filters: FFmpeg/lavfi filter names used for DSP mapping (`desktop_audio_filters.dart`) via mpv `af` filter chain.
- Format support depends on bundled mpv/FFmpeg build used by media_kit libs.

## Gaps

- No in-app "supported formats" diagnostics screen.
- No file integrity verifier/scanner.
- No FFmpeg extension integration on Android.
- No user-visible codec/decoder info beyond engine state fields.

## Recommendation

- Do not add FFmpeg/native decoder deps without license/ABI/size/security review.
- Add read-only diagnostics (source format, sample rate, channels, output rate) using existing state fields (SAFE_TO_IMPLEMENT).
- Treat format support as device/backend dependent unless tested.