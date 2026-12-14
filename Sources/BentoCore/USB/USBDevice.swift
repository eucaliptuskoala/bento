import Foundation

public struct USBDevice: Identifiable, Equatable {
    public struct Detail: Identifiable, Equatable {
        public let label: String
        public let value: String

        public var id: String { label }

        public init(label: String, value: String) {
            self.label = label
            self.value = value
        }
    }

    public let id: String
    public var name: String
    public var subtitle: String
    public var symbol: String
    public var badge: String?
    public var isHub: Bool
    public var children: [USBDevice]
    public var details: [Detail]
    /// IO-registry path of the USB device node, used to match mounted volumes.
    public var registryPath: String?

    public var isExpandable: Bool {
        !children.isEmpty || !details.isEmpty
    }

    public init(
        id: String,
        name: String,
        subtitle: String,
        symbol: String,
        badge: String? = nil,
        isHub: Bool = false,
        children: [USBDevice] = [],
        details: [Detail] = [],
        registryPath: String? = nil
    ) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.symbol = symbol
        self.badge = badge
        self.isHub = isHub
        self.children = children
        self.details = details
        self.registryPath = registryPath
    }
}

extension USBDevice {
    public static let mockSSDRegistryPath =
        "IOService:/BentoMock/usb-hub/PortableSSD"

    public static let mock: [USBDevice] = [
        USBDevice(
            id: "keyboard",
            name: "MX Keys",
            subtitle: L10n.t("Keyboard"),
            symbol: "keyboard",
            badge: "USB 2 · 480M",
            details: [
                .init(label: L10n.t("Vendor"), value: "Logitech"),
                .init(label: L10n.t("IDs"), value: "0x046D : 0xC548"),
                .init(label: L10n.t("Serial"), value: "A1B2C3D4"),
                .init(label: L10n.t("Location"), value: "0x03100000")
            ]
        ),
        USBDevice(
            id: "hub",
            name: "USB-C Hub",
            subtitle: L10n.count("usb.hubWithPorts", 4),
            symbol: "square.grid.2x2",
            badge: "USB 3 · 5G",
            isHub: true,
            children: [
                USBDevice(
                    id: "ssd",
                    name: "Portable SSD",
                    subtitle: L10n.t("Storage"),
                    symbol: "externaldrive",
                    badge: "USB 3 · 5G",
                    details: [
                        .init(label: L10n.t("Vendor"), value: "Samsung"),
                        .init(label: L10n.t("IDs"), value: "0x04E8 : 0x61F5"),
                        .init(label: L10n.t("Serial"), value: "S5YLNF0R"),
                        .init(label: L10n.t("Location"), value: "0x03200000")
                    ],
                    registryPath: mockSSDRegistryPath
                ),
                USBDevice(
                    id: "ethernet",
                    name: "Ethernet",
                    subtitle: L10n.t("Network"),
                    symbol: "network",
                    badge: "USB 3 · 5G"
                )
            ]
        ),
        USBDevice(
            id: "audio",
            name: "Scarlett 2i2",
            subtitle: L10n.t("Audio"),
            symbol: "waveform",
            badge: "USB 2 · 480M",
            details: [
                .init(label: L10n.t("Vendor"), value: "Focusrite"),
                .init(label: L10n.t("IDs"), value: "0x1235 : 0x8210"),
                .init(label: L10n.t("Serial"), value: "F2A9C1"),
                .init(label: L10n.t("Location"), value: "0x03300000")
            ]
        )
    ]
}
