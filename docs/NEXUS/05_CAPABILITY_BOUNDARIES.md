# 05 — Capability Boundaries

## Purpose
Define what NEXUS AWAKENING may and may not do. (`PROPOSED`, owner policy)

## Allowed (when authorized by later phase)
- Read local settings needed for greeting policy/presentation.
- Read local clock/timezone for time-bucket greeting selection.
- Read verified local first-run/welcome state and migration markers.
- Show/dismiss local welcome UI with accessible controls.
- Use local display name only if user enabled it.
- Use system TTS only if user enabled it and capability exists.
- Emit non-sensitive diagnostics (counters/error categories).

## Forbidden (initial and unless separately authorized)
- No microphone/camera/contacts/location/account/notification/message/browser-history access.
- No cloud AI/LLM call, no cloud TTS, no network request in startup/welcome path.
- No playback control beyond approved coordinator contract; no DSP/equalizer/speed/pitch/session mutation.
- No automatic resume after user pause/focus-loss/session change.
- No fabricated memory/context claims.
- No raw personal data in logs.
- No hidden analytics/telemetry service.
- No secrets/API keys in app.
- No blocking player startup.

## Capability matrix
| Capability | Initial v1 (proposed) | Future (separate auth) | Status |
|---|---|---|---|
| Static/text welcome | Yes | enhance | PROPOSED |
| Display name local personalization | Yes (optional) | sync/export? no | PROPOSED |
| Time-of-day greeting | Yes | richer context | PROPOSED |
| System TTS spoken greeting | Optional, off by default | neural/cloud voices | PROPOSED / DEFERRED |
| MAX/JARVIS profile selection | settings/profile metadata only | real assistant behavior | PROPOSED / DEFERRED |
| Memory-grounded greeting | No | only with verified adapter | DEFERRED |
| Conversation/LLM | No | separate subsystem | DEFERRED |
| Playback-aware greeting context | limited to verified safe signal | deeper integration | PROPOSED / BLOCKED on audit |
