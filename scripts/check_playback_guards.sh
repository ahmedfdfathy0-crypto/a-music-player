#!/usr/bin/env bash
# Regression guards for the background playback engine.
# CI runs this before building: a future change that removes these
# invariants fails the build instead of silently breaking playback.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SERVICE="$ROOT/android/app/src/main/kotlin/com/a/musicplayer/PlaybackService.kt"
MANIFEST="$ROOT/android/app/src/main/AndroidManifest.xml"
fail=0

check() { # label, regex, file
  if grep -qE "$2" "$3"; then
    echo "ok:   $1"
  else
    echo "FAIL: $1"
    fail=1
  fi
}

check "service returns START_STICKY" "return START_STICKY" "$SERVICE"
check "wake mode keeps the CPU awake during playback" "setWakeMode\\(C\\.WAKE_MODE_LOCAL\\)" "$SERVICE"
check "playQueue prepares the player" "player\\.prepare\\(\\)" "$SERVICE"
check "playQueue starts playback" "player\\.play\\(\\)" "$SERVICE"
check "togglePlay handles ENDED" "Player\\.STATE_ENDED" "$SERVICE"
check "togglePlay handles IDLE" "Player\\.STATE_IDLE" "$SERVICE"
# Auto-next must not be blocked by pausing at the end of every media item.
# pauseAtEndOfMediaItems=true pauses after each track (PLAY_WHEN_READY_CHANGE_REASON_END_OF_MEDIA_ITEM),
# which breaks automatic queue advance. Keep it false for normal playback and let ExoPlayer handle transitions.
# (Sleep-timer stop-at-end-of-track may set it conditionally via syncPauseAtEndForSleep.)
if grep -qE 'pauseAtEndOfMediaItems\s*=\s*(!gapless|true)' "$SERVICE"; then
  echo "FAIL: pauseAtEndOfMediaItems must not pause after every track (breaks auto-next)"
  fail=1
else
  echo "ok:   pauseAtEndOfMediaItems does not block auto-next"
fi
check "transition resets transitionGain for audible auto-next" "dspProcessor.transitionGain = 1f" "$SERVICE"
check "crossfade fade-in suppressed for transitioned item" "suppressFadeInForMediaId" "$SERVICE"
check "manifest declares the media playback service" 'foregroundServiceType="mediaPlayback"' "$MANIFEST"
check "manifest keeps the task alive (stopWithTask=false)" 'android:stopWithTask="false"' "$MANIFEST"
check "manifest declares the MediaSessionService action" 'androidx\.media3\.session\.MediaSessionService' "$MANIFEST"
# The Dart side is split over several files now, so search all of lib/.
if grep -rqE "PLAYER_NOT_READY' && attempt < 5" "$ROOT/lib"; then
  echo "ok:   Dart retries a cold playback service"
else
  echo "FAIL: Dart retries a cold playback service"
  fail=1
fi

# onTaskRemoved must keep the session alive: no super call, no stopSelf.
# Comments are stripped first (they explain the rule and mention it by name).
if awk '/override fun onTaskRemoved/{flag=1} flag{print} /^    }/{if(flag)exit}' "$SERVICE" \
  | grep -vE '^[[:space:]]*//' \
  | grep -qE 'super\.onTaskRemoved|stopSelf'; then
  echo "FAIL: onTaskRemoved must not stop the playback session"
  fail=1
else
  echo "ok:   onTaskRemoved keeps the session alive"
fi

if [ "$fail" -ne 0 ]; then
  echo "Playback regression guards failed." >&2
  exit 1
fi
echo "All playback guards passed."
