# FOOBAR Resampler Feasibility (A Music)

Status: RESEARCH_FROM_SOURCE
Date: 2026-12-31

## Reference (foobar2000/SoX-style) capabilities

- Target sample rates (8k..384k), upsample 2x/4x/8x, downsample 1/2x/1/4x.
- Quality presets (Very High/High/Medium) with attenuation values.
- Bandwidth control (e.g. 80%).
- Phase response: Linear / Intermediate / Minimum.
- Full bandwidth upsampling.
- Gapless warning.
- Exclude sample rates.

## Current A Music implementation (verified)

Android native DSP (`AMusicDspProcessor.kt`):
- Polyphase windowed-sinc rational-ratio resampler.
- `outputRate`: 0 native, 1 = 48 kHz, 2 = 96 kHz (legacy `resample96k` also supported).
- `engineQuality`: 0 eco (16 taps), 1 balanced (32), 2 studio (64).
- Resampler configured when format/config changes; tests exist:
  - DspResamplerCorrectnessTest
  - DspResamplerExtendedChunkInvarianceTest
  - DspResamplerFirTailTest

Desktop:
- mpv/media_kit backend; no custom resampler controls exposed.

## Feasibility classification

| Capability | Status | Notes |
|---|---|---|
| Fixed output rate selection (48k/96k/native) | ALREADY_IMPLEMENTED | Existing outputRate/resample96k |
| Quality/tap profiles | ALREADY_IMPLEMENTED (basic) | engineQuality 3 levels |
| Arbitrary target rate list (8k..384k) | RESEARCH_REQUIRED / RISKY | Needs DSP config validation, device output support, buffer/latency checks, gapless validation; Android output path may resample again |
| Upsample Nx / downsample 1/Nx modes | RESEARCH_REQUIRED | Can be modeled as targetRate=source*factor but needs robust rate negotiation |
| Bandwidth control | RESEARCH_REQUIRED | Requires filter design parameterization in native DSP (frozen) |
| Phase response modes | RESEARCH_REQUIRED | Requires different filter designs/coefficients; native DSP change + tests |
| Full bandwidth upsampling | RESEARCH_REQUIRED | Filter cutoff behavior; aliasing risk |
| Exclude sample rates | RESEARCH_REQUIRED | Needs rate negotiation policy |
| Gapless warning | SAFE_TO_IMPLEMENT (UI copy only) | No DSP change |

## Risks

- Changing resampler/filter math touches frozen DSP behavior (requires explicit authorization + full DSP test suite + device validation).
- Higher rates increase CPU/battery/memory and may not improve audible quality.
- Android/Media3/device output may resample again; "bit-perfect"/"real 384k output" cannot be claimed.
- Gapless can be affected by resampler reconfiguration at track boundaries.

## Recommendation

- DO NOT implement new resampler DSP modes in this mission.
- Keep existing outputRate/engineQuality behavior.
- Add diagnostics showing engine input/output rate, channels, encoding, taps (already available in state; can be surfaced read-only).
- Any new resampler mode requires separate authorized mission with Kotlin DSP tests, Android device measurements, and gapless regression evidence.