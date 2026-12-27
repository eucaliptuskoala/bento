import AppKit
import BentoCore
import SwiftUI

@MainActor
final class SetupWindowController: NSObject, NSWindowDelegate {
    private let settings: SettingsStore
    private let notifications: NotificationService
    private var window: NSWindow?

    init(
        settings: SettingsStore,
        notifications: NotificationService? = nil
    ) {
        self.settings = settings
        self.notifications = notifications ?? .shared
        super.init()
    }

    var isVisible: Bool {
        window?.isVisible ?? false
    }

    var debugWindow: NSWindow? {
        window
    }

    func show() {
        if let window {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }

        let view = SetupView(
            settings: settings,
            notifications: notifications
        ) { [weak self] in
            self?.close()
        }
        let hosting = NSHostingController(rootView: view)

        let window = NSWindow(
            contentRect: NSRect(
                x: 0,
                y: 0,
                width: SetupView.width,
                height: SetupView.height
            ),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = L10n.t("Bento Setup")
        window.contentViewController = hosting
        window.setContentSize(NSSize(width: SetupView.width, height: SetupView.height))
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        window.standardWindowButton(.zoomButton)?.isHidden = true

        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func close() {
        window?.close()
    }

    func windowWillClose(_ notification: Notification) {
        settings.completeSetup()
        window = nil
    }
}
