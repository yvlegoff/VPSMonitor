#!/bin/bash
# Builds a polished drag-and-drop .dmg: custom background, hidden toolbar,
# icons pre-positioned — the standard macOS "drag app into Applications" feel.
set -euo pipefail
cd "$(dirname "$0")"

APP="build/VPSMonitor.app"
# Staging volume gets its own name so it never collides with an already-open
# copy of the final VPSMonitor.dmg (that collision is what leaves stray,
# hard-to-eject mounts behind).
VOL="VPSMonitor-build"
DMG_FINAL="VPSMonitor.dmg"
STAGING_DMG="build/vpsmonitor-staging.dmg"
MOUNT_POINT="/Volumes/$VOL"

# Clean up any stale mount from a previous interrupted run before we start.
if [ -d "$MOUNT_POINT" ]; then
    hdiutil detach "$MOUNT_POINT" -force -quiet 2>/dev/null || true
fi
BG_SRC="dmg-assets/background.png"
WINDOW_W=660
WINDOW_H=420

if command -v swift >/dev/null 2>&1 && [ -f build-app.sh ]; then
    echo "▶ Building app…"
    ./build-app.sh
fi
[ -d "$APP" ] || { echo "❌ $APP introuvable."; exit 1; }

if [ ! -f "$BG_SRC" ]; then
    echo "▶ Rendering DMG background…"
    (cd dmg-assets && swift make-background.swift background.png)
fi

echo "▶ Staging…"
rm -rf build/dmg-root "$STAGING_DMG" "$DMG_FINAL"
mkdir -p build/dmg-root/.background
cp -R "$APP" build/dmg-root/
xattr -cr "build/dmg-root/VPSMonitor.app" 2>/dev/null || true
cp "$BG_SRC" build/dmg-root/.background/background.png
ln -s /Applications build/dmg-root/Applications

echo "▶ Creating writable DMG…"
hdiutil create -volname "$VOL" -srcfolder build/dmg-root -ov -fs HFS+ -format UDRW "$STAGING_DMG" >/dev/null

echo "▶ Mounting…"
hdiutil attach "$STAGING_DMG" -mountpoint "$MOUNT_POINT" -nobrowse -quiet
# Detach by device node, not by path: `diskutil rename` below changes the
# mount path (e.g. to "VPSMonitor 1" if another volume already claims the
# plain name), and a path-based detach would then silently target nothing.
DEVICE=$(hdiutil info | awk -v mp="$MOUNT_POINT" '
    /^\/dev\/disk/ { dev=$1 }
    $0 ~ mp { print dev; exit }
')

echo "▶ Styling Finder window…"
osascript <<OSA
tell application "Finder"
    tell disk "$VOL"
        open
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set the bounds of container window to {200, 200, 200 + $WINDOW_W, 200 + $WINDOW_H}
        set viewOptions to the icon view options of container window
        set arrangement of viewOptions to not arranged
        set icon size of viewOptions to 96
        set background picture of viewOptions to file ".background:background.png"
        set position of item "VPSMonitor.app" of container window to {165, 210}
        set position of item "Applications" of container window to {495, 210}
        update without registering applications
        delay 1
        close
    end tell
end tell
OSA

echo "▶ Finalizing…"
chmod -Rf go-w "$MOUNT_POINT" 2>/dev/null || true
# Cosmetic: rename the volume back to "VPSMonitor" for the shipped DMG (our
# staging name was deliberately different to avoid collisions). Best-effort —
# if something's still holding it, the window title just falls back to the
# staging name, which is harmless.
diskutil rename "$DEVICE" "VPSMonitor" >/dev/null 2>&1 || true
sync
hdiutil detach "$DEVICE" -quiet 2>/dev/null || hdiutil detach "$DEVICE" -force -quiet
hdiutil convert "$STAGING_DMG" -format UDZO -o "$DMG_FINAL" -ov >/dev/null
rm -rf build/dmg-root "$STAGING_DMG"

echo "✅ Créé : $DMG_FINAL"
