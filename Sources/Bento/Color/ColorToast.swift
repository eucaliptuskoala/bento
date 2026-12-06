import AppKit
import BentoCore
import SwiftUI

@MainActor
final class ColorToastController {
    private var panel: NSPanel?
    private var hideTask: Task<Void, Never>?

    func show(color: BentoColor, near button: NSStatusBarButton?) {
        hide()

        let size = NSSize(width: 184, height: 50)
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.appearance = NSApp.appearance
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false

        let host = NSHostingView(rootView: ColorToastView(color: color))
        host.frame = NSRect(origin: .zero, size: size)
        panel.contentView = host

        panel.setFrameOrigin(origin(for: size, near: button))
        panel.orderFrontRegardless()
        self.panel = panel

        hideTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            guard !Task.isCancelled else { return }
            self?.hide()
        }
    }

    func hide() {
        hideTask?.cancel()
        hideTask = nil
        panel?.orderOut(nil)
        panel = nil
    }

    var debugFrame: NSRect? {
        panel?.frame
    }

    var debugIsVisible: Bool {
        panel?.isVisible ?? false
    }

    private func origin(for size: NSSize, near button: NSStatusBarButton?) -> NSPoint {
        let screen = button?.window?.screen ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        let anchor: NSRect
        if let button, let window = button.window {
            anchor = window.convertToScreen(button.convert(button.bounds, to: nil))
        } else {
            anchor = NSRect(
                x: visible.midX,
                y: visible.maxY,
                width: 0,
                height: 0
            )
        }

        let x = min(
            max(anchor.midX - size.width / 2, visible.minX + 8),
            visible.maxX - size.width - 8
        )
        let y = min(
            max(anchor.minY - size.height - 8, visible.minY + 8),
            visible.maxY - size.height - 8
        )
        return NSPoint(x: x, y: y)
    }
}

private struct ColorToastView: View {
    let color: BentoColor

    var body: some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(color.swiftUIColor)
                .frame(width: 30, height: 30)
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(Palette.hairline, lineWidth: 0.5)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(color.hex)
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Palette.ink)
                Text("copied")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.secondary)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .frame(width: 184, height: 50)
        .background(toastBackground)
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(Palette.hairline, lineWidth: 0.5)
        )
    }

    @ViewBuilder
    private var toastBackground: some View {
        if Theme.style == .native {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(.ultraThinMaterial)
        } else {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Palette.card)
        }
    }
}
