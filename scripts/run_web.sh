#!/usr/bin/env bash
# Run the app in Chrome with web-friendly Drift assets.
set -euo pipefail
cd "$(dirname "$0")/.."

echo "▸ ensuring Drift web assets exist…"
mkdir -p web
# sqlite3.wasm + drift_worker.js are required for Drift on the web.
# drift_flutter ships them; if missing, fetch from CDN.
if [ ! -f web/sqlite3.wasm ]; then
  curl -fsSL -o web/sqlite3.wasm \
    https://github.com/simolus3/sqlite3.dart/releases/latest/download/sqlite3.wasm
fi
if [ ! -f web/drift_worker.js ]; then
  curl -fsSL -o web/drift_worker.js \
    https://github.com/simolus3/drift/releases/latest/download/drift_worker.js
fi

echo "▸ flutter pub get"
flutter pub get >/dev/null

echo "▸ db_sync (idempotent native seed for tooling)"
dart run tool/db_sync.dart || true

echo "▸ flutter run -d chrome"
flutter run -d chrome
