import AppKit
import BentoCore
import SwiftUI

@MainActor
func renderPanelPreviews(to directory: String) {
    _ = NSApplication.shared

    let directoryURL = URL(fileURLWithPath: directory, isDirectory: true)
    try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)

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
        glassOpacity: 0.5,
        to: directoryURL.appendingPathComponent("panel-native-tint.png")
    )

    renderPill(scheme: .light, to: directoryURL.appendingPathComponent("pill-light.png"))
    renderPill(scheme: .dark, to: directoryURL.appendingPathComponent("pill-dark.png"))
    renderSettingsPreviews(to: directoryURL)
    renderColorPreviews(to: directoryURL)
    renderMenuIcons(to: directoryURL.appendingPathComponent("menu-icon.png"))
}

@MainActor
private func renderColorPreviews(to directoryURL: URL) {
    for scheme in [ColorScheme.light, ColorScheme.dark] {
        Theme.style = .bento
        let appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        let view = ColorPaneView(
            model: previewColorModel(),
            onBack: {},
            onPick: {},
            onCopy: { _ in },
            onChooseColor: { _ in },
            onClearRecents: {}
        )
        .environment(\.colorScheme, scheme)

        renderView(
            view,
            size: NSSize(width: PanelMetrics.width, height: PanelMetrics.colorHeight),
            appearance: appearance,
            to: directoryURL.appendingPathComponent(
                scheme == .dark ? "color-dark.png" : "color-light.png"
            )
        )
    }

    Theme.style = .native
    let nativeView = ZStack {
        PreviewBackdrop(scheme: .light)
        PreviewMaterial()
        ColorPaneView(
            model: previewColorModel(),
            onBack: {},
            onPick: {},
            onCopy: { _ in },
            onChooseColor: { _ in },
            onClearRecents: {}
        )
    }
    .frame(width: PanelMetrics.width, height: PanelMetrics.colorHeight)
    .environment(\.colorScheme, .light)

    renderView(
        nativeView,
        size: NSSize(width: PanelMetrics.width, height: PanelMetrics.colorHeight),
        appearance: NSAppearance(named: .aqua),
        to: directoryURL.appendingPathComponent("color-native.png")
    )

    Theme.style = .bento
    let emptySuite = "Bento.PreviewEmpty"
    let emptyDefaults = UserDefaults(suiteName: emptySuite) ?? .standard
    emptyDefaults.removePersistentDomain(forName: emptySuite)
    let empty = ColorModel(defaults: emptyDefaults)
    let emptyView = ColorPaneView(
        model: empty,
        onBack: {},
        onPick: {},
        onCopy: { _ in },
        onChooseColor: { _ in },
        onClearRecents: {}
    )
    .environment(\.colorScheme, .light)

    renderView(
        emptyView,
        size: NSSize(width: PanelMetrics.width, height: PanelMetrics.colorHeight),
        appearance: NSAppearance(named: .aqua),
        to: directoryURL.appendingPathComponent("color-empty.png")
    )
}

@MainActor
private func previewColorModel() -> ColorModel {
    let defaults = UserDefaults(suiteName: "Bento.PreviewDefaults") ?? .standard
    let model = ColorModel(defaults: defaults)
    model.clearHistory()
    for hex in ["#7C766B", "#4F6F4A", "#3E6F8E", "#E8C67A", "#1D1B18", "#C24A25"] {
        if let color = BentoColor(hex: hex) {
            model.select(color)
        }
    }
    return model
}

@MainActor
private func renderSettingsPreviews(to directoryURL: URL) {
    let defaults = UserDefaults(suiteName: "Bento.PreviewDefaults") ?? .standard

    for scheme in [ColorScheme.light, ColorScheme.dark] {
        Theme.style = .bento
        let settings = SettingsStore(defaults: defaults)
        settings.appearance = .bento
        settings.showPanelOnLaunch = false
        settings.glassOpacity = 0
        settings.focusPresets = SettingsStore.defaultPresets
        settings.completionSound = SettingsStore.defaultSoundName

        let loginItem = LoginItemModel(controller: PreviewLoginItemController())
        let updater = UpdaterSettingsModel(updater: PreviewUpdaterController())

        let appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        let view = SettingsPaneView(
            settings: settings,
            loginItem: loginItem,
            updater: updater,
            onBack: {}
        )
        .environment(\.colorScheme, scheme)
        .environment(\.glassOpacity, settings.glassOpacity)

        renderView(
            view,
            size: NSSize(width: PanelMetrics.width, height: PanelMetrics.settingsHeight),
            appearance: appearance,
            to: directoryURL.appendingPathComponent(
                scheme == .dark ? "settings-dark.png" : "settings-light.png"
            )
        )
    }

    Theme.style = .bento
    let fullSettings = SettingsStore(defaults: defaults)
    fullSettings.appearance = .bento
    fullSettings.showPanelOnLaunch = true
    fullSettings.focusPresets = SettingsStore.defaultPresets
    fullSettings.completionSound = SettingsStore.defaultSoundName
    let fullView = VStack(alignment: .leading, spacing: 0) {
        SettingsView(
            settings: fullSettings,
            loginItem: LoginItemModel(controller: PreviewLoginItemController()),
            updater: UpdaterSettingsModel(updater: PreviewUpdaterController())
        )
        Spacer(minLength: 0)
    }
    .padding(16)
    .frame(width: PanelMetrics.width, height: 760, alignment: .topLeading)
    .background(BentoSurface())
    .environment(\.glassOpacity, 0)
    .environment(\.colorScheme, .light)

    renderView(
        fullView,
        size: NSSize(width: PanelMetrics.width, height: 760),
        appearance: NSAppearance(named: .aqua),
        to: directoryURL.appendingPathComponent("settings-full.png")
    )

    let nativeSettings = SettingsStore(defaults: defaults)
    Theme.style = .native
    nativeSettings.appearance = .native
    nativeSettings.showPanelOnLaunch = false
    nativeSettings.glassOpacity = 0.35
    nativeSettings.focusPresets = SettingsStore.defaultPresets
    nativeSettings.completionSound = SettingsStore.defaultSoundName

    let nativeLoginItem = LoginItemModel(controller: PreviewLoginItemController())
    let nativeUpdater = UpdaterSettingsModel(updater: PreviewUpdaterController())

    let nativeView = ZStack {
        PreviewBackdrop(scheme: .light)
        PreviewMaterial()
        SettingsPaneView(
            settings: nativeSettings,
            loginItem: nativeLoginItem,
            updater: nativeUpdater,
            onBack: {}
        )
        .environment(\.glassOpacity, nativeSettings.glassOpacity)
    }
    .frame(width: PanelMetrics.width, height: PanelMetrics.settingsHeight)
    .environment(\.colorScheme, .light)

    renderView(
        nativeView,
        size: NSSize(width: PanelMetrics.width, height: PanelMetrics.settingsHeight),
        appearance: NSAppearance(named: .aqua),
        to: directoryURL.appendingPathComponent("settings-native.png")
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
    glassOpacity: Double = 0,
    to url: URL
) {
    Theme.style = style
    let appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
    NSApp.appearance = appearance

    let size = NSSize(
        width: PanelMetrics.width,
        height: PanelMetrics.panelHeight(for: model)
    )
    let panel = PanelView(model: model)
        .environment(\.colorScheme, scheme)
        .environment(\.glassOpacity, glassOpacity)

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
