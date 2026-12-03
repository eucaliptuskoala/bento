import AppKit
import SwiftUI

@MainActor
final class StatusItemController: NSObject, NSPopoverDelegate {
    private let model: AppModel
    private let statusItem: NSStatusItem
    private let popover = NSPopover()
    private let stablePopover: Bool

    private var refreshTask: Task<Void, Never>?
    private var lastKey: String?
    private var settingsWindowController: SettingsWindowController?

    init(model: AppModel, stablePopover: Bool = false) {
        self.model = model
        self.stablePopover = stablePopover
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        configure()
        observeSpaces()
        model.onLayoutChange = { [weak self] in
            self?.syncContentSize()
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

        let root = PanelView(model: model, onOpenSettings: { [weak self] in
            self?.openSettings()
        })
        let hosting = NSHostingController(rootView: root)
        let size = currentContentSize
        hosting.view.frame = NSRect(origin: .zero, size: size)
        popover.contentViewController = hosting
        popover.contentSize = size
        popover.behavior = stablePopover ? .applicationDefined : .transient
        popover.animates = true
        popover.delegate = self

        refresh(force: true)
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
        popover.performClose(nil)
    }

    func popoverDidClose(_ notification: Notification) {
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
        NSSize(
            width: PanelMetrics.width,
            height: PanelMetrics.panelHeight(for: model)
        )
    }

    private func syncContentSize() {
        let size = currentContentSize
        let changed = abs(popover.contentSize.width - size.width) > 0.5
            || abs(popover.contentSize.height - size.height) > 0.5
        guard changed else { return }

        popover.contentSize = size
        popover.contentViewController?.view.frame = NSRect(origin: .zero, size: size)
    }

    @objc private func handleClick() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showContextMenu()
            return
        }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            show()
        }
    }

    func show() {
        guard let button = statusItem.button, !popover.isShown else { return }
        syncContentSize()
        NSApp.activate()
        NotificationService.shared.requestAuthorization()

        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    private func openSettings() {
        if popover.isShown {
            popover.performClose(nil)
        }
        if settingsWindowController == nil {
            settingsWindowController = SettingsWindowController(settings: model.settings)
        }
        settingsWindowController?.present()
    }

    var debugIsPopoverShown: Bool {
        popover.isShown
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

    var debugPositioningRect: NSRect {
        popover.positioningRect
    }

    var debugButtonBounds: NSRect {
        statusItem.button?.bounds ?? .zero
    }

    var debugStatusImageWidth: CGFloat {
        statusItem.button?.image?.size.width ?? 0
    }

    func debugClosePopover() {
        popover.performClose(nil)
    }

    private func showContextMenu() {
        let menu = NSMenu()
        let settingsItem = menu.addItem(
            withTitle: "Settings…",
            action: #selector(openSettingsFromMenu),
            keyEquivalent: ","
        )
        settingsItem.target = self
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
        openSettings()
    }
}
