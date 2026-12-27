import AppKit
import BentoCore
import SwiftUI

struct FooterView: View {
    var showsColor: Bool = true
    var onOpenSettings: (() -> Void)?
    var onOpenColor: (() -> Void)?

    var body: some View {
        HStack(spacing: 7) {
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(Palette.persimmon)
                .frame(width: 7, height: 7)

            Text("BENTO")
                .font(.system(size: 9, weight: .semibold))
                .tracking(1.4)
                .foregroundStyle(Palette.secondary)

            Spacer()

            HStack(spacing: 4) {
                if showsColor {
                    ActionIcon(systemName: "eyedropper", help: "Color picker") {
                        onOpenColor?()
                    }
                }
                ActionIcon(systemName: "gearshape", help: "Settings") {
                    onOpenSettings?()
                }
                ActionIcon(systemName: "power", help: "Quit Bento") {
                    NSApp.terminate(nil)
                }
            }
        }
        .frame(height: 18)
    }
}

struct PanelView: View {
    let model: AppModel
    @ObservedObject var settings: SettingsStore
    var onOpenSettings: (() -> Void)?
    var onOpenColor: (() -> Void)?

    init(
        model: AppModel,
        onOpenSettings: (() -> Void)? = nil,
        onOpenColor: (() -> Void)? = nil
    ) {
        self.model = model
        self._settings = ObservedObject(wrappedValue: model.settings)
        self.onOpenSettings = onOpenSettings
        self.onOpenColor = onOpenColor
    }

    private var showsFocus: Bool { settings.isFeatureEnabled(.focus) }
    private var showsAwake: Bool { settings.isFeatureEnabled(.awake) }
    private var showsDevices: Bool { settings.isFeatureEnabled(.devices) }
    private var showsColor: Bool { settings.isFeatureEnabled(.color) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if showsFocus {
                FocusSection(engine: model.pomodoro, settings: settings)
            }

            if showsFocus && (showsAwake || showsDevices) {
                sectionSeparator
            }

            if showsAwake {
                AwakeSection(awake: model.awake)
            }

            if showsAwake && showsDevices {
                sectionSeparator
            }

            if showsDevices {
                DevicesSection(model: model)
            }

            if let notice = model.notice {
                Spacer().frame(height: 8)
                PanelNoticeBanner(notice: notice) {
                    model.clearNotice()
                }
            }

            Spacer(minLength: 8)

            FooterView(
                showsColor: showsColor,
                onOpenSettings: onOpenSettings,
                onOpenColor: onOpenColor
            )
        }
        .padding(PanelMetrics.padding)
        .frame(
            width: PanelMetrics.width,
            height: PanelMetrics.panelHeight(for: model),
            alignment: .topLeading
        )
        .background(BentoSurface())
    }

    private var sectionSeparator: some View {
        VStack(spacing: 0) {
            Spacer().frame(height: 12)
            Hairline()
            Spacer().frame(height: 12)
        }
    }
}

private struct PanelNoticeBanner: View {
    let notice: PanelNotice
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: notice.symbol)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Palette.persimmon)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 1) {
                Text(notice.title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                Text(notice.body)
                    .font(Typo.caption)
                    .foregroundStyle(Palette.secondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 4)

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Palette.secondary)
                    .frame(width: 18, height: 18)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.t("Dismiss notification"))
        }
        .padding(.horizontal, 10)
        .frame(height: 48)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Palette.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Palette.hairline, lineWidth: 0.5)
        )
    }
}
