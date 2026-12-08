# LiquidCrosshair

LiquidCrosshair is a native macOS screen overlay crosshair with a translucent settings panel. It uses SwiftUI and AppKit and has no external dependencies. It requires macOS 13 or later and Xcode or the Xcode Command Line Tools.

## Run from Terminal

If you have not cloned the project yet, open Terminal and run:

```sh
git clone https://github.com/valiant-tran/LiquidCrosshair.git
cd LiquidCrosshair
swift run -c release --build-system swiftbuild -debug-info-format none --disable-sandbox
```

If the project is already on your Mac, skip the `git clone` command and use `cd` with the path to your existing `LiquidCrosshair` folder, then run `swift run -c release`.

The settings window and crosshair overlay will open. Quit from the settings window or press **Command-Q**.

## Make and install the app

These steps create a standalone `LiquidCrosshair.app` and show you exactly where to find it.

1. In Terminal, go to the project folder. For a fresh clone, run the three commands in the first section. If you already cloned it, run `cd /path/to/LiquidCrosshair`, replacing the path with your project folder's location.
2. Build the app bundle:

   ```sh
   ./build-app.sh
   ```

   Wait for the script to finish. It prints a line beginning with `Created signed app bundle:` followed by the app's full path, then reveals **LiquidCrosshair.app** in Finder automatically. The app is created inside SwiftPM's release build folder.

3. Open that app in Finder:

   ```sh
   open -R "$(swift build -c release --build-system swiftbuild -debug-info-format none --disable-sandbox --show-bin-path)/LiquidCrosshair.app"
   ```

   Finder will show a file named **LiquidCrosshair.app**. That is the app to install. Drag this file onto **Applications** in Finder's sidebar.

4. Open **Applications** in Finder and double-click **LiquidCrosshair** to launch it.

To launch the app without moving it into Applications, run this instead:

```sh
open "$(swift build -c release --show-bin-path)/LiquidCrosshair.app"
```

The build script uses SwiftPM’s standard build engine with sandboxing disabled for this dependency-free package and debug symbols off, copies the executable, icon, and SwiftPM resource bundle, writes the app's `Info.plist`, and applies and verifies an ad-hoc code signature. The app is not Developer ID signed or notarized. If macOS asks you to confirm the first launch, Control-click the app, choose **Open**, then confirm.

If `./build-app.sh` reports an error, the app bundle may not have been created. Read the script output and fix that error before looking for `LiquidCrosshair.app`.

## Controls

Choose a reticle style, color, size, thickness, center gap, opacity, and outline from the settings window. The overlay is click-through and appears across Spaces, including fullscreen Spaces.
