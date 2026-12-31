# FOOBAR Audio Architecture Audit (A Music V4)

Status: AUDIT_VERIFIED_FROM_SOURCE (not device-verified)
Branch: v4-development
Audit commit (source): bbd8b6a31fbf2dec79093fa8ec2c8220bb30651a
Date: 2026-12-31

## Scope

This audit maps the existing A Music audio/playback architecture against the
user-supplied foobar2000 desktop reference capabilities. It is evidence-backed
from repository source and existing CI. It does not claim physical-device audio
validation.

## 1. Actual Android Playback Architecture (verified)

### Ownership / flow

Flutter UI (`lib/player/player_home_state.dart`, `lib/main.dart`)
  -> MethodChannel/EventChannel (`lib/app/platform_channels.dart`, `com.a.musicplayer/player` etc.)
  -> `android/app/src/main/kotlin/com/a/musicplayer/MainActivity.kt` (channel bridge)
  -> `android/app/src/main/kotlin/com/a/musicplayer/PlaybackService.kt` (MediaLibraryService)
  -> `ExoPlayer` (Media3) + `DefaultRenderersFactory` (extension renderer OFF)
  -> `DefaultAudioSink` with custom processors chain:
       - `AMusicDspProcessor` (BaseAudioProcessor, PCM)
       - `SilenceSkippingAudioProcessor` (Media3)
  -> Android audio output (AudioTrack via Media3 sink)

Evidence:
- `PlaybackService.kt`: `class PlaybackService : MediaLibraryService()`, owns `lateinit var player: ExoPlayer`, `dspProcessor = AMusicDspProcessor()`, `silenceProcessor = SilenceSkippingAudioProcessor()`.
- `PlaybackService.kt` builds player with `DefaultRenderersFactory(...).buildAudioSink(...) = DefaultAudioSink.Builder(context).setAudioProcessors(arrayOf(dspProcessor, silenceProcessor))...`
- `PlaybackService.kt` sets `DefaultLoadControl.Builder().setBufferDurationsMs(20_000, 90_000, 3_000, 6_000)`.
- `PlaybackService.kt` sets audio attributes USAGE_MEDIA / CONTENT_TYPE_MUSIC, handleAudioBecomingNoisy(true), wake mode local.
- `MainActivity.kt` binds/starts PlaybackService actions and bridges method calls (setDsp, setPlayback, etc.).

### Single authoritative components (verified)

- Single player: one `ExoPlayer` instance in `PlaybackService`.
- Single queue: ExoPlayer media items/playlist (service-owned).
- Single MediaSession: `MediaLibrarySession` in `PlaybackService`.
- Single DSP processor instance: `AMusicDspProcessor` owned by service.
- Single ReplayGain reader: `ReplayGainReader.kt`.
- No second playback engine/queue/MediaSession found.

## 2. Existing DSP / Audio Processing (verified)

### Native DSP processor
File: `android/app/src/main/kotlin/com/a/musicplayer/AMusicDspProcessor.kt`

`DspConfiguration` (immutable, UI -> audio thread via volatile config) includes:
- processed (bypass/master enable for creative chain), mode (airpods/speaker)
- bass, clarity, spatial (8D orbit), orbitSpeed/orbitDepth/orbitDirection
- eqEnabled, eqGains[10], eqPreamp
- resample96k (legacy), outputRate (0 native,1 48k,2 96k), engineQuality (0 eco/16 taps,1 balanced/32,2 studio/64)
- upmix71
- bassMono, stereoWidth, balance
- karaoke, karaokeAmount
- subBass, noiseGate, denoise
- crossfeed
- nightMode
- bassFrequency, bassHarmonics
- masterGainDb (-12..+6 dB)
- lookaheadLimiter

Processor behavior (from code comments/structure):
- Chain: bass -> rumble guard -> clarity -> 8D orbit -> 10-band EQ -> limiter,
  then optional polyphase resampling and optional stereo-to-7.1 upmix.
- `transitionGain` (volatile, 0..1) applied for crossfade envelope; smoothed.
- `replayGainLinear` applied.
- Master gain + limiter are post-fader (applied even when creative chain bypassed / RG/transition active) to prevent clipping.
- Lookahead limiter option (~1ms delay line) or instant limiter.
- Polyphase resampler (windowed-sinc, rational ratio) with configurable tap count by engineQuality.
- Bypass/crossfade between dry/processed (~25ms smooth A/B).

### DSP tests (existing, source-verified)
Under `android/app/src/test/kotlin/com/a/musicplayer/audio/`:
- DspBypassTest.kt
- DspCumulativeEosIntegrationTest.kt
- DspEndOfStreamTest.kt
- DspEqLfeCharacterizationTest.kt
- DspFinalOutputHeadroomTest.kt
- DspGainStagingRegressionTest.kt
- DspLimiterAndStabilityTest.kt
- DspLimiterEqBassCharacterizationTest.kt
- DspMedia3LifecycleTest.kt
- DspResamplerCorrectnessTest.kt
- DspResamplerExtendedChunkInvarianceTest.kt
- DspResamplerFirTailTest.kt
(Plus harness/support files.) These are Kotlin/JVM tests (run by Gradle/Android test tasks; not run by Flutter `flutter test`).

## 3. Crossfade / Transition / Gain Ownership (verified)

### Crossfade
- Setting: `crossfadeMs` (0..12000), persisted in prefs (`crossfade_ms`), exposed via `setPlayback`.
- Implemented in `PlaybackService.crossfadeTick` Runnable (posted every 100ms when crossfade active):
  - Computes gain envelope from position/duration: fade-in at start (unless suppressed), fade-out near end.
  - Writes `dspProcessor.transitionGain`.
  - Suppresses fade-in for the transitioned-to media item (`suppressFadeInForMediaId`) to avoid muting auto/manual transitions.
- On media item transition: saves queue, applies ReplayGain, refreshes widget, sets `suppressFadeInForMediaId = mediaItem?.mediaId`, resets `dspProcessor.transitionGain = 1f`, restores player volume to 1f unless sleep fade active.
- On manual play: resets `transitionGain = 1f` (guard against stale fade-out).

### Sleep timer fade
- Separate mechanism: `fadeTick` adjusts `player.volume` over last 10s (`FADE_MS = 10_000L`) for timed sleep / end-of-track sleep.
- On expiry, restores volume to 1f and pauses (or handles next-track end-of-track mode).

### Gain writers (risk table)

| Writer | Trigger | Value | Reset/conflict risk |
|---|---|---:|---|
| `PlaybackService.crossfadeTick` | periodic while crossfadeMs>0 | `dspProcessor.transitionGain` 0..1 | Reset to 1 on transition/manual play/disable; suppressed fade-in on new track. Risk: races if multiple transitions rapid (mitigated by mediaId suppression + reset). |
| `PlaybackService` on transition/manual play | media transition / play | `transitionGain=1f`, `player.volume=1f` (if no sleep fade) | Protects against stale fade-out muting new track. |
| `PlaybackService.fadeTick` (sleep) | sleep timer | `player.volume` 0..1 | Separate from DSP transitionGain; restores to 1 on cancel/expiry path. Risk: interaction with crossfade if both active (needs device/integration validation). |
| `AMusicDspProcessor` smoothing | audio thread | internal `transitionNow` smoothed toward `transitionGain` | Internal smoothing avoids clicks. |
| ReplayGain | track change | `replayGainLinear` in DSP | Applied per track; independent from transition gain. |

## 4. ReplayGain (verified)

- `android/app/src/main/kotlin/com/a/musicplayer/ReplayGainReader.kt`: reads ID3v2 TXXX and FLAC Vorbis comments; returns `ReplayGainInfo(gainDb, peak)`. Null on unsupported/missing.
- `PlaybackService`: `replayGainEnabled`, `replayGainAlbum` prefs; applies on media item transition / playback.
- Flutter UI exposes ReplayGain toggle and album mode (`_dsp['replayGain']`, `_dsp['replayGainAlbum']` / playback settings).
- No evidence of EBU R128 loudness scanner, true-peak scanner, or file-tag writing.

## 5. Resampling / Output Rate (verified)

- Native: `DspConfiguration.outputRate` (0 native, 1 48k, 2 96k), legacy `resample96k`.
- `engineQuality` 0/1/2 maps to resampler tap count (16/32/64 per code comment; RESAMPLE_TAPS constant 48 also present - actual behavior is in code: "engineQuality 0 eco (16 taps), 1 balanced (32), 2 studio (64)").
- Polyphase windowed-sinc rational-ratio resampler in `AMusicDspProcessor`.
- Existing tests: DspResamplerCorrectnessTest, DspResamplerExtendedChunkInvarianceTest, DspResamplerFirTailTest.
- UI exposes "96 kHz resampler" / output rate and engine quality (Eco/Balanced/Studio).
- Not exposed: arbitrary target rates list (8k-384k), upsample Nx/downsample 1/Nx modes, bandwidth %, phase response modes, excluded rates, full-bandwidth upsampling toggle, gapless warning toggle (beyond existing behavior).

## 6. Buffering (verified)

- ExoPlayer `DefaultLoadControl.Builder().setBufferDurationsMs(20_000, 90_000, 3_000, 6_000)`.
- No user-configurable buffer setting. No UI for buffer length.
- This is playback buffer (min/max/bufferForPlayback/bufferForPlaybackAfterRebuffer), not OS/hardware output buffer.

## 7. Smooth transitions (verified vs reference)

| Reference event | A Music current state | Evidence |
|---|---|---|
| Pause fade | Not implemented as event fade (pause is immediate; sleep timer has volume fade) | No pause-fade code path found; sleep fade exists |
| Resume fade | Not implemented | no evidence |
| Stop fade | Not implemented (stop/close resets) | service stop/close paths |
| Seek fade | Not implemented | no seek fade code path found |
| Manual track change fade | Crossfade setting applies as envelope (position/duration based), not separate manual-change-only fade duration | crossfadeTick + transitionGain |
| Auto next crossfade | Crossfade envelope applies; transition gain reset/suppression on transition | onMediaItemTransition resets gain |
| Sleep timer fade | Implemented (10s volume fade to pause / end-of-track handling) | fadeTick, FADE_MS=10000 |

## 8. Desktop (Windows/Linux) audio (verified)

- Desktop player: `lib/desktop/desktop_player.dart` using `media_kit`/`media_kit_libs_*` (pubspec) and mpv-backed player.
- Desktop DSP bridge: `lib/desktop/desktop_dsp.dart` (same settings schema, persisted via DesktopSettings).
- Desktop filter mapping: `lib/desktop/desktop_audio_filters.dart` builds mpv/FFmpeg `lavfi` filter chain (stereo width, balance, bass, eq, clarity, karaoke, spatial, crossfeed, denoise, noiseGate, nightMode, skipSilence, limiter).
- Desktop cannot use Android Media3/ExoPlayer/AMusicDspProcessor.
- Windows-specific output backends (WASAPI exclusive, ASIO) not implemented/exposed.

## 9. Decoders / formats (source-observed)

- Android: Media3 ExoPlayer with DefaultRenderersFactory, extension renderer mode OFF. Actual codec support is device/Media3/platform-decoder dependent.
- No FFmpeg extension dependency declared in Gradle (needs Gradle confirmation) and no FFmpegDecoder usage found in Kotlin source.
- `ReplayGainReader` manually parses MP3 ID3v2 and FLAC Vorbis comments.
- Supported-format claims must remain device-dependent.

## 10. Gaps / risks (evidence-backed)

- No user-configurable buffer profile (fixed DefaultLoadControl).
- No per-event pause/seek/manual-track fade settings.
- No EBU R128 scanner / true-peak scanner / loudness analysis UI.
- No per-device DSP profile switching.
- No output device selector UI (Android route changes handled by system/Media3).
- No arbitrary resampler rate/phase/bandwidth controls (would require native DSP changes - NOT authorized).
- Crossfade is position-envelope based (100ms polling) - works but not the same as configurable per-event fade curves/durations.
- Desktop uses mpv filter chain (different engine) - parity is best-effort, not bit-identical.

## 11. Frozen/protected

- No DSP algorithm changes made.
- No playback engine replacement.
- No second player/queue/session.
- No signing/version/appId changes.
- No public release.
