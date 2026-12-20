#!/usr/bin/env bash
# Builds the release APKs locally (universal + per ABI).
# Requires Flutter 3.50.x and JDK 21 on the machine.
set -euo pipefail
cd "$(dirname "$0")/.."

flutter pub get
flutter analyze --no-pub
flutter build apk --release
flutter build apk --release --split-per-abi

echo
echo "APKs:"
ls -1 build/app/outputs/flutter-apk/*.apk
