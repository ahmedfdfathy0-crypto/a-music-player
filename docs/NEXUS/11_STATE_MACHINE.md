# 11 — Formal State Machine (W-03, Proposed)

## Purpose
Define deterministic welcome lifecycle. No implementation exists. (`PROPOSED`)

## State diagram
```mermaid
stateDiagram-v2
    [*] --> UNINITIALIZED
    UNINITIALIZED --> LOADING_POLICY: app entry / controller init
    LOADING_POLICY --> EVALUATING_ELIGIBILITY: settings loaded
    LOADING_POLICY --> FAILED_RECOVERABLE: settings load error
    EVALUATING_ELIGIBILITY --> SUPPRESSED: policy says skip
    EVALUATING_ELIGIBILITY --> ELIGIBLE: policy says show
    EVALUATING_ELIGIBILITY --> FAILED_RECOVERABLE: policy error
    ELIGIBLE --> PREPARING_CONTEXT: begin
    PREPARING_CONTEXT --> PREPARING_GREETING: context ready
    PREPARING_CONTEXT --> FALLBACK: context unavailable
    PREPARING_GREETING --> PRESENTING: greeting ready
    PREPARING_GREETING --> FALLBACK: composer error
    FALLBACK --> PRESENTING: neutral fallback ready
    FALLBACK --> FAILED_RECOVERABLE: no fallback possible
    PRESENTING --> SPEECH_PENDING: speech eligible
    PRESENTING --> COMPLETING: no speech / text-only
    SPEECH_PENDING --> SPEAKING: tts started
    SPEECH_PENDING --> COMPLETING: tts unavailable/timeout/disabled
    SPEAKING --> COMPLETING: speech done/cancelled
    PRESENTING --> CANCELLED: user skip / app background / dispose
    SPEECH_PENDING --> CANCELLED: cancel/dispose/background
    SPEAKING --> CANCELLED: cancel/dispose/background
    COMPLETING --> COMPLETED: persistence/cleanup ok
    COMPLETING --> FAILED_RECOVERABLE: persist failed (do not block UI)
    CANCELLED --> DISPOSED
    COMPLETED --> DISPOSED
    SUPPRESSED --> DISPOSED
    FAILED_RECOVERABLE --> DISPOSED
    DISPOSED --> [*]
```

## State definitions
| State | Purpose | Entry | Exit | Side effects | Cancellation/disposal |
|---|---|---|---|---|---|
| UNINITIALIZED | no evaluation started | controller created | load policy | none | dispose ok |
| LOADING_POLICY | read settings/migration state | init | evaluate/fail | async read | cancel -> DISPOSED |
| EVALUATING_ELIGIBILITY | run pure policy | settings ready | eligible/suppressed/fail | none | dispose ok |
| SUPPRESSED | no welcome this session | policy skip | disposed | diagnostic count | n/a |
| ELIGIBLE | show approved | policy show | preparing context | session marker | cancel -> DISPOSED |
| PREPARING_CONTEXT | collect authorized context | eligible | greeting/fallback | local reads only | cancel -> CANCELLED |
| PREPARING_GREETING | compose text/semantics | context ready | presenting/fallback | pure composition | cancel -> CANCELLED |
| PRESENTING | UI visible | greeting/fallback ready | speech pending/completing/cancelled | render/animation | skip/dispose -> CANCELLED |
| SPEECH_PENDING | init/resolve voice | presenting+speech eligible | speaking/completing/cancelled | lazy TTS init | timeout/cancel -> COMPLETING/CANCELLED |
| SPEAKING | TTS active | speech started | completing/cancelled | audio output via coordinator | stop TTS -> CANCELLED/COMPLETING |
| COMPLETING | finalize outcome | done/skip/no speech | completed/failed recoverable | persist completion marker if allowed | idempotent |
| COMPLETED | finished successfully | completion persisted | disposed | release resources | idempotent |
| CANCELLED | user/system cancelled | skip/background/dispose | disposed | stop speech/animation, no unsafe resume | idempotent |
| FALLBACK | recoverable degraded path | context/composer/tts issue | presenting/failed | neutral text fallback | cancel -> CANCELLED |
| FAILED_RECOVERABLE | error contained | any recoverable error | disposed | log non-sensitive category; show no blocking UI | idempotent |
| DISPOSED | resources released | terminal | end | dispose controllers/providers | idempotent |

## Invariants
- Max one active welcome presentation/session.
- Max one active speech request.
- No speech when disabled or app not foregrounded.
- No startup dependency on TTS/memory/network/cloud/LLM.
- No fabricated memory context.
- No automatic playback resume without ownership proof.
- No duplicate first-install migration write.
- No persistence before authorized completion/skip decision per migration rule.
- Cancellation/disposal idempotent.
- Failure never blocks music player.

## Cancellation rules
- User skip: stop animation + stop speech + mark skipped (if policy allows) + dispose.
- Backgrounding: stop speech immediately; presentation may cancel or pause by policy (default cancel for safety).
- Dispose/recreation: cancel active session, no orphan timers/controllers/listeners.
- TTS timeout: fallback to text-only completion; do not hang.

## Failure behavior
Any error => `FAILED_RECOVERABLE` or `FALLBACK` then player continues. No crash, no blocking modal loop, no retry storm.
