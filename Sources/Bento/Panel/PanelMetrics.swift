import CoreGraphics

enum PanelMetrics {
    static let width: CGFloat = 344
    static let baseHeight: CGFloat = 352
    static let emptyStateHeight: CGFloat = 40
    static let deviceRowHeight: CGFloat = 38
    static let deviceListPadding: CGFloat = 12
    static let maxDeviceListHeight: CGFloat = 166
    static let settingsHeight: CGFloat = 372

    @MainActor
    static func deviceListHeight(for model: AppModel) -> CGFloat {
        guard !model.usb.devices.isEmpty else { return emptyStateHeight }
        return min(rawDeviceListHeight(for: model), maxDeviceListHeight)
    }

    @MainActor
    static func devicesNeedScrolling(_ model: AppModel) -> Bool {
        guard !model.usb.devices.isEmpty else { return false }
        return rawDeviceListHeight(for: model) > maxDeviceListHeight + 0.5
    }

    @MainActor
    static func panelHeight(for model: AppModel) -> CGFloat {
        baseHeight + deviceListHeight(for: model)
    }

    @MainActor
    static func rawDeviceListHeight(for model: AppModel) -> CGFloat {
        var height = deviceListPadding
        for (index, device) in model.usb.devices.enumerated() {
            if index > 0 {
                height += 0.5
            }
            height += nodeHeight(device, model: model)
        }
        return height
    }

    @MainActor
    private static func nodeHeight(_ device: USBDevice, model: AppModel) -> CGFloat {
        var height = deviceRowHeight
        guard model.isExpanded(device.id) else { return height }

        for child in device.children {
            height += nodeHeight(child, model: model)
        }
        if !device.details.isEmpty {
            let count = CGFloat(device.details.count)
            height += count * 14 + max(0, count - 1) * 3 + 8
        }
        return height
    }
}
