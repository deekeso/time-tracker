#!/usr/bin/env bash
# Build a release APK and copy it to ./build-output/.
set -euo pipefail

cd "$(dirname "$0")/.."

echo "▸ flutter clean"
flutter clean >/dev/null

echo "▸ flutter pub get"
flutter pub get >/dev/null

echo "▸ build_runner (drift codegen)"
dart run build_runner build --delete-conflicting-outputs

echo "▸ flutter build apk --release"
flutter build apk --release

mkdir -p build-output
cp build/app/outputs/flutter-apk/app-release.apk build-output/time_tracker.apk
echo "✓ APK ready: build-output/time_tracker.apk"
