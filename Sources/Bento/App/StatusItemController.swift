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
}

struct PaneHostView: View {
    let model: AppModel
    @ObservedObject var settings: SettingsStore
    @ObservedObject var paneState: PaneState
    let onOpenSettings: () -> Void
    let onOpenColor: () -> Void
    let onBack: () -> Void
    let onPickColor: () -> Void
    let onCopy: (String) -> Void
    let onChooseColor: (BentoColor) -> Void
    let onClearRecents: () -> Void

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
                    onBack: onBack
                )
            case .color:
                ColorPaneView(
                    model: model.color,
                    onBack: onBack,
                    onPick: onPickColor,
                    onCopy: onCopy,
                    onChooseColor: onChooseColor,
                    onClearRecents: onClearRecents
                )
            }
        }
        // Palette and Typography are global statics, so rebuild the subtree
        // whenever the visual style or theme can change.
        .environment(\.glassOpacity, settings.glassOpacity)
        .id(VisualIdentity(style: settings.appearance, theme: settings.theme))
    }
}

@MainActor
final class StatusItemController: NSObject, NSPopoverDelegate {
    private enum ColorPickSource {
        case pane
        case hotkey
    }

    private let model: AppModel
    private let statusItem: NSStatusItem
    private let popover = NSPopover()
    private let stablePopover: Bool
    private let animatesPopover: Bool
    private let paneState = PaneState()
    private let sampler = ScreenColorSampler()
    private let toast = ColorToastController()
    private let noticeToast = NoticeToastController()

    private var refreshTask: Task<Void, Never>?
    private var noticeTask: Task<Void, Never>?
    private var lastKey: String?
    private var isPickingColor = false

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
            onOpenSettings: { [weak self] in
                self?.showSettings()
            },
            onOpenColor: { [weak self] in
                self?.showColorPane()
            },
            onBack: { [weak self] in
                self?.showPanel()
            },
            onPickColor: { [weak self] in
                self?.pickColor(from: .pane)
            },
            onCopy: { [weak self] text in
                self?.copyToPasteboard(text)
            },
            onChooseColor: { [weak self] color in
                guard let self else { return }
                self.model.color.select(color)
                self.copyToPasteboard(color.hex)
            },
            onClearRecents: { [weak self] in
                self?.model.color.clearHistory()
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

        if engine.isRunning || engine.isPaused {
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
                ? "Focus — \(engine.timeText)"
                : "Break — \(engine.timeText)"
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
        guard let button = statusItem.button, !popover.isShown else { return }
        model.refreshVolumes()
        noticeToast.hide()
        syncContentSize()
        NSApp.activate()
        NotificationService.shared.requestAuthorization()

        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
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
            noticeToast.show(notice: notice, anchor: noticeAnchor)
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

    func showColorPane() {
        paneState.pane = .color
        syncContentSize()
        if !popover.isShown {
            show()
        }
    }

    func pickColorFromHotKey() {
        pickColor(from: .hotkey)
    }

    private func pickColor(from source: ColorPickSource) {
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

            self.model.color.select(color)
            self.copyToPasteboard(color.hex)

            if case .hotkey = source {
                self.toast.show(color: color, near: self.statusItem.button)
                self.restoreFocus(to: previousApp)
            }
        }
    }

    func copyToPasteboard(_ text: String, pasteboard: NSPasteboard = .general) {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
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

    func debugShowColorPane() {
        showColorPane()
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
        let colorItem = menu.addItem(
            withTitle: "Pick Color…",
            action: #selector(pickColorFromMenu),
            keyEquivalent: ""
        )
        colorItem.target = self
        let settingsItem = menu.addItem(
            withTitle: "Settings…",
            action: #selector(openSettingsFromMenu),
            keyEquivalent: ","
        )
        settingsItem.target = self
        if model.updater != nil {
            let updatesItem = menu.addItem(
                withTitle: "Check for Updates…",
                action: #selector(checkForUpdatesFromMenu),
                keyEquivalent: ""
            )
            updatesItem.target = self
        }
        menu.addItem(
            withTitle: "About Bento",
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
            keyEquivalent: ""
        )
        menu.addItem(.separator())
        menu.addItem(
            withTitle: "Quit Bento",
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

    @objc private func checkForUpdatesFromMenu() {
        // Let menu tracking finish before Sparkle presents its window.
        DispatchQueue.main.async { [weak self] in
            self?.model.updater?.checkForUpdates()
        }
    }
}
