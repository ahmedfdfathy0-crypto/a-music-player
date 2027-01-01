# SENTINEL Runtime Test Plan — Auto-Next Silent Playback (SENTINEL-PLAYBACK-001)

Status: PLAN READY / DEVICE EXECUTION NOT PERFORMED

## Goal
Capture native transition diagnostics for the reported defect:
- track ends naturally
- next track selected
- UI may show Play or desynced state
- audible output missing until seek/restart

## Preconditions
- Install a debug/dev build from the exact commit under test (record SHA).
- Use local test audio files (no private files required in report).
- Device volume up, no Bluetooth route changes during test unless intentionally tested.
- Open app Debug > Diagnostics.

## Procedure (primary capture)
1. Open Diagnostics, tap Clear, confirm empty timeline.
2. Return to player and start a known local track (Track A).
3. Let Track A play to natural end (do NOT touch controls near transition).
4. When Auto-Next selects Track B, observe:
   - is audio audible? (yes/no)
   - Play/Pause icon state
   - notification state (if visible)
5. If silent: DO NOT seek/toggle repeatedly. Wait ~5 seconds.
6. Open Diagnostics and Copy report (sanitized). Save as "capture-1-auto-next-silent" (or "capture-1-pass").
7. Only after capture 1: perform one controlled action:
   - press Play once (if showing Play) and wait 3s, capture report "capture-2-play"; OR
   - seek to 0 once and wait 3s, capture report "capture-2-seek".
8. Repeat with crossfade disabled and enabled (separate captures).

## What to inspect in report
For the `media_item_transition` (reason=auto) window:
- `playWhenReady` (expected true for auto-next continue)
- `playbackState` (2=buffering,3=ready,4=ended)
- `isPlaying` (true when actually playing)
- `suppressionReason` (0 expected)
- `volume` (expected 1.0 unless sleep fade active)
- `transitionGain` (expected 1.0 after fix; suspicious if 0.0)
- queueIndex/queueLength/hasMedia
- any `player_error`

## Hypothesis mapping
- H01 gain/crossfade: transitionGain near 0 or drops after transition while playWhenReady true/ready.
- H02 intent cancelled: playWhenReady becomes false around transition (reason user_request/end_of_media_item/audio_focus_loss).
- H03 suppression: suppressionReason != 0 while ready+playWhenReady true.
- H04 UI/native desync: native shows playing/ready+playWhenReady true but UI showed Play (needs screenshot/note).
- H05 renderer/output: native state looks healthy (ready+playWhenReady+isPlaying true, volume/gain 1) but no audible output — requires device observation; diagnostics cannot prove.

## Evidence required before any playback fix
- CI green for tested commit.
- At least one real-device capture showing the failure window.
- A source-level mechanism consistent with the capture.
