# Performance & Quality Plan

## Targets (measurable, device-verified later)
- No visible jank in common flows (library scroll, Now Playing open, track change).
- No ANR/crash in normal playback flows.
- Stable memory during repeated navigation and artwork loading.
- Playback continues correctly in background (within Android rules).

## Focus Areas
| Area | Risk | Mitigation |
|---|---|---|
| Progress updates | whole-screen rebuilds | isolate position/slider state |
| Artwork | decode/memory spikes | cache, appropriate decode size, placeholders |
| Lists | jank on large libraries | lazy builders, stable keys, minimal work per row |
| Animations | GPU/CPU overhead | central tokens, reduced/off modes, no off-screen loops |
| Streams/listeners | leaks | dispose controllers/subscriptions |
| Persistence | excessive writes | debounce/coalesce where appropriate |
| Network | stale/slow responses | timeout, cancel/stale-response guard |

## Low-Resource Device Policy
- Default effects subtle; avoid heavy blur/shader.
- Respect animationMode/reduced motion.
- Test on low-RAM/older Android targets before claiming support.

## Compatibility Checks
- Arabic RTL, English LTR.
- Font scaling 80%–140%.
- Missing artwork/metadata.
- Offline/network failure.

## Evidence Rule
No invented benchmarks. Record device model, Android version, build, and measurement method.
