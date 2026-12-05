# LiquidCrosshair

LiquidCrosshair is a native macOS screen overlay crosshair with a translucent settings panel. It uses SwiftUI and AppKit and has no external dependencies. macOS 13 or later is required.

## Clone, build, and run

Install Xcode or the Xcode Command Line Tools, then run these commands in Terminal:

```sh
git clone https://github.com/valiant-tran/LiquidCrosshair.git
cd LiquidCrosshair
swift build -c release
.build/release/LiquidCrosshair
```

The last command launches the app. Keep Terminal open while it runs; press **Control-C** in Terminal or click **Quit** in the settings window to exit.

## Create a standalone .app bundle

From the repository directory, run:

```sh
swift build -c release
APP="LiquidCrosshair.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/LiquidCrosshair "$APP/Contents/MacOS/LiquidCrosshair"
cp Sources/Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
# Include the SwiftPM resource bundle used by the app at runtime.
cp -R .build/release/LiquidCrosshair_LiquidCrosshair.resources "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<'PLIST'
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
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
PLIST
open "$APP"
```

This creates `LiquidCrosshair.app` in the repository directory. You can move it to Applications in Finder. The bundle is unsigned; if macOS blocks it when opened, Control-click the app in Finder and choose **Open**.

## Controls

Choose a reticle style, color, size, thickness, center gap, opacity, and outline from the settings panel. The overlay is click-through and appears across Spaces, including fullscreen Spaces.
