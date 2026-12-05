// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LiquidCrosshair",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "LiquidCrosshair", targets: ["LiquidCrosshair"])],
    targets: [.executableTarget(name: "LiquidCrosshair", resources: [.copy("Resources/AppIcon.icns")])]
)
