# LiquidCrosshair

A lightweight macOS screen overlay crosshair with a translucent settings panel. Built with SwiftUI and AppKit and no external dependencies.

## Build

```sh
swift build -c release
```

## Run

```sh
.build/release/LiquidCrosshair
```

The settings panel lets you choose a reticle style, color, size, thickness, center gap, opacity, and outline. The overlay is click-through and appears on all Spaces, including fullscreen spaces.

## App bundle

A release app bundle can be assembled by copying `.build/release/LiquidCrosshair` to `LiquidCrosshair.app/Contents/MacOS/LiquidCrosshair` and adding an `Info.plist` with a minimum system version of macOS 13.
