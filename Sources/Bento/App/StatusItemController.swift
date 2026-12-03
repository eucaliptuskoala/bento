import AppKit
import SwiftUI

@MainActor
final class StatusItemController: NSObject {
    private let model: AppModel
    private let statusItem: NSStatusItem
    private let popover = NSPopover()
    private let stablePopover: Bool

    private var refreshTask: Task<Void, Never>?
    private var lastKey: String?

    init(model: AppModel, stablePopover: Bool = false) {
        self.model = model
        self.stablePopover = stablePopover
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        configure()
        startRefreshing()
    }

    deinit {
        refreshTask?.cancel()
    }

    private func configure() {
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(handleClick)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        let hosting = NSHostingController(rootView: PanelView(model: model))
        hosting.view.frame = NSRect(x: 0, y: 0, width: 360, height: 560)
        popover.contentViewController = hosting
        popover.contentSize = NSSize(width: 360, height: 560)
        popover.behavior = stablePopover ? .applicationDefined : .transient
        popover.animates = true

        refresh(force: true)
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
        NSApp.activate()
        NotificationService.shared.requestAuthorization()

        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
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

    private func showContextMenu() {
        let menu = NSMenu()
        menu.addItem(withTitle: "About Bento", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Bento", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }
}
