import BentoCore
import SwiftUI

struct DevicesSection: View {
    let model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header

            if model.usb.devices.isEmpty {
                emptyState
            } else {
                deviceList
            }
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("DEVICES")
                .font(Typo.section)
                .tracking(Typo.sectionTracking)
                .foregroundStyle(Palette.secondary)

            Spacer(minLength: 0)

            Text(model.usb.summary)
                .font(Typo.small)
                .foregroundStyle(Palette.secondary)
                .lineLimit(1)

            if model.hasEjectableVolumes {
                if model.isEjectingAny {
                    Text("ejecting…")
                        .font(Typo.small)
                        .foregroundStyle(Palette.secondary)
                } else {
                    ActionText(title: "eject all", color: Palette.persimmon) {
                        Task { await model.ejectAll() }
                    }
                    .accessibilityLabel(L10n.t("Eject all USB storage devices"))
                }
            }
        }
    }

    private var deviceList: some View {
        let height = PanelMetrics.deviceListHeight(for: model)
        let scrolls = PanelMetrics.devicesNeedScrolling(model)

        return Group {
            if scrolls {
                ScrollView(.vertical) {
                    rows
                }
                .scrollIndicators(.never)
                .frame(height: height)
            } else {
                rows
                    .frame(height: height, alignment: .top)
            }
        }
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Palette.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Palette.hairline, lineWidth: 0.5)
        )
    }

    private var rows: some View {
        VStack(spacing: 0) {
            ForEach(Array(model.usb.devices.enumerated()), id: \.element.id) { index, device in
                if index > 0 {
                    Hairline()
                        .padding(.leading, 42)
                }
                DeviceNode(device: device, depth: 0, model: model)
            }
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
    }

    private var emptyState: some View {
        Text("No USB devices connected")
            .font(Typo.small)
            .foregroundStyle(Palette.secondary)
            .frame(maxWidth: .infinity)
            .frame(height: PanelMetrics.emptyStateHeight)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(
                        Palette.hairline,
                        style: StrokeStyle(lineWidth: 0.5, dash: [4, 4])
                    )
            )
    }
}

private struct EjectButton: View {
    let deviceName: String
    let action: () -> Void

    @StateObject private var hover = HoverState()

    var body: some View {
        Button(action: action) {
            Image(systemName: "eject")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(hover.isHovering ? Palette.persimmon : Palette.secondary)
                .frame(width: 20, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover.isHovering = $0 }
        .help(L10n.format("Eject %@", deviceName))
        .accessibilityLabel(L10n.format("Eject %@", deviceName))
    }
}

private struct DeviceNode: View {
    let device: USBDevice
    let depth: Int
    let model: AppModel

    @StateObject private var hover = HoverState()

    private var isExpanded: Bool {
        model.isExpanded(device.id)
    }

    var body: some View {
        VStack(spacing: 0) {
            row
            if isExpanded {
                if !device.children.isEmpty {
                    ForEach(device.children) { child in
                        DeviceNode(device: child, depth: depth + 1, model: model)
                    }
                }
                if !device.details.isEmpty {
                    details
                }
            }
        }
    }

    private var row: some View {
        HStack(spacing: 10) {
            IconTile(symbol: device.symbol)

            VStack(alignment: .leading, spacing: 1) {
                Text(device.name)
                    .font(Typo.body)
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                Text(device.subtitle)
                    .font(Typo.caption)
                    .foregroundStyle(Palette.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            if model.isEjecting(deviceID: device.id) {
                ProgressView()
                    .controlSize(.mini)
                    .frame(width: 20, height: 20)
            } else if model.canEject(deviceID: device.id) {
                EjectButton(deviceName: device.name) {
                    Task { await model.eject(deviceID: device.id) }
                }
            }

            if let badge = device.badge {
                Badge(text: badge)
            }

            if device.isExpandable {
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Palette.secondary)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    .frame(width: 12)
            }
        }
        .padding(.leading, 10 + CGFloat(depth) * 22)
        .padding(.trailing, 10)
        .frame(height: 38)
        .contentShape(Rectangle())
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(hover.isHovering && device.isExpandable ? Palette.selection.opacity(0.6) : Color.clear)
        )
        .onHover { hover.isHovering = $0 }
        .onTapGesture {
            guard device.isExpandable else { return }
            withAnimation(.snappy(duration: 0.2)) {
                model.toggleExpansion(device.id)
            }
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 3) {
            ForEach(device.details) { detail in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(detail.label)
                        .font(Typo.caption)
                        .foregroundStyle(Palette.secondary)
                        .frame(width: 58, alignment: .leading)
                    Text(detail.value)
                        .font(Typo.monoSmall)
                        .foregroundStyle(Palette.ink.opacity(0.8))
                        .textSelection(.enabled)
                        .lineLimit(1)
                }
            }
        }
        .padding(.leading, 42 + CGFloat(depth) * 22)
        .padding(.trailing, 10)
        .padding(.bottom, 8)
    }
}
