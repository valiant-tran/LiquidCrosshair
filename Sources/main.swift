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

struct SavedCrosshairSettings: Codable {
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

struct CrosshairPreset: Identifiable, Codable {
    var id: UUID
    var name: String
    var configuration: SavedCrosshairSettings
}

final class CrosshairSettings: ObservableObject {
    private static let preferenceKey = "crosshairSettings"
    private static let presetsPreferenceKey = "crosshairPresets"
    private static let preferences = UserDefaults(suiteName: "com.valianttran.LiquidCrosshair") ?? .standard

    // Transient UI state for the preset popover; these values are deliberately
    // not included in the persisted crosshair configuration.
    @Published var isShowingPresetWidget = false
    @Published var presetNameDraft = ""

    @Published var isVisible: Bool { didSet { save() } }
    @Published var style: ReticleStyle { didSet { save() } }
    @Published var color: Color { didSet { save() } }
    @Published var size: Double { didSet { save() } }
    @Published var thickness: Double { didSet { save() } }
    @Published var gap: Double { didSet { save() } }
    @Published var opacity: Double { didSet { save() } }
    @Published var outline: Bool { didSet { save() } }
    @Published private(set) var presets: [CrosshairPreset]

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
        presets = Self.preferences.data(forKey: Self.presetsPreferenceKey)
            .flatMap { try? JSONDecoder().decode([CrosshairPreset].self, from: $0) } ?? []
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(currentConfiguration()) else { return }
        Self.preferences.set(data, forKey: Self.preferenceKey)
    }

    private func currentConfiguration() -> SavedCrosshairSettings {
        let resolvedColor = NSColor(color).usingColorSpace(.deviceRGB) ?? .green
        return SavedCrosshairSettings(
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
    }

    func savePreset(named name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }

        var updatedPresets = presets
        if let index = updatedPresets.firstIndex(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }) {
            updatedPresets[index].name = name
            updatedPresets[index].configuration = currentConfiguration()
        } else {
            updatedPresets.append(CrosshairPreset(id: UUID(), name: name, configuration: currentConfiguration()))
        }
        presets = updatedPresets
        savePresets()
    }

    func applyPreset(_ preset: CrosshairPreset) {
        let config = preset.configuration
        isVisible = config.isVisible
        style = config.style
        color = Color(.sRGB, red: config.red, green: config.green, blue: config.blue, opacity: config.alpha)
        size = config.size
        thickness = config.thickness
        gap = config.gap
        opacity = config.opacity
        outline = config.outline
    }

    func deletePreset(_ preset: CrosshairPreset) {
        presets.removeAll { $0.id == preset.id }
        savePresets()
    }

    private func savePresets() {
        guard let data = try? JSONEncoder().encode(presets) else { return }
        Self.preferences.set(data, forKey: Self.presetsPreferenceKey)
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
                    Button {
                        settings.isShowingPresetWidget.toggle()
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 14, weight: .semibold))
                            .frame(width: 30, height: 30)
                            .background(.white.opacity(0.10), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .help("Crosshair presets")
                    .accessibilityLabel("Crosshair presets")
                    .popover(isPresented: $settings.isShowingPresetWidget, arrowEdge: .top) {
                        PresetWidget(settings: settings)
                    }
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

private struct PresetWidget: View {
    @ObservedObject var settings: CrosshairSettings

    private var trimmedPresetName: String {
        settings.presetNameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        ZStack {
            VisualEffectView()
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Crosshair presets").font(.headline)
                        Text("Save and switch configurations").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        settings.isShowingPresetWidget = false
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Close presets")
                }

                HStack(spacing: 8) {
                    TextField("Preset name", text: $settings.presetNameDraft)
                        .textFieldStyle(.roundedBorder)
                    Button("Save") {
                        settings.savePreset(named: trimmedPresetName)
                        settings.presetNameDraft = ""
                    }
                    .disabled(trimmedPresetName.isEmpty)
                }

                Divider()

                if settings.presets.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "square.stack.3d.up")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                        Text("No presets yet")
                            .font(.subheadline.weight(.medium))
                        Text("Name the current crosshair above and save it here.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 7) {
                            ForEach(settings.presets) { preset in
                                presetRow(preset)
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .frame(width: 310, height: 360)
        .background(.clear)
    }

    @ViewBuilder
    private func presetRow(_ preset: CrosshairPreset) -> some View {
        HStack(spacing: 8) {
            Button {
                settings.applyPreset(preset)
                settings.isShowingPresetWidget = false
            } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text(preset.name)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                    Text("\(preset.configuration.style.rawValue) · \(Int(preset.configuration.size)) pt")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Apply \(preset.name)")

            Button {
                settings.deletePreset(preset)
            } label: {
                Image(systemName: "trash")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .help("Delete \(preset.name)")
            .accessibilityLabel("Delete \(preset.name)")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 9))
    }
}
