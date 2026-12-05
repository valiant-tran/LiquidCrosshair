# LiquidCrosshair

LiquidCrosshair is a native macOS screen overlay crosshair with a translucent settings panel. It uses SwiftUI and AppKit and has no external dependencies. macOS 13 or later is required.

## Clone, build, and run

Install Xcode or the Xcode Command Line Tools, then run these commands in Terminal:

```sh
git clone https://github.com/valiant-tran/LiquidCrosshair.git
cd LiquidCrosshair
swift run -c release
```

The settings panel opens with the click-through crosshair overlay. Quit from the settings panel or press **Command-Q**.

## Create a standalone app

From the repository directory, run:

```sh
./build-app.sh
open "$(swift build -c release --show-bin-path)/LiquidCrosshair.app"
```

The script builds the release executable, finds and copies SwiftPM's resource bundle into `Contents/Resources`, adds the app icon and an `Info.plist`, then applies and verifies an ad-hoc code signature. It supports SwiftPM resource bundle directory names ending in `.bundle` or `.resources`. The resulting app is created inside the release build directory and can be moved to Applications in Finder.

The signature is ad-hoc rather than Developer ID notarized, so macOS may still show its first-open confirmation. If so, Control-click the app in Finder and choose **Open**.

## Controls

Choose a reticle style, color, size, thickness, center gap, opacity, and outline from the settings panel. The overlay is click-through and appears across Spaces, including fullscreen Spaces.
