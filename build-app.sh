#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"

BIN_DIR="$(swift build -c release --build-system swiftbuild -debug-info-format none --disable-sandbox --show-bin-path)"
swift build -c release --build-system swiftbuild -debug-info-format none --disable-sandbox

EXECUTABLE="$BIN_DIR/LiquidCrosshair"
if [[ ! -x "$EXECUTABLE" ]]; then
    echo "Release executable not found: $EXECUTABLE" >&2
    exit 1
fi

RESOURCE_BUNDLE=""
for candidate in \
    "$BIN_DIR/LiquidCrosshair_LiquidCrosshair.bundle" \
    "$BIN_DIR/LiquidCrosshair_LiquidCrosshair.resources"; do
    if [[ -d "$candidate" ]]; then
        RESOURCE_BUNDLE="$candidate"
        break
    fi
done
if [[ -z "$RESOURCE_BUNDLE" ]]; then
    echo "SwiftPM resource bundle not found in $BIN_DIR" >&2
    exit 1
fi

APP="$BIN_DIR/LiquidCrosshair.app"
CONTENTS="$APP/Contents"
RESOURCES="$CONTENTS/Resources"
rm -rf "$APP"
mkdir -p "$CONTENTS/MacOS" "$RESOURCES"
cp "$EXECUTABLE" "$CONTENTS/MacOS/LiquidCrosshair"
cp "$ROOT_DIR/Sources/Resources/AppIcon.icns" "$RESOURCES/AppIcon.icns"
cp -R "$RESOURCE_BUNDLE" "$RESOURCES/"

cat > "$CONTENTS/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>LiquidCrosshair</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.valianttran.LiquidCrosshair</string>
    <key>CFBundleName</key>
    <string>LiquidCrosshair</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
PLIST

codesign --force --deep --sign - "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"
plutil -lint "$CONTENTS/Info.plist"
echo "Created signed app bundle: $APP"
open -R "$APP"
