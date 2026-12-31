# 19 — Voice Feasibility (Research-only, No Dependency Change)

## Current state (SOURCE_VERIFIED)
- No TTS package in `pubspec.yaml`.
- No flutter_tts/speech implementation in lib/android.
- No microphone permission declared.

## Provider comparison
| Criterion | Android native TTS via platform channel | Flutter plugin (`flutter_tts`-class, not selected) | Cloud TTS |
|---|---|---|---|
| Dependency addition | none | pub dependency (not authorized) | network/backend/sdk |
| Privacy/offline | local engine dependent, offline possible | local engine dependent | data leaves device; not offline |
| Arabic/English | device/engine dependent | device/engine dependent | provider dependent |
| Voice enumeration/control | Android API direct | plugin abstraction varies | provider API |
| Lifecycle/cancel/timeout | explicit native control | plugin-dependent | request/network complexity |
| Desktop parity | separate implementation needed | plugin varies | possible but conflicts offline-first |
| Startup impact | lazy init possible | lazy init possible | unacceptable for default |
| Cost/risk | low | medium | high (privacy/cost/secrets) |
| Initial recommendation | **Evaluate first** (if native channel acceptable) | Evaluate only if approved | **Not for initial scope** |

## Voice profile model (proposed)
Profiles are product labels mapped to real runtime voices:
- `NEUTRAL`, `CLEAR`, `WARM`, `DEEP`, `CALM`, `ENERGETIC`.
Resolution: exact voice id -> profile-compatible voice -> language-compatible default -> text-only.
Never claim gender/depth if not verified from engine metadata/capability.

## Rules
- Speech OFF by default.
- Text fallback always.
- No init when disabled.
- No auto-download voices.
- No cloud transmission by default.
- No microphone permission.
- No background speech.
- No startup blocking.

## Unknowns (`DEVICE_NOT_EXECUTED` / `BLOCKED`)
- Actual Arabic voice availability/quality on target devices.
- Engine-specific gender metadata reliability.
- Latency of init/speak/cancel on low-end devices.
- Bluetooth/headset routing behavior during TTS.
