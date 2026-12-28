import AppKit
import BentoCore
import SwiftUI

@MainActor
final class PaneState: ObservableObject {
    enum Pane: Equatable {
        case panel
        case settings
        case color
    }

    @Published var pane: Pane = .panel
}

private struct VisualIdentity: Hashable {
    let style: AppearanceMode
    let theme: ThemeMode
    let preset: ThemePreset
}

struct PaneHostView: View {
    let model: AppModel
    @ObservedObject var settings: SettingsStore
    @ObservedObject var paneState: PaneState
    let colorState: ColorPaneState
    private var colorShortcutText: String? {
        guard settings.isFeatureEnabled(.color),
              let shortcut = settings.hotKey(for: .color) else { return nil }
        return HotKeyDisplay.string(for: shortcut)
    }
    let onOpenSettings: () -> Void
    let onOpenColor: () -> Void
    let onOpenSetup: () -> Void
    let onResetBento: () -> Void
    let onBack: () -> Void
    let onPickColor: () -> Void
    let onCopy: (ColorCopyFormat) -> Void
    let onChooseColor: (BentoColor) -> Void
    let onExportPalette: (PaletteFileFormat) -> Void

    var body: some View {
        Group {
            switch paneState.pane {
            case .panel:
                PanelView(
                    model: model,
                    onOpenSettings: onOpenSettings,
                    onOpenColor: onOpenColor
                )
            case .settings:
                SettingsPaneView(
                    settings: settings,
                    loginItem: model.loginItem,
                    updater: model.updater,
                    notifications: NotificationService.shared,
                    onOpenSetup: onOpenSetup,
                    onResetBento: onResetBento,
                    onBack: onBack
                )
            case .color:
                ColorPaneView(
                    model: model.color,
                    state: colorState,
                    shortcutText: colorShortcutText,
                    onBack: onBack,
                    onPick: onPickColor,
                    onCopy: onCopy,
                    onChooseColor: onChooseColor,
                    onExport: onExportPalette
                )
            }
        }
        // Palette and Typography are global statics, so rebuild the subtree
        // whenever the visual style or Bento theme can change. The native
        // style always follows the system appearance.
        .environment(\.glassDarkening, settings.glassDarkening)
        .id(VisualIdentity(
            style: settings.appearance,
            theme: settings.appearance == .bento ? settings.theme : .system,
            preset: settings.themePreset
        ))
    }
}

@MainActor
final class StatusItemController: NSObject, NSPopoverDelegate {
    typealias PaletteSavePresenter = @MainActor (NSSavePanel, @escaping (URL?) -> Void) -> Void

    private enum ColorPickSource {
        case pane
        case hotkey
    }

    private enum PaletteSave {
        case closingPopover(NSSavePanel, @MainActor () -> Void)
        case presenting(NSSavePanel)
    }

    var onOpenSetup: (() -> Void)?
    var onOpenAbout: (() -> Void)?
    var onResetBento: (() -> Void)?

    private let model: AppModel
    private let statusItem: NSStatusItem
    private let popover = NSPopover()
    private let stablePopover: Bool
    private let animatesPopover: Bool
    private let paneState = PaneState()
    private let colorState = ColorPaneState()
    private let sampler = ScreenColorSampler()
    private let toast = ColorToastController()
    private let noticeToast = NoticeToastController()

    private var refreshTask: Task<Void, Never>?
    private var noticeTask: Task<Void, Never>?
    private var lastKey: String?
    private var isPickingColor = false
    private var paletteSave: PaletteSave?

    init(
        model: AppModel,
        stablePopover: Bool = false,
        animatesPopover: Bool = true
    ) {
        self.model = model
        self.stablePopover = stablePopover
        self.animatesPopover = animatesPopover
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        configure()
        observeSpaces()
        model.onLayoutChange = { [weak self] in
            self?.syncContentSize()
        }
        model.onFeaturesChanged = { [weak self] in
            self?.featuresDidChange()
        }
        model.settings.onVisualChange = { [weak self] in
            guard let self else { return }
            self.model.settings.applyAppearance()
            self.rebuildPanelContent()
            self.refresh(force: true)
        }
        startRefreshing()
    }

    deinit {
        refreshTask?.cancel()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }

    private func configure() {
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(handleClick)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        popover.contentViewController = makePanelHostingController()
        popover.contentSize = currentContentSize
        popover.behavior = stablePopover ? .applicationDefined : .transient
        popover.animates = animatesPopover
        popover.delegate = self

        refresh(force: true)
    }

    private func makePanelHostingController() -> NSHostingController<PaneHostView> {
        let root = PaneHostView(
            model: model,
            settings: model.settings,
            paneState: paneState,
            colorState: colorState,
            onOpenSettings: { [weak self] in
                self?.showSettings()
            },
            onOpenColor: { [weak self] in
                self?.showColorPane()
            },
            onOpenSetup: { [weak self] in
                self?.requestOpenSetup()
            },
            onResetBento: { [weak self] in
                self?.requestResetBento()
            },
            onBack: { [weak self] in
                self?.showPanel()
            },
            onPickColor: { [weak self] in
                self?.pickColor(from: .pane)
            },
            onCopy: { [weak self] format in
                self?.copyCurrentColor(as: format)
            },
            onChooseColor: { [weak self] color in
                self?.chooseColor(color)
            },
            onExportPalette: { [weak self] format in
                self?.exportPalette(as: format)
            }
        )
        let hosting = NSHostingController(rootView: root)
        hosting.view.appearance = NSApp.appearance
        return hosting
    }

    private func rebuildPanelContent() {
        popover.contentViewController?.view.appearance = NSApp.appearance
        popover.contentViewController?.view.needsDisplay = true
        popover.contentViewController?.view.window?.contentView?.needsDisplay = true
        syncContentSize()
    }

    private func observeSpaces() {
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(spaceDidChange),
            name: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil
        )
    }

    @objc private func spaceDidChange() {
        popover.close()
    }

    func popoverDidClose(_ notification: Notification) {
        if !isPickingColor {
            paneState.pane = .panel
        }
        noticeTask?.cancel()
        noticeTask = nil
        model.clearNotice()
        syncContentSize()
        refresh(force: false)
        showPendingPaletteSavePanel()
    }

    private func startRefreshing() {
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 500_000_000)
                guard !Task.isCancelled else { break }
                self?.refresh(force: false)
            }
        }
    }

    private func refresh(force: Bool) {
        guard let button = statusItem.button else { return }

        // Changing the status item image changes its width, which would move an
        // open popover underneath the pointer. Hold the icon until it closes.
        if popover.isShown {
            syncContentSize()
            return
        }

        let engine = model.pomodoro
        let showsFocus = model.settings.isFeatureEnabled(.focus)

        if showsFocus && (engine.isRunning || engine.isPaused) {
            let isDark = button.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let key = "\(engine.timeText)|\(engine.isPaused)|\(isDark)"
            guard force || key != lastKey else { return }
            lastKey = key
            button.image = StatusPill.image(
                text: engine.timeText,
                dimmed: engine.isPaused,
                appearance: button.effectiveAppearance
            )
            button.toolTip = engine.phase == .focus
                ? L10n.format("Focus — %@", engine.timeText)
                : L10n.format("Break — %@", engine.timeText)
        } else {
            guard force || lastKey != "idle" else { return }
            lastKey = "idle"
            button.image = StatusIcon.image()
            button.toolTip = "Bento"
        }

        syncContentSize()
    }

    private var currentContentSize: NSSize {
        switch paneState.pane {
        case .panel:
            return NSSize(
                width: PanelMetrics.width,
                height: PanelMetrics.panelHeight(for: model)
            )
        case .settings:
            return NSSize(
                width: PanelMetrics.width,
                height: PanelMetrics.settingsHeight
            )
        case .color:
            return NSSize(
                width: PanelMetrics.width,
                height: PanelMetrics.colorHeight
            )
        }
    }

    private func syncContentSize() {
        let size = currentContentSize
        let changed = abs(popover.contentSize.width - size.width) > 0.5
            || abs(popover.contentSize.height - size.height) > 0.5
        guard changed else { return }

        // NSPopover manages the content view frame itself, including the inset
        // used by the popover chrome. Setting an origin here shifts the whole
        // pane down and to the left.
        popover.contentSize = size
    }

    @objc private func handleClick() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showContextMenu()
            return
        }
        if popover.isShown {
            popover.close()
        } else {
            show()
        }
    }

    func show() {
        guard paletteSave == nil, let button = statusItem.button, !popover.isShown else { return }
        if model.settings.isFeatureEnabled(.devices) {
            model.refreshVolumes()
        }
        noticeToast.hide()
        syncContentSize()
        NSApp.activate()

        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    func closePopover() {
        if popover.isShown {
            popover.close()
        }
    }

    /// Re-sizes and refreshes the current surface after modules are toggled.
    func featuresDidChange() {
        if !model.settings.isFeatureEnabled(.color), paneState.pane == .color {
            paneState.pane = .panel
        }
        refresh(force: true)
        syncContentSize()
    }

    /// Restores the transient UI to its first-run state after Reset Bento.
    func resetTransientState() {
        if popover.isShown {
            popover.close()
        }
        paneState.pane = .panel
        colorState.reset()
        toast.hide()
        noticeToast.hide()
        noticeTask?.cancel()
        noticeTask = nil
        model.clearNotice()
        refresh(force: true)
        syncContentSize()
    }

    func togglePanelFromHotKey() {
        if popover.isShown {
            popover.close()
        } else {
            show()
        }
    }

    private func requestOpenSetup() {
        closePopover()
        onOpenSetup?()
    }

    private func requestResetBento() {
        closePopover()
        onResetBento?()
    }

    /// Shows a transient message in the open panel, or below the popover/status
    /// item when the panel is closed or another pane is visible.
    func presentNotice(_ notice: PanelNotice) {
        if popover.isShown, paneState.pane == .panel {
            noticeToast.hide()
            model.notice = notice
            noticeTask?.cancel()
            noticeTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 6_000_000_000)
                guard !Task.isCancelled, let self else { return }
                if self.model.notice?.id == notice.id {
                    self.model.clearNotice()
                }
            }
        } else {
            noticeToast.show(
                notice: notice,
                anchor: noticeAnchor
            )
        }
    }

    private var noticeAnchor: NSRect {
        if popover.isShown,
           let frame = popover.contentViewController?.view.window?.frame {
            return frame
        }
        guard let button = statusItem.button, let window = button.window else {
            return .zero
        }
        return window.convertToScreen(button.convert(button.bounds, to: nil))
    }

    func showSettings() {
        paneState.pane = .settings
        syncContentSize()
        if !popover.isShown {
            show()
        }
    }

    func showPanel() {
        paneState.pane = .panel
        syncContentSize()
    }

    func showColorPane(tab: ColorPaneTab = .pick) {
        guard model.settings.isFeatureEnabled(.color) else {
            showPanel()
            return
        }
        colorState.tab = tab
        paneState.pane = .color
        syncContentSize()
        if !popover.isShown {
            show()
        }
    }

    /// Detach the save dialog from the transient popover. It can then take focus
    /// without AppKit dismissing an attached sheet when the popover closes.
    func exportPalette(
        as format: PaletteFileFormat,
        initialDirectory: URL? = nil,
        present: @escaping PaletteSavePresenter = { panel, complete in
            panel.begin { response in
                complete(response == .OK ? panel.url : nil)
            }
        }
    ) {
        let entries = model.color.exportEntries
        guard paletteSave == nil, !entries.isEmpty else { return }

        let panel = NSSavePanel()
        panel.title = L10n.t("Export Bento Palette")
        panel.nameFieldStringValue = format.filename
        panel.allowedContentTypes = [format.contentType]
        panel.canCreateDirectories = true
        panel.showsTagField = false
        if let initialDirectory { panel.directoryURL = initialDirectory }
        paletteSave = .closingPopover(panel, { [weak self] in
            guard let self else { return }
            NSApp.activate()
            present(panel) { [weak self] url in
                guard let self else { return }
                self.paletteSave = nil
                self.showColorPane(tab: .palette)

                guard let url else { return }
                do {
                    try format.write(entries, to: url)
                    self.presentNotice(PanelNotice(
                        title: L10n.t("Palette exported"),
                        body: url.lastPathComponent,
                        symbol: "checkmark.circle"
                    ))
                } catch {
                    self.presentNotice(PanelNotice(
                        title: L10n.t("Could not export palette"),
                        body: error.localizedDescription,
                        symbol: "exclamationmark.triangle"
                    ))
                }
            }
        })
        if popover.isShown {
            popover.close()
        } else {
            showPendingPaletteSavePanel()
        }
    }

    private func showPendingPaletteSavePanel() {
        guard case let .closingPopover(panel, present) = paletteSave else { return }
        paletteSave = .presenting(panel)
        // Wait for both the popover's closing animation and menu tracking to finish.
        DispatchQueue.main.async { present() }
    }

    func pickColorFromHotKey() {
        pickColor(from: .hotkey)
    }

    private func pickColor(from source: ColorPickSource) {
        guard model.settings.isFeatureEnabled(.color),
              !isPickingColor,
              paletteSave == nil else { return }
        isPickingColor = true
        if popover.isShown {
            popover.close()
        }

        let previousApp = NSWorkspace.shared.frontmostApplication

        if case .hotkey = source {
            NSApp.activate()
        }

        sampler.sample { [weak self] color in
            guard let self else { return }
            self.isPickingColor = false

            switch source {
            case .pane:
                self.showColorPane()
            case .hotkey:
                self.paneState.pane = .panel
                self.syncContentSize()
            }

            guard let color else {
                if case .hotkey = source {
                    self.restoreFocus(to: previousApp)
                }
                return
            }

            self.chooseColor(color)

            if case .hotkey = source {
                self.toast.show(
                    color: color,
                    near: self.statusItem.button
                )
                self.restoreFocus(to: previousApp)
            }
        }
    }

    func chooseColor(_ color: BentoColor, pasteboard: NSPasteboard = .general) {
        model.color.select(color)
        copyCurrentColor(as: .hex, pasteboard: pasteboard)
    }

    func copyCurrentColor(as format: ColorCopyFormat, pasteboard: NSPasteboard = .general) {
        guard let color = model.color.current else { return }
        colorState.format = format
        pasteboard.clearContents()
        pasteboard.setString(format.text(for: color), forType: .string)
    }

    private func restoreFocus(to application: NSRunningApplication?) {
        guard let application,
              application.processIdentifier != ProcessInfo.processInfo.processIdentifier else {
            return
        }
        application.activate(options: [])
    }

    var debugIsPopoverShown: Bool {
        popover.isShown
    }

    var debugIsSettingsPane: Bool {
        paneState.pane == .settings
    }

    var debugIsColorPane: Bool {
        paneState.pane == .color
    }

    var debugToastFrame: NSRect? {
        toast.debugFrame
    }

    var debugToastIsVisible: Bool {
        toast.debugIsVisible
    }

    var debugNoticeToastFrame: NSRect? {
        noticeToast.debugFrame
    }

    var debugNoticeToastIsVisible: Bool {
        noticeToast.debugIsVisible
    }

    var debugPanelHasNotice: Bool {
        model.notice != nil
    }

    var debugHasStatusButton: Bool {
        statusItem.button != nil
    }

    var debugButtonWindow: NSWindow? {
        statusItem.button?.window
    }

    var debugPopoverSize: NSSize {
        popover.contentSize
    }

    var debugPopoverWindowFrame: NSRect? {
        popover.contentViewController?.view.window?.frame
    }

    var debugPopoverContentFrame: NSRect? {
        popover.contentViewController?.view.frame
    }

    var debugPositioningRect: NSRect {
        popover.positioningRect
    }

    var debugButtonBounds: NSRect {
        statusItem.button?.bounds ?? .zero
    }

    var debugStatusImageWidth: CGFloat {
        statusItem.button?.image?.size.width ?? 0
    }

    var debugPanelAppearanceName: NSAppearance.Name? {
        popover.contentViewController?.view.effectiveAppearance
            .bestMatch(from: [.darkAqua, .aqua])
    }

    func debugClosePopover() {
        popover.close()
    }

    var debugColorTab: ColorPaneTab? {
        debugIsColorPane ? colorState.tab : nil
    }

    var debugPaletteSavePanel: NSSavePanel? {
        guard case let .presenting(panel) = paletteSave else { return nil }
        return panel
    }

    func debugShowToast(_ color: BentoColor) {
        toast.show(color: color, near: statusItem.button)
    }

    func debugHideToast() {
        toast.hide()
    }

    func debugHideNoticeToast() {
        noticeToast.hide()
    }

    private func showContextMenu() {
        let menu = NSMenu()
        if model.settings.isFeatureEnabled(.color) {
            let colorItem = menu.addItem(
                withTitle: L10n.t("Pick Color…"),
                action: #selector(pickColorFromMenu),
                keyEquivalent: ""
            )
            colorItem.target = self
        }
        let settingsItem = menu.addItem(
            withTitle: L10n.t("Settings…"),
            action: #selector(openSettingsFromMenu),
            keyEquivalent: ","
        )
        settingsItem.target = self
        let setupItem = menu.addItem(
            withTitle: L10n.t("Setup…"),
            action: #selector(openSetupFromMenu),
            keyEquivalent: ""
        )
        setupItem.target = self
        if model.updater != nil {
            let updatesItem = menu.addItem(
                withTitle: L10n.t("Check for Updates…"),
                action: #selector(checkForUpdatesFromMenu),
                keyEquivalent: ""
            )
            updatesItem.target = self
        }
        let aboutItem = menu.addItem(
            withTitle: L10n.t("About Bento"),
            action: #selector(openAboutFromMenu),
            keyEquivalent: ""
        )
        aboutItem.target = self
        menu.addItem(.separator())
        menu.addItem(
            withTitle: L10n.t("Quit Bento"),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func openSettingsFromMenu() {
        // Let menu tracking finish before presenting the popover.
        DispatchQueue.main.async { [weak self] in
            self?.showSettings()
        }
    }

    @objc private func pickColorFromMenu() {
        // Let menu tracking finish before starting the system sampler.
        DispatchQueue.main.async { [weak self] in
            self?.pickColorFromHotKey()
        }
    }

    @objc private func openSetupFromMenu() {
        // Let menu tracking finish before presenting the setup window.
        DispatchQueue.main.async { [weak self] in
            self?.requestOpenSetup()
        }
    }

    @objc private func openAboutFromMenu() {
        // Let menu tracking finish before presenting the About window.
        DispatchQueue.main.async { [weak self] in
            self?.onOpenAbout?()
        }
    }

    @objc private func checkForUpdatesFromMenu() {
        // Let menu tracking finish before Sparkle presents its window.
        DispatchQueue.main.async { [weak self] in
            self?.model.updater?.checkForUpdates()
        }
    }
}
