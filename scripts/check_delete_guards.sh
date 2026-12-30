#!/usr/bin/env bash
# Regression guards for the delete-music flow.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MA="$ROOT/android/app/src/main/kotlin/com/a/musicplayer/MainActivity.kt"
fail=0
check() {
  if grep -qE "$2" "$3"; then
    echo "ok:   $1"
  else
    echo "FAIL: $1"
    fail=1
  fi
}

check "delete uses MediaStore createDeleteRequest on API 30+" "createDeleteRequest" "$MA"
check "delete handles RecoverableSecurityException on API 29" "RecoverableSecurityException" "$MA"
check "delete has pending-result cleanup" "clearPendingDelete" "$MA"
check "delete result handles API 30+ system deletion" "Build.VERSION.SDK_INT >= 30" "$MA"
check "flutter delete shows device-removal confirmation" "This removes the file from your device" "$ROOT/lib/player/player_home_state.dart"

if [ "$fail" -ne 0 ]; then
  echo "Delete guards failed." >&2
  exit 1
fi
echo "All delete guards passed."
