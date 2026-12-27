import AppKit
import BentoCore
import SwiftUI

@MainActor
func renderPanelPreviews(to directory: String) {
    _ = NSApplication.shared
    // `cacheDisplay` cannot capture the WindowServer-composited glass layer.
    // Keep generated previews on the material fallback so CI artifacts stay
    // readable; live captures are the visual check for Liquid Glass itself.
    GlassSupport.disableLiquidGlass = true

    let directoryURL = URL(fileURLWithPath: directory, isDirectory: true)
    try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
    UserDefaults(suiteName: "Bento.PreviewDefaults")?
        .removePersistentDomain(forName: "Bento.PreviewDefaults")

    render(
        AppModel.preview(.idle),
        scheme: .light,
        style: .bento,
        to: directoryURL.appendingPathComponent("panel-light.png")
    )
    render(
        AppModel.preview(.running),
        scheme: .dark,
        style: .bento,
        to: directoryURL.appendingPathComponent("panel-dark.png")
    )
    render(
        AppModel.preview(.empty),
        scheme: .light,
        style: .bento,
        to: directoryURL.appendingPathComponent("panel-empty.png")
    )
    let notice = AppModel.preview(.idle)
    notice.notice = PanelNotice(
        title: L10n.t("USB connected"),
        body: "Portable SSD",
        symbol: "cable.connector"
    )
    render(
        notice,
        scheme: .light,
        style: .bento,
        to: directoryURL.appendingPathComponent("panel-notice.png")
    )
    render(
        AppModel.preview(.idle),
        scheme: .light,
        style: .native,
        to: directoryURL.appendingPathComponent("panel-native.png")
    )
    render(
        AppModel.preview(.running),
        scheme: .dark,
        style: .native,
        to: directoryURL.appendingPathComponent("panel-native-dark.png")
    )
    render(
        AppModel.preview(.idle),
        scheme: .light,
        style: .native,
        glassDarkening: 0.5,
        to: directoryURL.appendingPathComponent("panel-native-darkened.png")
    )

    let focusOnly = AppModel.preview(.empty)
    focusOnly.settings.setFeature(.awake, enabled: false)
    focusOnly.settings.setFeature(.devices, enabled: false)
    focusOnly.settings.setFeature(.color, enabled: false)
    render(
        focusOnly,
        scheme: .light,
        style: .bento,
        to: directoryURL.appendingPathComponent("panel-focus-only.png")
    )

    renderPill(scheme: .light, to: directoryURL.appendingPathComponent("pill-light.png"))
    renderPill(scheme: .dark, to: directoryURL.appendingPathComponent("pill-dark.png"))
    renderSettingsPreviews(to: directoryURL)
    renderColorPreviews(to: directoryURL)
    renderSetupPreviews(to: directoryURL)
    renderMenuIcons(to: directoryURL.appendingPathComponent("menu-icon.png"))
}

@MainActor
private func renderSetupPreviews(to directoryURL: URL) {
    let suiteName = "Bento.PreviewSetup"
    let defaults = UserDefaults(suiteName: suiteName)!
    defaults.removePersistentDomain(forName: suiteName)
    let settings = SettingsStore(defaults: defaults)

    func renderSetup(
        scheme: ColorScheme,
        style: ThemeStyle,
        name: String
    ) {
        Theme.style = style
        let appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        let view = SetupView(
            settings: settings,
            notifications: NotificationService.shared,
            onDone: {}
        )
        .environment(\.colorScheme, scheme)

        let content: AnyView
        if style == .native {
            content = AnyView(
                ZStack {
                    PreviewBackdrop(scheme: scheme)
                    PreviewMaterial()
                    view
                }
                .frame(width: SetupView.width, height: SetupView.height)
                .environment(\.colorScheme, scheme)
            )
        } else {
            content = AnyView(view)
        }
        renderView(
            content,
            size: NSSize(width: SetupView.width, height: SetupView.height),
            appearance: appearance,
            to: directoryURL.appendingPathComponent(name)
        )
    }

    renderSetup(scheme: .light, style: .bento, name: "setup-light.png")
    renderSetup(scheme: .dark, style: .bento, name: "setup-dark.png")
    renderSetup(scheme: .light, style: .native, name: "setup-native.png")

    Theme.style = .bento
    let aboutAppearance = NSAppearance(named: .aqua)
    let about = AboutView(onOpenSetup: {})
        .environment(\.colorScheme, .light)
    renderView(
        about,
        size: NSSize(width: AboutView.width, height: AboutView.height),
        appearance: aboutAppearance,
        to: directoryURL.appendingPathComponent("about-light.png")
    )
}

@MainActor
private func renderColorPreviews(to directoryURL: URL) {
    let size = NSSize(width: PanelMetrics.width, height: PanelMetrics.colorHeight)
    let model = previewColorModel()

    func renderColor(
        _ model: ColorModel,
        tab: ColorPaneTab,
        scheme: ColorScheme,
        style: ThemeStyle,
        filename: String
    ) {
        Theme.style = style
        let appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        let state = ColorPaneState()
        state.tab = tab
        state.format = model.current == nil ? .hex : .swiftUI
        state.harmony = .triadic
        state.contrast.text = BentoColor(hex: "#C24A25") ?? .black
        state.contrast.background = BentoColor(hex: "#F7F5EF") ?? .white
        let view = ColorPaneView(
            model: model,
            state: state,
            onBack: {},
            onPick: {},
            onCopy: { _ in },
            onChooseColor: { _ in },
            onExport: { _ in }
        )
        .environment(\.colorScheme, scheme)

        let content: AnyView
        if style == .native {
            content = AnyView(
                ZStack {
                    PreviewBackdrop(scheme: scheme)
                    PreviewMaterial()
                    view
                }
                .frame(width: size.width, height: size.height)
                .environment(\.colorScheme, scheme)
            )
        } else {
            content = AnyView(view)
        }
        renderView(
            content,
            size: size,
            appearance: appearance,
            to: directoryURL.appendingPathComponent(filename)
        )
    }

    for tab in ColorPaneTab.allCases {
        let name = tab == .pick ? "color-light" : "color-\(tab.rawValue)"
        let darkName = tab == .pick ? "color-dark" : "color-\(tab.rawValue)-dark"
        renderColor(model, tab: tab, scheme: .light, style: .bento, filename: "\(name).png")
        renderColor(model, tab: tab, scheme: .dark, style: .bento, filename: "\(darkName).png")
    }
    renderColor(model, tab: .pick, scheme: .light, style: .native, filename: "color-native.png")
    renderColor(model, tab: .palette, scheme: .light, style: .native, filename: "color-palette-native.png")
    renderColor(model, tab: .contrast, scheme: .dark, style: .native, filename: "color-contrast-native.png")

    let empty = ColorModel(defaults: previewColorDefaults())
    renderColor(empty, tab: .pick, scheme: .light, style: .bento, filename: "color-empty.png")
    renderColor(empty, tab: .palette, scheme: .light, style: .bento, filename: "color-palette-empty.png")
}

@MainActor
private func previewColorModel() -> ColorModel {
    let model = ColorModel(defaults: previewColorDefaults())
    for hex in ["#7C766B", "#E8C67A", "#1D1B18", "#F7F5EF", "#DFC3A5", "#8B5370"] {
        if let color = BentoColor(hex: hex) { model.select(color) }
    }
    for (hex, name) in [("#3E6F8E", "Harbor"), ("#4F6F4A", "Matcha"), ("#C24A25", "Persimmon")] {
        guard let color = BentoColor(hex: hex) else { continue }
        model.select(color)
        model.pin(color)
        if let entry = model.pinned.first { model.rename(id: entry.id, to: name) }
    }
    return model
}

private func previewColorDefaults() -> UserDefaults {
    // Separate from the app and reset for reproducible renderings.
    let suite = "Bento.PreviewColor"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    return defaults
}

@MainActor
private func renderSettingsPreviews(to directoryURL: URL) {
    let defaults = UserDefaults(suiteName: "Bento.PreviewDefaults") ?? .standard
    defaults.removePersistentDomain(forName: "Bento.PreviewDefaults")

    func makeSettings(
        tab: SettingsTab,
        appearance: AppearanceMode = .bento,
        glassDarkening: Double? = nil
    ) -> SettingsStore {
        let settings = SettingsStore(defaults: defaults)
        settings.appearance = appearance
        settings.theme = .system
        settings.showPanelOnLaunch = false
        settings.glassDarkening = glassDarkening ?? SettingsStore.defaultGlassDarkening
        settings.focusPresets = SettingsStore.defaultPresets
        settings.completionSound = SettingsStore.defaultSoundName
        settings.activeSettingsTab = tab
        return settings
    }

    func renderSettings(
        _ settings: SettingsStore,
        scheme: ColorScheme,
        style: ThemeStyle,
        name: String
    ) {
        Theme.style = style

        let loginItem = LoginItemModel(controller: PreviewLoginItemController())
        let updater = UpdaterSettingsModel(updater: PreviewUpdaterController())
        let appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)

        let pane = SettingsPaneView(
            settings: settings,
            loginItem: loginItem,
            updater: updater,
            notifications: NotificationService.shared,
            onBack: {}
        )
        .environment(\.colorScheme, scheme)
        .environment(\.glassDarkening, settings.glassDarkening)

        let content: AnyView
        if style == .native {
            content = AnyView(
                ZStack {
                    PreviewBackdrop(scheme: scheme)
                    PreviewMaterial()
                    pane
                }
                .frame(width: PanelMetrics.width, height: PanelMetrics.settingsHeight)
            )
        } else {
            content = AnyView(pane)
        }

        renderView(
            content,
            size: NSSize(width: PanelMetrics.width, height: PanelMetrics.settingsHeight),
            appearance: appearance,
            to: directoryURL.appendingPathComponent(name)
        )
    }

    renderSettings(
        makeSettings(tab: .system),
        scheme: .light,
        style: .bento,
        name: "settings-system-light.png"
    )
    renderSettings(
        makeSettings(tab: .system),
        scheme: .dark,
        style: .bento,
        name: "settings-system-dark.png"
    )
    renderSettings(
        makeSettings(tab: .appearance),
        scheme: .light,
        style: .bento,
        name: "settings-appearance.png"
    )
    renderSettings(
        makeSettings(tab: .focusTimer),
        scheme: .light,
        style: .bento,
        name: "settings-focus.png"
    )
    renderSettings(
        makeSettings(tab: .appearance, appearance: .native, glassDarkening: 0.35),
        scheme: .light,
        style: .native,
        name: "settings-native.png"
    )

    renderFullSystemSettings(
        makeSettings(tab: .system),
        scheme: .light,
        to: directoryURL.appendingPathComponent("settings-system-full.png")
    )
    let colorDisabled = makeSettings(tab: .system)
    colorDisabled.setFeature(.color, enabled: false)
    renderFullSystemSettings(
        colorDisabled,
        scheme: .light,
        to: directoryURL.appendingPathComponent("settings-system-disabled.png")
    )
}

@MainActor
private func renderFullSystemSettings(
    _ settings: SettingsStore,
    scheme: ColorScheme,
    to url: URL
) {
    Theme.style = .bento
    let appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
    let loginItem = LoginItemModel(controller: PreviewLoginItemController())
    let updater = UpdaterSettingsModel(updater: PreviewUpdaterController())
    let view = SettingsView(
        settings: settings,
        loginItem: loginItem,
        updater: updater,
        notifications: NotificationService.shared
    )
    .padding(14)
    .frame(width: PanelMetrics.width, alignment: .topLeading)
    .background(Palette.paper)
    .environment(\.colorScheme, scheme)
    .environment(\.glassDarkening, settings.glassDarkening)

    let hosting = NSHostingView(rootView: view)
    hosting.frame = NSRect(x: 0, y: 0, width: PanelMetrics.width, height: 900)
    hosting.layoutSubtreeIfNeeded()
    let height = max(ceil(hosting.fittingSize.height), 368)
    renderView(
        view,
        size: NSSize(width: PanelMetrics.width, height: height),
        appearance: appearance,
        to: url
    )
}

@MainActor
private func renderMenuIcons(to url: URL) {
    let size = NSSize(width: 800, height: 320)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(size.width),
        pixelsHigh: Int(size.height),
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        return
    }

    rep.size = size
    guard let context = NSGraphicsContext(bitmapImageRep: rep) else { return }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context

    NSColor(srgbRed: 0.93, green: 0.93, blue: 0.92, alpha: 1).setFill()
    NSRect(x: 0, y: 0, width: 400, height: 320).fill()
    NSColor(srgbRed: 0.11, green: 0.11, blue: 0.11, alpha: 1).setFill()
    NSRect(x: 400, y: 0, width: 400, height: 320).fill()

    StatusIcon.image(tint: .black, scale: 6).draw(
        in: NSRect(x: 152, y: 118, width: 96, height: 84)
    )
    StatusIcon.image(tint: .white, scale: 6).draw(
        in: NSRect(x: 552, y: 118, width: 96, height: 84)
    )

    NSGraphicsContext.restoreGraphicsState()

    guard let png = rep.representation(using: .png, properties: [:]) else { return }
    do {
        try png.write(to: url)
        print("Wrote \(url.path)")
    } catch {
        print("Failed to write \(url.path): \(error)")
    }
}

@MainActor
func renderAppIcon(to directory: String) {
    let size: CGFloat = 1024
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(size),
        pixelsHigh: Int(size),
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ), let context = NSGraphicsContext(bitmapImageRep: rep) else {
        print("App icon render failed")
        return
    }

    let directoryURL = URL(fileURLWithPath: directory, isDirectory: true)
    try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context

    let paper = NSColor(srgbRed: 0.969, green: 0.961, blue: 0.937, alpha: 1)
    let ink = NSColor(srgbRed: 0.114, green: 0.106, blue: 0.094, alpha: 1)
    let persimmon = NSColor(srgbRed: 0.761, green: 0.290, blue: 0.145, alpha: 1)

    let tileRect = NSRect(x: 76, y: 76, width: size - 152, height: size - 152)
    let tile = NSBezierPath(roundedRect: tileRect, xRadius: 224, yRadius: 224)
    paper.setFill()
    tile.fill()
    NSColor(calibratedWhite: 0.1, alpha: 0.08).setStroke()
    tile.lineWidth = 3
    tile.stroke()

    let boxRect = NSRect(x: 332, y: 362, width: 360, height: 300)
    let box = NSBezierPath(roundedRect: boxRect, xRadius: 66, yRadius: 66)
    ink.setStroke()
    box.lineWidth = 24
    box.stroke()

    let divider = NSBezierPath()
    divider.move(to: NSPoint(x: 512, y: 374))
    divider.line(to: NSPoint(x: 512, y: 650))
    divider.lineWidth = 20
    divider.stroke()

    let shelf = NSBezierPath()
    shelf.move(to: NSPoint(x: 526, y: 512))
    shelf.line(to: NSPoint(x: 680, y: 512))
    shelf.lineWidth = 20
    shelf.stroke()

    persimmon.setFill()
    NSBezierPath(
        ovalIn: NSRect(x: 398, y: 478, width: 68, height: 68)
    ).fill()

    NSGraphicsContext.restoreGraphicsState()

    guard let png = rep.representation(using: .png, properties: [:]) else {
        print("App icon encoding failed")
        return
    }

    let url = directoryURL.appendingPathComponent("AppIcon-1024.png")
    do {
        try png.write(to: url)
        print("Wrote \(url.path)")
    } catch {
        print("Failed to write \(url.path): \(error)")
    }
}

@MainActor
private func renderPill(scheme: ColorScheme, to url: URL) {
    let appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
    guard let appearance else { return }
    let image = StatusPill.image(text: "25:00", dimmed: false, appearance: appearance, scale: 4)
    guard
        let tiff = image.tiffRepresentation,
        let bitmap = NSBitmapImageRep(data: tiff),
        let png = bitmap.representation(using: .png, properties: [:])
    else {
        print("Pill render failed for \(url.lastPathComponent)")
        return
    }
    do {
        try png.write(to: url)
        print("Wrote \(url.path)")
    } catch {
        print("Failed to write \(url.path): \(error)")
    }
}

@MainActor
private func render(
    _ model: AppModel,
    scheme: ColorScheme,
    style: ThemeStyle = .bento,
    glassDarkening: Double? = nil,
    to url: URL
) {
    Theme.style = style
    let appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
    NSApp.appearance = appearance
    let darkening = glassDarkening ?? SettingsStore.defaultGlassDarkening

    let size = NSSize(
        width: PanelMetrics.width,
        height: PanelMetrics.panelHeight(for: model)
    )
    let panel = PanelView(model: model)
        .environment(\.colorScheme, scheme)
        .environment(\.glassDarkening, darkening)

    let content: AnyView
    if style == .native {
        content = AnyView(
            ZStack {
                PreviewBackdrop(scheme: scheme)
                PreviewMaterial()
                panel
            }
            .frame(width: size.width, height: size.height)
        )
    } else {
        content = AnyView(panel)
    }

    renderView(content, size: size, appearance: appearance, to: url)
}

private struct PreviewBackdrop: View {
    let scheme: ColorScheme

    var body: some View {
        ZStack {
            LinearGradient(
                colors: scheme == .dark
                    ? [
                        Color(red: 0.10, green: 0.12, blue: 0.20),
                        Color(red: 0.24, green: 0.13, blue: 0.22)
                    ]
                    : [
                        Color(red: 0.55, green: 0.72, blue: 0.90),
                        Color(red: 0.91, green: 0.72, blue: 0.59)
                    ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(Color.white.opacity(scheme == .dark ? 0.14 : 0.35))
                .frame(width: 230, height: 230)
                .blur(radius: 36)
                .offset(x: -100, y: -130)

            Circle()
                .fill(Color.orange.opacity(scheme == .dark ? 0.22 : 0.30))
                .frame(width: 180, height: 180)
                .blur(radius: 46)
                .offset(x: 110, y: 140)
        }
        .clipped()
    }
}

private struct PreviewMaterial: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.blendingMode = .withinWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

@MainActor
private func renderView<V: View>(
    _ content: V,
    size: NSSize,
    appearance: NSAppearance?,
    to url: URL
) {
    let hosting = NSHostingView(rootView: content)
    hosting.appearance = appearance
    hosting.frame = NSRect(origin: .zero, size: size)

    let window = NSWindow(
        contentRect: hosting.frame,
        styleMask: [.borderless],
        backing: .buffered,
        defer: false
    )
    window.appearance = appearance
    window.contentView = hosting
    window.isReleasedWhenClosed = false
    window.setFrameOrigin(NSPoint(x: -4000, y: -4000))
    window.orderBack(nil)

    hosting.layoutSubtreeIfNeeded()
    hosting.displayIfNeeded()

    let scale: CGFloat = 2
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(hosting.bounds.width * scale),
        pixelsHigh: Int(hosting.bounds.height * scale),
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        print("Preview bitmap failed for \(url.lastPathComponent)")
        return
    }

    bitmap.size = hosting.bounds.size
    hosting.cacheDisplay(in: hosting.bounds, to: bitmap)

    guard let png = bitmap.representation(using: .png, properties: [:]) else {
        print("Preview encoding failed for \(url.lastPathComponent)")
        return
    }

    do {
        try png.write(to: url)
        print("Wrote \(url.path)")
    } catch {
        print("Failed to write \(url.path): \(error)")
    }

    window.orderOut(nil)
}
