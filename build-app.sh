#!/bin/bash
# Packages the SwiftPM executable into a minimal macOS .app bundle so that
# MenuBarExtra and UserNotifications work (both require a real bundle, not a
# bare `swift run` binary). Ad-hoc code-signs so the notification center and
# Keychain access behave. No Xcode required.
set -euo pipefail

cd "$(dirname "$0")"

APP_NAME="VPSMonitor"
BUNDLE_ID="com.vpsmonitor.app"
# Debug config: the SwiftUI macro plugin (@State etc.) resolves reliably under
# CommandLineTools in debug but fails to load in release. Fine for a local app;
# switch to release once building with full Xcode.
CONFIG="debug"
BUILD_DIR=".build/${CONFIG}"
APP_DIR="build/${APP_NAME}.app"

echo "▶ Building (${CONFIG})…"
swift build -c "${CONFIG}"

echo "▶ Assembling ${APP_DIR}…"
rm -rf "${APP_DIR}"
mkdir -p "${APP_DIR}/Contents/MacOS"
mkdir -p "${APP_DIR}/Contents/Resources"

cp "${BUILD_DIR}/${APP_NAME}App" "${APP_DIR}/Contents/MacOS/${APP_NAME}"

if [ ! -f "dmg-assets/AppIcon.icns" ] && [ -f "dmg-assets/make-icon.sh" ]; then
    echo "▶ Generating app icon (first build)…"
    (cd dmg-assets && ./make-icon.sh)
fi
if [ -f "dmg-assets/AppIcon.icns" ]; then
    cp "dmg-assets/AppIcon.icns" "${APP_DIR}/Contents/Resources/AppIcon.icns"
fi

cat > "${APP_DIR}/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key><string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key><string>${BUNDLE_ID}</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundleExecutable</key><string>${APP_NAME}</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <!-- Menu-bar-only agent: no Dock icon, no main window on launch. -->
    <key>LSUIElement</key><true/>
    <key>NSHumanReadableCopyright</key><string>© 2026</string>
</dict>
</plist>
PLIST

echo "▶ Ad-hoc code-signing…"
codesign --force --deep --sign - "${APP_DIR}"

echo "✅ Built ${APP_DIR}"
echo "   Launch:  open \"${APP_DIR}\""
