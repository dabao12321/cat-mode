#!/usr/bin/env bash
# Builds CatMode.app into ./build. With --install, copies it to ~/Applications and launches it.
#
# Signing: ad-hoc by default. macOS ties the Accessibility grant to the code signature,
# so every ad-hoc rebuild needs re-approval; --install resets the stale grant for you.
# Set CODESIGN_IDENTITY to a real signing identity to keep the grant across rebuilds.
set -euo pipefail

cd "$(dirname "$0")/.."

BUNDLE_ID="dev.catmode.CatMode"
APP="build/CatMode.app"
INSTALL_DIR="$HOME/Applications"
IDENTITY="${CODESIGN_IDENTITY:--}"

swift build -c release
BIN="$(swift build -c release --show-bin-path)/CatMode"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/CatMode"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>${BUNDLE_ID}</string>
    <key>CFBundleName</key><string>Cat Mode</string>
    <key>CFBundleDisplayName</key><string>Cat Mode</string>
    <key>CFBundleExecutable</key><string>CatMode</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>0.1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHumanReadableCopyright</key><string>Keeps cats from typing.</string>
</dict>
</plist>
PLIST

codesign --force --sign "$IDENTITY" --identifier "$BUNDLE_ID" "$APP"
echo "Built $APP"

if [[ "${1:-}" == "--install" ]]; then
    pkill -x CatMode 2>/dev/null || true
    mkdir -p "$INSTALL_DIR"
    rm -rf "$INSTALL_DIR/CatMode.app"
    cp -R "$APP" "$INSTALL_DIR/"
    if [[ "$IDENTITY" == "-" ]]; then
        # The old grant belongs to the previous build's signature and no longer applies.
        tccutil reset Accessibility "$BUNDLE_ID" >/dev/null 2>&1 || true
    fi
    open "$INSTALL_DIR/CatMode.app"
    echo "Installed and launched $INSTALL_DIR/CatMode.app"
fi
