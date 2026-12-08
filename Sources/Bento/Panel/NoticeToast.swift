import AppKit
import BentoCore
import SwiftUI

/// A small notification below the popover/status item used when macOS
/// notifications are denied or unavailable.
@MainActor
final class NoticeToastController {
    private var panel: NSPanel?
    private var hideTask: Task<Void, Never>?

    func show(notice: PanelNotice, anchor: NSRect) {
        hide()

        let size = NSSize(width: 272, height: 58)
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

        let host = NSHostingView(rootView: NoticeToastView(notice: notice))
        host.frame = NSRect(origin: .zero, size: size)
        panel.contentView = host

        panel.setFrameOrigin(origin(for: size, anchor: anchor))
        panel.orderFrontRegardless()
        self.panel = panel

        hideTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 4_500_000_000)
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

    private func origin(for size: NSSize, anchor: NSRect) -> NSPoint {
        let screen = NSScreen.screens.first {
            $0.frame.contains(NSPoint(x: anchor.midX, y: anchor.midY))
        } ?? NSScreen.main
        let visible = screen?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        let anchorRect = anchor.width > 0
            ? anchor
            : NSRect(x: visible.midX, y: visible.maxY, width: 0, height: 0)

        let x = min(
            max(anchorRect.midX - size.width / 2, visible.minX + 8),
            visible.maxX - size.width - 8
        )
        let y = min(
            max(anchorRect.minY - size.height - 8, visible.minY + 8),
            visible.maxY - size.height - 8
        )
        return NSPoint(x: x, y: y)
    }
}

private struct NoticeToastView: View {
    let notice: PanelNotice

    var body: some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Palette.selection)
                .frame(width: 30, height: 30)
                .overlay(
                    Image(systemName: notice.symbol)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Palette.ink.opacity(0.8))
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(notice.title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                Text(notice.body)
                    .font(Typo.caption)
                    .foregroundStyle(Palette.secondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .frame(width: 272, height: 58)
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
