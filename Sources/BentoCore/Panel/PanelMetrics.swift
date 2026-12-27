import CoreGraphics

public enum PanelMetrics {
    public static let width: CGFloat = 312
    public static let padding: CGFloat = 12
    public static let baseHeight: CGFloat = 328
    public static let emptyStateHeight: CGFloat = 40
    public static let deviceRowHeight: CGFloat = 38
    public static let deviceListPadding: CGFloat = 12
    public static let maxDeviceListHeight: CGFloat = 166
    public static let settingsHeight: CGFloat = 368
    public static let colorHeight: CGFloat = 368
    public static let noticeHeight: CGFloat = 56

    // Section heights used to keep the panel snug when a module is disabled.
    // With all four modules enabled they sum to the original 368 pt layout.
    public static let footerHeight: CGFloat = 18
    public static let minFooterGap: CGFloat = 8
    public static let focusSectionHeight: CGFloat = 141
    public static let awakeSectionHeight: CGFloat = 66
    public static let devicesHeaderHeight: CGFloat = 22
    public static let sectionSeparatorHeight: CGFloat = 24.5

    @MainActor
    public static func deviceListHeight(for model: AppModel) -> CGFloat {
        guard !model.usb.devices.isEmpty else { return emptyStateHeight }
        return min(rawDeviceListHeight(for: model), maxDeviceListHeight)
    }

    @MainActor
    public static func devicesNeedScrolling(_ model: AppModel) -> Bool {
        guard model.settings.isFeatureEnabled(.devices),
              !model.usb.devices.isEmpty else { return false }
        return rawDeviceListHeight(for: model) > maxDeviceListHeight + 0.5
    }

    @MainActor
    public static func panelHeight(for model: AppModel) -> CGFloat {
        let features = model.settings.enabledFeatures
        let showsFocus = features.contains(.focus)
        let showsAwake = features.contains(.awake)
        let showsDevices = features.contains(.devices)
        let visibleModules = [showsFocus, showsAwake, showsDevices]
            .filter { $0 }
            .count

        var height = padding * 2 + footerHeight + minFooterGap
        if showsFocus {
            height += focusSectionHeight
        }
        if showsAwake {
            height += awakeSectionHeight
        }
        if showsDevices {
            height += devicesHeaderHeight + deviceListHeight(for: model)
        }
        if visibleModules > 1 {
            height += sectionSeparatorHeight * CGFloat(visibleModules - 1)
        }
        if model.notice != nil {
            height += noticeHeight
        }
        return height
    }

    @MainActor
    public static func rawDeviceListHeight(for model: AppModel) -> CGFloat {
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
