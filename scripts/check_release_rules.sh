#!/usr/bin/env bash
# Protects the release rules: every published release must ship the
# per-ABI APKs plus the universal one. CI runs this before building.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WF="$ROOT/.github/workflows/build-apk.yml"
fail=0

check() { # label, regex
  if grep -qE "$2" "$WF"; then
    echo "ok:   $1"
  else
    echo "FAIL: $1"
    fail=1
  fi
}

check "builds the universal APK" 'flutter build apk --release$'
check "builds split APKs per ABI" 'flutter build apk --release --split-per-abi'
check "attaches every APK to the release" 'flutter-apk/\*\.apk'
check "publishes on version tags" "tags: \['v\*'\]"

if [ -f "$ROOT/RELEASE_RULES.md" ]; then
  echo "ok:   release rules file present"
else
  echo "FAIL: RELEASE_RULES.md is missing"
  fail=1
fi

if [ "$fail" -ne 0 ]; then
  echo "Release rules were changed. Read RELEASE_RULES.md." >&2
  exit 1
fi
echo "All release rules passed."
