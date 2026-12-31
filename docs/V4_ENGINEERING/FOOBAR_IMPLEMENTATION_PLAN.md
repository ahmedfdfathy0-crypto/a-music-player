# FOOBAR Implementation Plan (A Music V4)

Status: AUDIT_PLAN
Date: 2026-12-31

## Phase FOOBAR-01 — Audit (completed in this pass)

- [x] Inspect playback/DSP source (PlaybackService, AMusicDspProcessor, MainActivity, ReplayGainReader).
- [x] Inspect Flutter DSP settings/UI and desktop DSP bridge.
- [x] Inspect existing DSP tests.
- [x] Create architecture audit + feature matrix + research docs.

## Phase FOOBAR-02 — Gap Analysis (completed for audited scope)

- [x] Classify reference features (implemented/partial/research/not applicable).
- [x] Identify safe vs risky items.

## Phase FOOBAR-03 — Safe Implementation (next, selective)

Safe candidates (no DSP algorithm/native dep changes):
1. Read-only Audio Engine Diagnostics panel (show existing engineInputRate/outputRate/channels/encoding/taps, crossfade, gapless, replayGain, skipSilence, buffer policy). Evidence already in state.
2. Surface "outputDspMemory" / per-route profile concept only after route detection is real (defer if not).
3. UI clarity: label existing features accurately (resampler quality = tap count profile; not dB claim).
4. Add tests for settings model fields related to DSP profiles/outputDspMemory/replayGain persistence (pure Dart).

Not safe in this mission:
- New resampler rates/phase/bandwidth (native DSP change).
- Event fade table engine (needs careful state-machine design + transition ownership proof).
- EBU R128/true-peak scanner.
- FFmpeg/native decoder deps.
- Device selector/bit depth control.

## Phase FOOBAR-04 — Advanced Research (docs only)

- True peak scanning: RESEARCH_REQUIRED.
- EBU R128: RESEARCH_REQUIRED.
- SoX/native resampler replacement: RESEARCH_REQUIRED + explicit authorization.
- Crossfeed tuning: already present; tuning would touch DSP.
- Device profiles: RESEARCH_REQUIRED.
- Multichannel output controls: DEVICE_DEPENDENT.
- Integrity verification: RESEARCH_REQUIRED.

## Phase FOOBAR-05 — Integration

- Only after P0/P1 safe features pass tests and CI.
- Keep single player/queue/session/DSP ownership.
- Re-run V4 Verification workflow.

## Priority

P0: protect existing transition/gain behavior (no regressions).
P1: diagnostics/read-only visibility and settings clarity.
P2: per-route profile plumbing (if safe).
P3: research-only items.