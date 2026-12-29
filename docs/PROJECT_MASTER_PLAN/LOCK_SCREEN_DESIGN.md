# Lock Screen 2.0 Design

## Scope
Defines the in-app lock/now-playing visual modes and the supported Android system lock-screen integration.

## Modes
### A. A Music Original (default, `lockScreenStyle=0`)
- Premium dark A Music identity.
- Balanced artwork, clear metadata, readable progress/timestamps.
- Restrained transitions, no clutter.

### B. iOS Inspired (`lockScreenStyle=1`)
- Original implementation inspired by iOS visual principles (no Apple assets).
- Larger artwork focus, centered metadata, refined spacing/controls.
- Must not claim native iOS system behavior on Android.

## Android Integration Boundary (must be explicit)
| Area | Controlled by | Notes |
|---|---|---|
| In-app Now Playing visuals | A Music (Flutter) | Modes, layout, animations, haptics |
| Media metadata (title/artist/artwork/state) | A Music via Media3/MediaSession | Must remain accurate |
| Play/Pause/Next/Previous/Seek actions | A Music + MediaSession | Exposed to system/notification |
| System lock-screen layout | Android OEM/system UI | App cannot fully customize |
| Media notification behavior | Android + Media3 constraints | Foreground playback requires compliant notification |

## Required Behavior
- Correct metadata/artwork after track changes.
- No duplicate sessions/notifications.
- Background playback remains reliable.
- Mode/haptics/animation preferences persist and restore.
- Reduced motion disables nonessential animation.

## Settings
- `lockScreenStyle`: 0 Original, 1 iOS Inspired.
- `touchHaptics`: on/off.
- `animationMode`: full/reduced/off.
- `lockScreenControls`: supported media control preference (platform-limited).

## Limitations
- OEMs may render lock-screen media differently.
- Full custom OS lock-screen replacement is not supported; do not implement deceptive claims.
