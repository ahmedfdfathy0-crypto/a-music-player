# FOOBAR Feature Matrix (Reference vs A Music)

Status: AUDIT_FROM_SOURCE
Date: 2026-12-31
Branch: v4-development @ bbd8b6a31fbf2dec79093fa8ec2c8220bb30651a

Legend: VERIFIED=source evidence found; PARTIAL=exists but incomplete vs reference; NOT_IMPLEMENTED=no evidence; NOT_APPLICABLE=desktop/OS-specific; RESEARCH_REQUIRED=needs design/measurement before implementation; BLOCKED=needs authorization/dependency/risk decision.

| # | Reference feature | A Music Android | A Music Desktop | Status | Evidence | Action |
|---|---|---|---|---|---|---|
| 1 | ReplayGain scanner (EBU R128) | No scanner. Reads existing RG tags (ID3v2/FLAC). | No scanner evidence. | PARTIAL (playback metadata read) | `ReplayGainReader.kt`; PlaybackService replayGain apply; UI toggle | RESEARCH_REQUIRED (scanner/analysis) |
| 2 | ReplayGain scanner (Classic) | Not implemented | Not implemented | NOT_IMPLEMENTED | no source | RESEARCH_REQUIRED / likely DEFER |
| 3 | True peak scan | Not implemented | Not implemented | NOT_IMPLEMENTED | no source | RESEARCH_REQUIRED |
| 4 | Album grouping for RG | N/A (no scanner) | N/A | NOT_APPLICABLE (no scanner) | - | defer with scanner |
| 5 | Quiet mode scan/write tags | No tag-writing scan | No | NOT_APPLICABLE/UNSAFE by default | Android scoped storage; no tag writer | DEFER; never silent file mutation |
| 6 | Downsample HD during analysis | N/A (no scanner) | N/A | NOT_APPLICABLE | - | RESEARCH_REQUIRED |
| 7 | Output device list/management | System/Media3 route; no in-app device selector | mpv backend defaults | PARTIAL | PlaybackService uses Media3 default routing | RESEARCH_REQUIRED (Android AudioManager/AudioDeviceInfo safe read-only info) |
| 8 | Per-device DSP profiles | DSP settings global; outputDspMemory field exists in AppSettings | Desktop stores dsp map | PARTIAL | `AppSettings.outputDspMemory` exists; no route-based switching observed | SAFE_TO_IMPLEMENT (careful, profile-by-route key) |
| 9 | Bit depth selection | Not user-exposed; PCM handled by Media3/DSP | mpv-managed | NOT_APPLICABLE / NOT_IMPLEMENTED | no UI/control | RESEARCH_REQUIRED |
| 10 | Buffer length (ms) | Fixed DefaultLoadControl (20s/90s/3s/6s) | mpv default | NOT_IMPLEMENTED (fixed) | `PlaybackService.kt` setBufferDurationsMs(20000,90000,3000,6000) | RESEARCH_REQUIRED (maps to LoadControl, not output ms) |
| 11 | Smooth seeking/pause/volume | Crossfade envelope + sleep fade; no per-event pause/seek fade | mpv default | PARTIAL | crossfadeTick, fadeTick | SAFE_TO_IMPLEMENT (small, careful gain-state machine) - needs design |
| 12 | Fade in/out per event table | Only crossfadeMs + 10s sleep fade | no | PARTIAL | crossfadeMs, FADE_MS=10000 | RESEARCH_REQUIRED (event model) |
| 13 | SoX resampler target rates | outputRate 0/native,1/48k,2/96k; engineQuality | mpv resampling not exposed | PARTIAL | DspConfiguration.outputRate/engineQuality/resample96k | RESEARCH_REQUIRED (native DSP/risk) |
| 14 | Resampler quality (taps/atten) | engineQuality Eco/Balanced/Studio (16/32/64 taps) | not exposed | IMPLEMENTED (basic) | AMusicDspProcessor engineQuality/taps; tests exist | UI/wording can improve; no algorithm change |
| 15 | Bandwidth control | Not exposed | not exposed | NOT_IMPLEMENTED | no field | RESEARCH_REQUIRED (native DSP) |
| 16 | Phase response (linear/intermediate/minimum) | Not exposed | not exposed | NOT_IMPLEMENTED | no field | RESEARCH_REQUIRED (native DSP) |
| 17 | Full bandwidth upsampling | Not exposed | not exposed | NOT_IMPLEMENTED | no field | RESEARCH_REQUIRED |
| 18 | Gapless warning for resampler | No explicit warning | no | NOT_IMPLEMENTED | gapless toggle exists; no resampler warning | SAFE_TO_IMPLEMENT (UI warning only) |
| 19 | Exclude sample rates | Not implemented | not implemented | NOT_IMPLEMENTED | no field | RESEARCH_REQUIRED |
| 20 | DSP Manager (available/add/remove/order) | Fixed DSP chain in native processor; settings toggles | lavfi chain builder fixed order | PARTIAL | AMusicDspProcessor chain; desktop_audio_filters.dart | RESEARCH_REQUIRED (ordering risky) |
| 21 | DSP presets | soundProfiles JSON in AppSettings; UI save/apply/delete | same schema | IMPLEMENTED | AppSettings.soundProfiles, desktop DSP save | NEEDS_TESTS/UX polish |
| 22 | Amplify/preamp | masterGainDb (-12..+6) + eqPreamp | preamp in filters | IMPLEMENTED | DspConfiguration.masterGainDb/eqPreamp | VERIFIED in source |
| 23 | Loudness Compensation DSP (separate) | nightMode (compressor-like) exists; not labeled as loudness compensation DSP | nightMode in lavfi | PARTIAL | nightMode flag | RESEARCH_REQUIRED (naming/behavior) |
| 24 | Advanced Limiter | lookaheadLimiter option + limiter always present | alimiter in lavfi | IMPLEMENTED | DspConfiguration.lookaheadLimiter, limiter code | VERIFIED in source/tests exist |
| 25 | Crossfader | crossfadeMs (auto envelope) | crossfade setting present in schema | PARTIAL | crossfadeTick; no manual crossfader UI | SAFE_TO_IMPLEMENT? (already has crossfade) |
| 26 | Crossfeed | crossfeed 0..1 | crossfeed lavfi filter | IMPLEMENTED | DspConfiguration.crossfeed; desktop_audio_filters | VERIFIED in source |
| 27 | Channel conversion (mono/stereo/upmix/downmix) | bassMono, stereoWidth, upmix71, balance | lavfi pan/stereo tools | PARTIAL | config fields exist | RESEARCH_REQUIRED (more modes) |
| 28 | Skip Silence | SilenceSkippingAudioProcessor + toggle | silenceremove filter | IMPLEMENTED | PlaybackService silenceProcessor; UI toggle | VERIFIED in source |
| 29 | Equalizer | 10-band + preamp | 10-band firequalizer | IMPLEMENTED | DspConfiguration eqEnabled/eqGains/eqPreamp | VERIFIED in source |
| 30 | ReplayGain modes (track/album/off) | replayGain + replayGainAlbum bools | schema present | IMPLEMENTED (basic) | ReplayGainReader + PlaybackService | NEEDS_TESTS |
| 31 | Preamp with/without RG info | masterGainDb/eqPreamp exist; no separate RG-missing preamp | not separate | PARTIAL | no separate fields | SAFE_TO_IMPLEMENT (settings model) |
| 32 | Save/restore playback state | position/queue persistence | desktop session restore | IMPLEMENTED | saveTick/saveQueue/savePosition | VERIFIED in source |
| 33 | Stop after current track / sleep end-of-track | sleep end-at-track-end, album end, after N tracks | sleep timer exists | IMPLEMENTED (sleep variants) | PlaybackService sleep logic | VERIFIED in source |
| 34 | Prevent screensaver/monitor standby | not applicable on Android same way; wake mode local | not audited | PARTIAL | WAKE_MODE_LOCAL set | RESEARCH_REQUIRED |
| 35 | Output device info / bit depth display | not shown | not shown | NOT_IMPLEMENTED | no UI | SAFE_TO_IMPLEMENT (diagnostics/read-only) |
| 36 | Decoder/format inventory UI | not shown | not shown | NOT_IMPLEMENTED | no UI | SAFE_TO_IMPLEMENT (static/diagnostics) |
| 37 | File integrity verification | missing-track handling exists; no scanner | no scanner | PARTIAL | missing file/restore handling | RESEARCH_REQUIRED |
| 38 | Android audio focus / route change | audio focus + becoming noisy handled | desktop N/A | IMPLEMENTED | setAudioAttributes + handleAudioBecomingNoisy | VERIFIED in source |
| 39 | Gapless | gapless setting + ExoPlayer; pauseAtEndOfMediaItems=false | mpv gapless default | IMPLEMENTED | gapless pref, ExoPlayer config | VERIFIED in source |
| 40 | Playback speed/pitch | speed + lockPitch | speed/pitch in desktop player | IMPLEMENTED | setPlaybackParameters | VERIFIED in source |

## Summary counts (conservative)

- Already implemented/verified in source: 14
- Partially implemented: 14
- Not implemented / research required: 10
- Not applicable / desktop-specific: 2
- Blocked (needs authorization/native change): 0 in this audit pass (native DSP/rate/phase controls would require authorization)

No item above is marked device-verified.