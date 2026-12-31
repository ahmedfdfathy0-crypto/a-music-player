# FOOBAR ReplayGain / Loudness Research

Status: SOURCE_AUDIT + RESEARCH
Date: 2026-12-31

## Current A Music state (verified)

- Tag reading: `ReplayGainReader.kt` reads MP3 ID3v2 TXXX and FLAC Vorbis comments.
- Supported values: gain dB (+ optional peak field parsed in model). Album/track selection supported via `replayGainAlbum` toggle.
- Application: `PlaybackService` applies ReplayGain on track transition/playback path (`applyReplayGain` / transition handling).
- UI: ReplayGain toggle and album mode exposed in DSP/playback settings.
- No scanner/analyzer. No file writing. No EBU R128 analysis. No true-peak scan.

## Reference features vs A Music

| Reference | A Music | Status |
|---|---|---|
| EBU R128 scan | Not implemented | RESEARCH_REQUIRED |
| Classic ReplayGain scan | Not implemented | RESEARCH_REQUIRED |
| True peak scan | Not implemented | RESEARCH_REQUIRED |
| Write tags after scan | Not implemented | DEFERRED/UNSAFE_BY_DEFAULT (scoped storage, user consent) |
| Apply gain | Implemented (metadata-based) | VERIFIED_IN_SOURCE |
| Preamp with RG info | masterGainDb/eqPreamp exist but not RG-specific split | PARTIAL |
| Preamp without RG info | Not separate | NOT_IMPLEMENTED |
| Album/track mode | Implemented as toggle | PARTIAL (basic) |

## Risks / constraints

- File scanning is CPU/battery intensive on mobile; must be cancellable and background-safe.
- Tag writing on Android (SAF/scoped storage) is risky and must not modify files silently.
- True peak requires oversampling/analysis; not same as current sample-peak limiter.
- EBU R128 loudness analysis requires careful implementation (K-weighting, gating) and validation.

## Safe next steps (no DSP algorithm change)

- Add separate "Preamp when RG missing" and "Preamp when RG present" settings only after confirming gain staging ownership (RESEARCH_REQUIRED).
- Add read-only diagnostics showing whether RG tag was found/applied (SAFE_TO_IMPLEMENT).
- Do not add scanner/writer in this mission.