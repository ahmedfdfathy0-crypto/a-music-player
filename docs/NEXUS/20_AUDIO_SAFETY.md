# 20 — Audio Safety (Proposed Contract)

## Protected core (SOURCE_VERIFIED)
- PlaybackService/Media3 session/service, ExoPlayer audio attributes, noisy/headset handling (`PlaybackService.kt`, manifest).
- DSP processor and DSP channel.
- Player/DSP settings and UI controls.
- Widget/notification/lock-screen/Android Auto surfaces.

## Interaction modes
| Mode | Description | Status |
|---|---|---|
| `TEXT_ONLY` | no TTS audio | **Initial safe default** |
| `NO_INTERRUPT` | TTS may play but must not alter music playback | future, needs validation |
| `DUCK` | temporarily lower music volume/focus duck | **BLOCKED** until audit+device validation |
| `PAUSE` | pause then restore | **BLOCKED** until audit+device validation |

## Hard rules
- No DSP/equalizer/speed/pitch mutation.
- No media-session takeover.
- No playback-service replacement.
- No permanent music/device volume change.
- No automatic resume after user pause.
- No resume after track/session replacement.
- No resume after permanent focus loss.
- No resume after call/interruption ownership change.
- No background speech.
- No speech during active phone call/ringtone (policy: suppress).

## Restoration contract (future DUCK/PAUSE only)
Resume only when all true:
- same playback session token as before speech
- same track/item context (or explicitly allowed)
- player was playing before interruption
- user did not pause/stop/skip manually during speech
- no permanent focus loss
- app still foregrounded/eligible

## Required audits before W-12
- Media3 audio focus request/abandon behavior in `PlaybackService`.
- Audio attributes/stream type used for TTS on Android.
- Bluetooth/headset route switching.
- Notification/widget/control interactions during TTS.
- Cast/Android Auto behavior.

## Status
`SOURCE_PARTIAL` (playback/DSP existence verified; focus/duck contract not fully audited). `DEVICE_NOT_EXECUTED`.
