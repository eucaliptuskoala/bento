import BentoCore
import SwiftUI

enum SettingsLayout {
    static let headerHeight: CGFloat = 18
    static let headerGap: CGFloat = 8
    static let contentWidth = PanelMetrics.width - PanelMetrics.padding * 2
    static let contentHeight = PanelMetrics.settingsHeight
        - PanelMetrics.padding * 2
        - headerHeight
        - headerGap
}

struct SettingsPaneView: View {
    @ObservedObject var settings: SettingsStore
    let loginItem: LoginItemModel?
    let updater: UpdaterSettingsModel?
    @ObservedObject var notifications: NotificationService
    var onOpenSetup: () -> Void = {}
    var onResetBento: () -> Void = {}
    let onBack: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .frame(height: SettingsLayout.headerHeight)

            Spacer().frame(height: SettingsLayout.headerGap)

            ScrollView(.vertical, showsIndicators: false) {
                SettingsView(
                    settings: settings,
                    loginItem: loginItem,
                    updater: updater,
                    notifications: notifications,
                    onOpenSetup: onOpenSetup,
                    onResetBento: onResetBento
                )
                .frame(width: SettingsLayout.contentWidth, alignment: .topLeading)
                .padding(.bottom, 1)
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: .infinity)
            .id(settings.activeSettingsPage)
        }
        .padding(PanelMetrics.padding)
        .frame(
            width: PanelMetrics.width,
            height: PanelMetrics.settingsHeight,
            alignment: .topLeading
        )
        .background(BentoSurface())
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 8) {
            if let title = settings.activeSettingsPage.title {
                Text(L10n.t(title))
                    .font(Typo.section)
                    .tracking(Typo.sectionTracking)
                    .foregroundStyle(Palette.secondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                SettingsBackButton {
                    settings.activeSettingsPage = .overview
                }
            } else {
                SectionHeader("SETTINGS")
                Spacer(minLength: 0)
                SettingsBackButton {
                    onBack()
                }
            }
        }
    }
}

struct SettingsBackButton: View {
    let action: () -> Void
    @StateObject private var hover = HoverState()

    var body: some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 8, weight: .semibold))
                Text(L10n.t("back"))
                    .font(Typo.action)
            }
            .foregroundStyle(hover.isHovering ? Palette.accent : Palette.secondary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover.isHovering = $0 }
        .accessibilityLabel(L10n.t("back"))
    }
}

struct SettingsOverviewView: View {
    @ObservedObject var settings: SettingsStore

    private var pages: [SettingsPage] {
        SettingsPage.allCases.filter { $0 != .overview }
    }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(pages.enumerated()), id: \.element) { index, page in
                if index > 0 {
                    Hairline()
                }
                SettingsOverviewRow(page: page) {
                    settings.activeSettingsPage = page
                }
            }
        }
    }
}

private struct SettingsOverviewRow: View {
    let page: SettingsPage
    let action: () -> Void
    @StateObject private var hover = HoverState()

    private var title: String {
        page.title ?? ""
    }

    private var summary: String {
        switch page {
        case .overview:
            return ""
        case .appearance:
            return L10n.t("Style, theme and presets.")
        case .focusBreaks:
            return L10n.t("Presets, breaks and sound.")
        case .modules:
            return L10n.t("Choose what Bento shows.")
        case .shortcuts:
            return L10n.t("Global keys for focus and color.")
        case .system:
            return L10n.t("Startup, language and updates.")
        case .aboutReset:
            return L10n.t("Setup, version and reset.")
        }
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.t(title))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Palette.ink)
                    Text(summary)
                        .font(Typo.caption)
                        .foregroundStyle(Palette.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Palette.secondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(hover.isHovering ? Palette.selection : Color.clear)
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hover.isHovering = $0 }
    }
}
