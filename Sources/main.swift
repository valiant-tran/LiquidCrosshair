import AppKit
import SwiftUI

@main
enum LiquidCrosshairApp {
    static func main() {
        let application = NSApplication.shared
        application.setActivationPolicy(.regular)
        let delegate = AppDelegate()
        application.delegate = delegate
        withExtendedLifetime(delegate) {
            application.run()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var overlayWindows: [NSWindow] = []
    private var settingsWindow: NSWindow?
    private var workspaceObservers: [NSObjectProtocol] = []
    private let settings = CrosshairSettings()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        if let appIcon = loadAppIcon() {
            NSApp.applicationIconImage = appIcon
        }
        createOverlays()
        observeSpaceChanges()
        createSettings()
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    private func createOverlays() {
        let screens = NSScreen.screens.isEmpty ? [NSScreen.main].compactMap { $0 } : NSScreen.screens
        overlayWindows = screens.map { screen in
            let window = OverlayPanel(
                contentRect: screen.frame,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false,
                screen: screen
            )
            window.isOpaque = false
            window.backgroundColor = .clear
            window.hasShadow = false
            window.ignoresMouseEvents = true
            window.hidesOnDeactivate = false
            window.isFloatingPanel = true
            window.becomesKeyOnlyIfNeeded = true
            window.level = .screenSaver
            window.collectionBehavior = overlayCollectionBehavior
            window.contentView = NSHostingView(rootView: OverlayView(settings: settings))
            window.orderFrontRegardless()
            return window
        }
    }

    private var overlayCollectionBehavior: NSWindow.CollectionBehavior {
        [.canJoinAllSpaces, .canJoinAllApplications, .fullScreenAuxiliary, .ignoresCycle]
    }

    private func observeSpaceChanges() {
        let notificationCenter = NSWorkspace.shared.notificationCenter
        workspaceObservers.append(notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.reassertOverlayVisibility()
        })
        workspaceObservers.append(notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.reassertOverlayVisibility()
        })
    }

    private func reassertOverlayVisibility() {
        // Full-screen apps get their own Space. Reorder the auxiliary overlay
        // after macOS finishes changing Spaces or activating the full-screen app.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self else { return }
            for window in self.overlayWindows {
                window.collectionBehavior = self.overlayCollectionBehavior
                window.level = .screenSaver
                window.orderFrontRegardless()
            }
        }
    }

    private func createSettings() {
        let view = SettingsView(settings: settings)
        let hosting = NSHostingView(rootView: view)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 360, height: 560), styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.title = "LiquidCrosshair"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.backgroundColor = .clear
        window.isReleasedWhenClosed = false
        window.contentView = hosting
        // Keep the standard traffic-light and zoom controls visible when using
        // a full-size content view with a transparent SwiftUI background.
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            window.standardWindowButton(button)?.isHidden = false
        }
        window.center()
        settingsWindow = window
    }

    private func loadAppIcon() -> NSImage? {
        let fileManager = FileManager.default
        let bundleName = "LiquidCrosshair_LiquidCrosshair"
        let roots = [Bundle.main.resourceURL, Bundle.main.bundleURL].compactMap { $0 }
        var iconURLs: [URL] = []
        var hasSwiftPMResourceBundle = false

        for root in roots {
            iconURLs.append(root.appendingPathComponent("AppIcon.icns"))
            iconURLs.append(root.appendingPathComponent("Contents/Resources/AppIcon.icns"))

            for suffix in ["bundle", "resources"] {
                let resourceBundle = root.appendingPathComponent("\(bundleName).\(suffix)")
                guard fileManager.fileExists(atPath: resourceBundle.path) else { continue }
                hasSwiftPMResourceBundle = true
                iconURLs.append(resourceBundle.appendingPathComponent("Contents/Resources/AppIcon.icns"))
                iconURLs.append(resourceBundle.appendingPathComponent("AppIcon.icns"))
            }
        }

        for iconURL in iconURLs where fileManager.fileExists(atPath: iconURL.path) {
            if let image = NSImage(contentsOf: iconURL) { return image }
        }

        // SwiftPM generates Bundle.module for the toolchain's resource bundle
        // format. Check that bundle is present first to avoid its fatalError
        // path when an executable is launched outside a SwiftPM build folder.
        if hasSwiftPMResourceBundle,
           let iconURL = Bundle.module.url(forResource: "AppIcon", withExtension: "icns") {
            return NSImage(contentsOf: iconURL)
        }
        return nil
    }
}

private final class OverlayPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

enum ReticleStyle: String, CaseIterable, Identifiable, Codable {
    case cross = "Cross", dot = "Dot", circle = "Circle", crossDot = "Cross + Dot", chevron = "Chevron"
    var id: String { rawValue }
}

private struct SavedCrosshairSettings: Codable {
    var isVisible: Bool
    var style: ReticleStyle
    var red: Double
    var green: Double
    var blue: Double
    var alpha: Double
    var size: Double
    var thickness: Double
    var gap: Double
    var opacity: Double
    var outline: Bool
}

final class CrosshairSettings: ObservableObject {
    private static let preferenceKey = "crosshairSettings"
    private static let preferences = UserDefaults(suiteName: "com.valianttran.LiquidCrosshair") ?? .standard

    @Published var isVisible: Bool { didSet { save() } }
    @Published var style: ReticleStyle { didSet { save() } }
    @Published var color: Color { didSet { save() } }
    @Published var size: Double { didSet { save() } }
    @Published var thickness: Double { didSet { save() } }
    @Published var gap: Double { didSet { save() } }
    @Published var opacity: Double { didSet { save() } }
    @Published var outline: Bool { didSet { save() } }

    init() {
        let saved = Self.preferences.data(forKey: Self.preferenceKey)
            .flatMap { try? JSONDecoder().decode(SavedCrosshairSettings.self, from: $0) }

        isVisible = saved?.isVisible ?? true
        style = saved?.style ?? .cross
        if let saved {
            color = Color(.sRGB, red: saved.red, green: saved.green, blue: saved.blue, opacity: saved.alpha)
        } else {
            color = .green
        }
        size = saved?.size ?? 24
        thickness = saved?.thickness ?? 3
        gap = saved?.gap ?? 5
        opacity = saved?.opacity ?? 1
        outline = saved?.outline ?? true
    }

    private func save() {
        let resolvedColor = (NSColor(color).usingColorSpace(.deviceRGB) ?? .green)
        let saved = SavedCrosshairSettings(
            isVisible: isVisible,
            style: style,
            red: Double(resolvedColor.redComponent),
            green: Double(resolvedColor.greenComponent),
            blue: Double(resolvedColor.blueComponent),
            alpha: Double(resolvedColor.alphaComponent),
            size: size,
            thickness: thickness,
            gap: gap,
            opacity: opacity,
            outline: outline
        )
        guard let data = try? JSONEncoder().encode(saved) else { return }
        Self.preferences.set(data, forKey: Self.preferenceKey)
    }
}

struct OverlayView: View {
    @ObservedObject var settings: CrosshairSettings
    var body: some View {
        // Read the observable settings while evaluating `body`, then capture
        // that snapshot in Canvas. Canvas's drawing closure isn't itself a
        // SwiftUI observation point, so reading the model only inside it can
        // leave stale drawing state (including an old outline setting).
        let isVisible = settings.isVisible
        let style = settings.style
        let selectedColor = settings.color
        let size = settings.size
        let thickness = settings.thickness
        let gap = settings.gap
        let opacity = settings.opacity
        let outline = settings.outline

        return GeometryReader { proxy in
            Canvas { context, _ in
                guard isVisible else { return }
                let center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
                let color = selectedColor.opacity(opacity)
                let half = size / 2
                let line = thickness
                func segment(_ a: CGPoint, _ b: CGPoint) {
                    var p = Path(); p.move(to: a); p.addLine(to: b)
                    if outline { context.stroke(p, with: .color(.black.opacity(0.75)), style: StrokeStyle(lineWidth: line + 2, lineCap: .round)) }
                    context.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: line, lineCap: .round))
                }
                func circle(_ rect: CGRect, filled: Bool) {
                    let p = Path(ellipseIn: rect)
                    if outline { context.stroke(p, with: .color(.black.opacity(0.75)), lineWidth: line + 2) }
                    if filled { context.fill(p, with: .color(color)) }
                    else { context.stroke(p, with: .color(color), lineWidth: line) }
                }
                switch style {
                case .cross, .crossDot:
                    segment(CGPoint(x: center.x - half, y: center.y), CGPoint(x: center.x - gap, y: center.y))
                    segment(CGPoint(x: center.x + gap, y: center.y), CGPoint(x: center.x + half, y: center.y))
                    segment(CGPoint(x: center.x, y: center.y - half), CGPoint(x: center.x, y: center.y - gap))
                    segment(CGPoint(x: center.x, y: center.y + gap), CGPoint(x: center.x, y: center.y + half))
                    if style == .crossDot { circle(CGRect(x: center.x - line / 2, y: center.y - line / 2, width: line, height: line), filled: true) }
                case .dot:
                    circle(CGRect(x: center.x - line, y: center.y - line, width: line * 2, height: line * 2), filled: true)
                case .circle:
                    circle(CGRect(x: center.x - half, y: center.y - half, width: size, height: size), filled: false)
                case .chevron:
                    segment(CGPoint(x: center.x - half, y: center.y - half / 2), center)
                    segment(center, CGPoint(x: center.x + half, y: center.y - half / 2))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .allowsHitTesting(false)
        }
        .ignoresSafeArea()
    }
}

struct VisualEffectView: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        view.wantsLayer = true
        view.layer?.cornerRadius = 16
        view.layer?.masksToBounds = true
        return view
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

struct SettingsView: View {
    @ObservedObject var settings: CrosshairSettings
    var body: some View {
        ZStack {
            VisualEffectView()
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("LiquidCrosshair").font(.title2.weight(.semibold))
                        Text("On-screen reticle controls").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: $settings.isVisible).labelsHidden().toggleStyle(.switch)
                }
                Divider()
                VStack(alignment: .leading, spacing: 7) {
                    Label("Style", systemImage: "scope").font(.headline)
                    Picker("Style", selection: $settings.style) {
                        ForEach(ReticleStyle.allCases) { style in Text(style.rawValue).tag(style) }
                    }.pickerStyle(.segmented).labelsHidden()
                }
                ColorPicker("Reticle color", selection: $settings.color, supportsOpacity: false)
                slider("Size", value: $settings.size, range: 2...60, suffix: "pt")
                slider("Thickness", value: $settings.thickness, range: 1...12, suffix: "pt")
                if settings.style == .cross || settings.style == .crossDot {
                    slider("Center gap", value: $settings.gap, range: 0...30, suffix: "pt")
                }
                slider("Opacity", value: $settings.opacity, range: 0.1...1, suffix: "%", scale: 100)
                Toggle("Dark outline", isOn: $settings.outline)
                Spacer(minLength: 0)
                HStack {
                    Text("Click-through overlay").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button("Quit") { NSApplication.shared.terminate(nil) }.keyboardShortcut("q")
                }
            }
            .padding(.top, 30)
            .padding(22)
        }
        .frame(width: 360, height: 560)
    }
    private func slider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, suffix: String, scale: Double = 1) -> some View {
        VStack(spacing: 5) {
            HStack {
                Text(title).font(.subheadline)
                Spacer()
                Text(suffix == "%" ? "\(Int(value.wrappedValue * scale))%" : String(format: "%.0f %@", value.wrappedValue, suffix))
                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
            Slider(value: value, in: range)
        }
    }
}
