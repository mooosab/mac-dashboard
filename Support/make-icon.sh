#!/bin/bash
# Erzeugt Support/AppIcon.icns aus Support/make-icon.swift.
# Nur nötig, wenn das Icon-Design geändert wurde – die fertige .icns liegt im Repo.
# Aufruf:  ./Support/make-icon.sh
set -euo pipefail
cd "$(dirname "$0")"

TMP="$(mktemp -d)"
ICONSET="$TMP/AppIcon.iconset"
mkdir -p "$ICONSET"

swift make-icon.swift "$TMP/icon-1024.png"

# macOS braucht jede Größe einmal normal und einmal doppelt (@2x, für Retina).
for size in 16 32 128 256 512; do
    sips -z $size $size "$TMP/icon-1024.png" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
    double=$((size * 2))
    sips -z $double $double "$TMP/icon-1024.png" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done

iconutil -c icns "$ICONSET" -o AppIcon.icns
rm -rf "$TMP"
echo "✓ Support/AppIcon.icns erstellt"
