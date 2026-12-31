# 24 — Performance (Proposed)

## Baseline status
No runtime performance measurements were taken in this mission. (`TEST_NOT_EXECUTED`, `DEVICE_NOT_EXECUTED`). Do not invent benchmarks.

## Budgets / targets (proposed, to be measured)
| Metric | Target | Measurement phase |
|---|---|---|
| Cold startup delta vs V3.3.5 baseline | no meaningful regression (define threshold after baseline) | W-18 |
| Policy evaluation | < 5ms typical on-device | W-18 |
| Greeting composition | < 5ms typical | W-18 |
| Welcome render after home ready | non-blocking, first frame stable | W-18 |
| TTS init | lazy, bounded timeout (e.g. 1500-3000ms) | W-11/W-18 |
| TTS cancel | immediate/best effort < 250ms | W-11/W-18 |
| Memory delta | no leak; bounded small objects | W-18 |
| Jank | no sustained frame drops from welcome animation | W-18 |

## Rules
- No sync TTS init/voice enumeration on UI thread.
- No network/LLM/memory DB scan in startup path.
- No blocking I/O on UI thread.
- Dispose animation controllers/listeners/timers.
- Avoid per-frame string allocations.
- No duplicate policy evaluations per rebuild.

## Low-end validation matrix (future)
| Device class | Android | Locale | TTS engine | Notes |
|---|---|---|---|---|
| Low-end (2-4GB) | 10-12 | ar/en | default/no Arabic | startup/jank |
| Mid-range | 13-14 | ar/en | Google/system | normal |
| Modern | 14+ | mixed | available | bidi/TTS |

`DEVICE_NOT_EXECUTED`.
