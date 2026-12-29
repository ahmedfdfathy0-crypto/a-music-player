# Android ABI Distribution

## Planned Targets (not guaranteed until verified)
| Variant | Intended audience | Status |
|---|---|---|
| `arm64-v8a` | Most modern Android devices (primary) | PLANNED |
| `armeabi-v7a` | Older 32-bit ARM devices where supported | PLANNED |
| `x86_64` | Emulators/rare x86_64 devices | PLANNED |
| Universal | Fallback/debug convenience (larger) | PLANNED |

## Verification Before Supporting Any ABI
- Flutter engine support confirmed for target.
- Native libraries/plugins compatible.
- Min Android/API requirements confirmed.
- Build succeeds.
- Install works on representative device/emulator.
- Playback, MediaSession, notification, DSP all function.
- Artifact checksum recorded.

## Naming (future)
- `A-Music-<VERSION>-arm64-v8a.apk`
- `A-Music-<VERSION>-armeabi-v7a.apk`
- `A-Music-<VERSION>-x86_64.apk`
- `A-Music-<VERSION>-universal.apk`

Use the actual project version scheme when authorized.

## Policy
- ARM64 is primary.
- Do not publish unverified variants.
- Do not assume old device == ARM32 without verification.
