#!/bin/bash
# One-shot installer: builds (if the Swift toolchain is present), copies the app
# into /Applications, strips the Gatekeeper quarantine flag, and launches it.
# Run this on the target Mac. Apple Silicon only (the binary is arm64).
set -euo pipefail
cd "$(dirname "$0")"

APP_SRC="build/VPSMonitor.app"
APP_DEST="/Applications/VPSMonitor.app"

# Rebuild if we can; otherwise fall back to a pre-built app in build/.
if command -v swift >/dev/null 2>&1 && [ -f build-app.sh ]; then
    echo "▶ Building…"
    ./build-app.sh
fi

if [ ! -d "$APP_SRC" ]; then
    echo "❌ $APP_SRC introuvable. Construis d'abord (./build-app.sh) ou copie le .app dans build/."
    exit 1
fi

echo "▶ Installing to $APP_DEST…"
pkill -f VPSMonitor 2>/dev/null || true
rm -rf "$APP_DEST"
cp -R "$APP_SRC" "$APP_DEST"

# Remove the quarantine attribute so Gatekeeper doesn't block an ad-hoc-signed
# app that wasn't downloaded from a notarized source.
xattr -cr "$APP_DEST" 2>/dev/null || true

echo "▶ Launching…"
open "$APP_DEST"
echo "✅ Installé : $APP_DEST"
echo "   Active « Lancer au démarrage » dans Réglages pour le lancement auto."
