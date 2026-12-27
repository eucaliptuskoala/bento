import AppKit
import BentoCore
import SwiftUI

struct AboutView: View {
    static let width: CGFloat = 360
    static let height: CGFloat = 340

    let onOpenSetup: () -> Void

    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "Development"
        let build = info?["CFBundleVersion"] as? String ?? "0"
        return L10n.format("Version %@ (%@)", version, build)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Bento")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Palette.ink)
                    Text(versionText)
                        .font(Typo.caption)
                        .foregroundStyle(Palette.secondary)
                }
                Spacer(minLength: 0)
            }

            Spacer().frame(height: 14)

            Text("One quiet menu bar app for focus, sleep, USB and color.")
                .font(Typo.caption)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)

            Spacer().frame(height: 12)
            Hairline()
            Spacer().frame(height: 12)

            VStack(alignment: .leading, spacing: 8) {
                Text("Privacy")
                    .font(Typo.body)
                    .foregroundStyle(Palette.ink)
                Text("Bento has no telemetry. The only network request is the Sparkle update check.")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Free software under the GNU General Public License v3.0.")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 12)

            HStack(spacing: 14) {
                ActionText(title: "Open Setup…", color: Palette.persimmon) {
                    onOpenSetup()
                }
                Spacer(minLength: 0)
            }
        }
        .padding(20)
        .frame(width: Self.width, height: Self.height, alignment: .topLeading)
        .background(surface)
    }

    private var surface: Color {
        switch Theme.style {
        case .native:
            return Color(nsColor: .windowBackgroundColor)
        case .bento:
            return Palette.paper
        }
    }
}

@MainActor
final class AboutWindowController: NSObject, NSWindowDelegate {
    private let onOpenSetup: () -> Void
    private var window: NSWindow?

    init(onOpenSetup: @escaping () -> Void) {
        self.onOpenSetup = onOpenSetup
        super.init()
    }

    var isVisible: Bool {
        window?.isVisible ?? false
    }

    func show() {
        if let window {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }

        let view = AboutView { [weak self] in
            self?.close()
            self?.onOpenSetup()
        }
        let hosting = NSHostingController(rootView: view)
        let window = NSWindow(
            contentRect: NSRect(
                x: 0,
                y: 0,
                width: AboutView.width,
                height: AboutView.height
            ),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = L10n.t("About Bento")
        window.contentViewController = hosting
        window.setContentSize(NSSize(width: AboutView.width, height: AboutView.height))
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
        window = nil
    }
}
