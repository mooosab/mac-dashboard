#!/bin/bash
# Baut die App, packt sie in ein .app-Bundle, signiert sie und startet sie neu.
# Aufruf:  ./run.sh
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="NotchDashboard"
APP="$APP_NAME.app"

echo "▸ Baue (Release)…"
swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"

echo "▸ Erstelle ${APP}…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/$APP_NAME" "$APP/Contents/MacOS/$APP_NAME"
cp Support/Info.plist "$APP/Contents/Info.plist"

echo "▸ Signiere (ad-hoc)…"
codesign --force --deep -s - "$APP"

echo "▸ Starte neu…"
pkill -x "$APP_NAME" 2>/dev/null || true
sleep 0.5
# Zusätzliche Argumente an die App durchreichen, z. B.:  ./run.sh --prayer-test
open "$APP" --args "$@"

echo "✓ Fertig. Beenden: Rechtsklick auf die Insel → Beenden"
