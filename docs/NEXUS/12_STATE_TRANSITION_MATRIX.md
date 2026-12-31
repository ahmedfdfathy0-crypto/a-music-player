# 12 — State Transition Matrix (Proposed)

## Allowed transitions
| From | To | Trigger | Guard | Action |
|---|---|---|---|---|
| UNINITIALIZED | LOADING_POLICY | controller start | enabled feature flag/config present | load settings |
| LOADING_POLICY | EVALUATING_ELIGIBILITY | settings loaded | payload valid or migrated | build input |
| LOADING_POLICY | FAILED_RECOVERABLE | read/parse error | no safe default possible | log category, skip |
| EVALUATING_ELIGIBILITY | SUPPRESSED | policy skip | reason computed | record suppression |
| EVALUATING_ELIGIBILITY | ELIGIBLE | policy show | session not active | mark session active |
| EVALUATING_ELIGIBILITY | FAILED_RECOVERABLE | policy exception | - | skip |
| ELIGIBLE | PREPARING_CONTEXT | begin | session active | collect context |
| PREPARING_CONTEXT | PREPARING_GREETING | context ready | authorized only | compose |
| PREPARING_CONTEXT | FALLBACK | missing context | fallback allowed | neutral context |
| PREPARING_GREETING | PRESENTING | greeting ready | valid result | render |
| PREPARING_GREETING | FALLBACK | composer error | fallback allowed | neutral template |
| FALLBACK | PRESENTING | fallback ready | - | render neutral |
| FALLBACK | FAILED_RECOVERABLE | no fallback | - | skip |
| PRESENTING | SPEECH_PENDING | speech enabled/eligible | provider available/unknown yet | lazy init |
| PRESENTING | COMPLETING | text-only | speech disabled/unavailable/not eligible | finalize |
| PRESENTING | CANCELLED | skip/background/dispose | - | stop anim |
| SPEECH_PENDING | SPEAKING | tts start success | foreground + session valid | speak |
| SPEECH_PENDING | COMPLETING | unavailable/timeout/denied | - | text fallback |
| SPEECH_PENDING | CANCELLED | skip/background/dispose | - | stop init/request |
| SPEAKING | COMPLETING | utterance done | session valid | finalize |
| SPEAKING | CANCELLED | skip/background/dispose/error | - | stop speech |
| COMPLETING | COMPLETED | persist/cleanup ok | - | release |
| COMPLETING | FAILED_RECOVERABLE | persist error | - | do not block player |
| CANCELLED | DISPOSED | cleanup done | idempotent | release |
| COMPLETED | DISPOSED | cleanup done | idempotent | release |
| SUPPRESSED | DISPOSED | cleanup done | - | release |
| FAILED_RECOVERABLE | DISPOSED | cleanup done | idempotent | release |

## Invalid transitions (must be guarded)
| Invalid | Why | Required handling |
|---|---|---|
| SUPPRESSED -> PRESENTING | policy already decided skip | ignore |
| COMPLETED -> PRESENTING (same session) | duplicate welcome | ignore |
| DISPOSED -> any except terminal | dead session | ignore |
| SPEAKING -> SPEAKING second request | duplicate speech | queue reject/stop previous by policy |
| PRESENTING -> PRESENTING | duplicate UI | single active presenter |
| BACKGROUND during SPEAKING -> continue speaking | privacy/lifecycle risk | cancel/stop speech |
| FAILED_RECOVERABLE -> block player | violates product rule | always release to player |

## Required case matrix
| Case | Expected result |
|---|---|
| Fresh install, enabled | ELIGIBLE -> PRESENTING -> COMPLETED (firstInstallCompleted persisted by rule) |
| Existing V3 user with legacy welcome_seen=true | migrated; not treated as fresh install |
| First welcome skipped | CANCELLED/COMPLETED_SKIPPED per rule; no duplicate immediate re-show |
| Duplicate launch same session | SUPPRESSED (ALREADY_SHOWN_SESSION) |
| Widget rebuild during presentation | no new transition; same session continues |
| Activity recreation | no duplicate session; restore or suppress by session marker |
| App backgrounded while presenting/speaking | CANCELLED + speech stopped |
| User disables greeting during presentation | CANCELLED |
| Speech unavailable | FALLBACK/COMPLETING text-only |
| TTS timeout | COMPLETING text-only |
| Existing music playing | no unsafe interruption; default TEXT_ONLY |
| Manual user pause during speech (future duck/pause mode) | never auto-resume |
| Corrupted settings | FAILED_RECOVERABLE/SUPPRESSED safe default; player ok |
| Missing settings | defaults applied |
| Clock backward/timezone change | no crash; cooldown/date logic safe |
| App updated | migration preserves completion state |
| Process terminated mid-welcome | next launch uses persisted safe state only |
