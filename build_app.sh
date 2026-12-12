#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "Building Aera (release)..."
swift build -c release -j 2

BIN_PATH=".build/release/Aera"
APP_DIR="$SCRIPT_DIR/build/Aera.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

rm -rf "$APP_DIR" "$SCRIPT_DIR/build/Aera.zip" "$SCRIPT_DIR/build/Aera.dmg"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$BIN_PATH" "$MACOS_DIR/Aera"
chmod +x "$MACOS_DIR/Aera"

mkdir -p "$SCRIPT_DIR/assets"
"$BIN_PATH" --render-icons "$SCRIPT_DIR/assets"
iconutil -c icns "$SCRIPT_DIR/assets/AppIcon.iconset" -o "$SCRIPT_DIR/assets/AppIcon.icns"
rm -rf "$SCRIPT_DIR/assets/AppIcon.iconset"

if [ -f "$SCRIPT_DIR/assets/AppIcon.icns" ]; then
    cp "$SCRIPT_DIR/assets/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns"
fi

cat > "$CONTENTS_DIR/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>Aera</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>io.github.conradzn.aera</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Aera</string>
    <key>CFBundleDisplayName</key>
    <string>Aera</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.6.1</string>
    <key>CFBundleVersion</key>
    <string>14</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

# Ad-hoc code sign with a stable identifier so macOS Accessibility permissions persist across launches
codesign --force --deep --sign - --identifier "io.github.conradzn.aera" "$APP_DIR"

# Create release ZIP (preserves macOS bundle metadata & signature)
ditto -c -k --sequesterRsrc --keepParent "$APP_DIR" "$SCRIPT_DIR/build/Aera.zip"

# Create clean drag-to-Applications DMG
DMG_STAGING="$SCRIPT_DIR/build/dmg_staging"
rm -rf "$DMG_STAGING"
mkdir -p "$DMG_STAGING"
cp -R "$APP_DIR" "$DMG_STAGING/"
ln -s /Applications "$DMG_STAGING/Applications"
hdiutil create -volname "Aera" -srcfolder "$DMG_STAGING" -ov -format UDZO "$SCRIPT_DIR/build/Aera.dmg" >/dev/null
rm -rf "$DMG_STAGING"

echo "Done!"
echo "  App: $APP_DIR"
echo "  DMG: $SCRIPT_DIR/build/Aera.dmg"
echo "  ZIP: $SCRIPT_DIR/build/Aera.zip"
