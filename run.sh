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
cp Support/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

echo "▸ Signiere (ad-hoc)…"
codesign --force --deep -s - "$APP"

echo "▸ Beende laufende Instanz…"
pkill -x "$APP_NAME" 2>/dev/null || true
sleep 0.5

# In den Programme-Ordner kopieren: So findet Spotlight immer die aktuelle Version,
# und "Beim Anmelden starten" zeigt auf einen festen Ort.
INSTALLED="/Applications/$APP"
echo "▸ Installiere nach ${INSTALLED}…"
rm -rf "$INSTALLED"
cp -R "$APP" "$INSTALLED"

echo "▸ Starte…"
# Zusätzliche Argumente an die App durchreichen, z. B.:  ./run.sh --prayer-test
open "$INSTALLED" --args "$@"

echo "✓ Fertig. Starten künftig auch per Spotlight: „Notch Dashboard“"
echo "  Beenden: Rechtsklick auf die Insel → Beenden"
