import BentoCore
import Foundation
import IOKit
import IOKit.usb

enum USBEnumerator {
    static func snapshot() -> [USBDevice] {
        assemble(records: collectRecords())
    }

    static func debugStats() -> (matched: Int, rootHubs: Int, visible: Int) {
        let records = collectRecords()
        let hidden = Set(records.values.filter(isRootHub).map(\.entryID))
        return (records.count, hidden.count, records.count - hidden.count)
    }

    private static func assemble(records: [UInt64: Record]) -> [USBDevice] {
        let hidden = Set(records.values.filter(isRootHub).map(\.entryID))
        let visible = records.filter { !hidden.contains($0.key) }

        var childrenByParent: [UInt64: [Record]] = [:]
        var roots: [Record] = []

        for record in visible.values {
            if let parent = record.ancestorIDs.first(where: { visible[$0] != nil }) {
                childrenByParent[parent, default: []].append(record)
            } else {
                roots.append(record)
            }
        }

        func build(_ record: Record, depth: Int) -> USBDevice {
            let children = depth > 8
                ? []
                : (childrenByParent[record.entryID] ?? [])
                    .sorted(by: sortRecords)
                    .map { build($0, depth: depth + 1) }
            return record.device(children: children)
        }

        return roots
            .sorted(by: sortRecords)
            .map { build($0, depth: 0) }
    }

    private static func collectRecords() -> [UInt64: Record] {
        var records: [UInt64: Record] = [:]

        for className in ["IOUSBHostDevice", "IOUSBDevice"] {
            guard let matching = IOServiceMatching(className) else { continue }
            var iterator: io_iterator_t = 0
            guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
                continue
            }
            defer { IOObjectRelease(iterator) }

            var entry = IOIteratorNext(iterator)
            while entry != 0 {
                if let record = read(entry) {
                    records[record.entryID] = record
                }
                IOObjectRelease(entry)
                entry = IOIteratorNext(iterator)
            }
        }

        return records
    }

    private static func sortRecords(_ lhs: Record, _ rhs: Record) -> Bool {
        let lhsHub = lhs.classCode == 9
        let rhsHub = rhs.classCode == 9
        if lhsHub != rhsHub { return lhsHub }
        if lhs.locationID != rhs.locationID {
            return (lhs.locationID ?? 0) < (rhs.locationID ?? 0)
        }
        return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
    }

    private static func read(_ entry: io_registry_entry_t) -> Record? {
        var entryID: UInt64 = 0
        guard IORegistryEntryGetRegistryEntryID(entry, &entryID) == KERN_SUCCESS else { return nil }

        let product = string(entry, "USB Product Name")
        let fallbackName = registryName(entry).flatMap { name -> String? in
            if name.hasPrefix("IOUSBHostDevice") || name.hasPrefix("IOUSBDevice") {
                return nil
            }
            return name
        }
        guard let name = product ?? fallbackName,
              !name.isEmpty
        else {
            return nil
        }

        return Record(
            entryID: entryID,
            ancestorIDs: ancestorIDs(of: entry),
            name: name,
            vendorName: string(entry, "USB Vendor Name"),
            serial: string(entry, "USB Serial Number"),
            vendorID: uint16(entry, "idVendor"),
            productID: uint16(entry, "idProduct"),
            locationID: uint32(entry, "locationID"),
            speed: integer(entry, "Device Speed"),
            classCode: integer(entry, "bDeviceClass") ?? 0,
            registryPath: registryPath(of: entry)
        )
    }

    private static func isRootHub(_ record: Record) -> Bool {
        guard record.classCode == 9, let location = record.locationID else { return false }
        return location & 0x00FF_FFFF == 0
    }

    private static func ancestorIDs(of entry: io_registry_entry_t) -> [UInt64] {
        var result: [UInt64] = []
        var parent: io_registry_entry_t = 0
        guard IORegistryEntryGetParentEntry(entry, kIOServicePlane, &parent) == KERN_SUCCESS else {
            return result
        }

        while parent != 0 {
            var id: UInt64 = 0
            if IORegistryEntryGetRegistryEntryID(parent, &id) == KERN_SUCCESS {
                result.append(id)
            }

            var next: io_registry_entry_t = 0
            let hasParent = IORegistryEntryGetParentEntry(parent, kIOServicePlane, &next) == KERN_SUCCESS
            IOObjectRelease(parent)
            parent = hasParent ? next : 0
        }

        return result
    }

    private static func registryPath(of entry: io_registry_entry_t) -> String? {
        guard let path = IORegistryEntryCopyPath(entry, kIOServicePlane) else {
            return nil
        }
        return path.takeRetainedValue() as String
    }

    private static func registryName(_ entry: io_registry_entry_t) -> String? {
        var buffer = [CChar](repeating: 0, count: 128)
        guard IORegistryEntryGetName(entry, &buffer) == KERN_SUCCESS else { return nil }
        return String(cString: buffer)
    }

    private static func string(_ entry: io_registry_entry_t, _ key: String) -> String? {
        guard let value = property(entry, key) as? String else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func integer(_ entry: io_registry_entry_t, _ key: String) -> Int? {
        (property(entry, key) as? NSNumber)?.intValue
    }

    private static func uint16(_ entry: io_registry_entry_t, _ key: String) -> UInt16? {
        (property(entry, key) as? NSNumber).map { UInt16(truncatingIfNeeded: $0.intValue) }
    }

    private static func uint32(_ entry: io_registry_entry_t, _ key: String) -> UInt32? {
        (property(entry, key) as? NSNumber).map { UInt32(truncatingIfNeeded: $0.intValue) }
    }

    private static func property(_ entry: io_registry_entry_t, _ key: String) -> CFTypeRef? {
        IORegistryEntryCreateCFProperty(
            entry,
            key as CFString,
            kCFAllocatorDefault,
            0
        )?.takeRetainedValue()
    }
}

private struct Record {
    let entryID: UInt64
    let ancestorIDs: [UInt64]
    let name: String
    let vendorName: String?
    let serial: String?
    let vendorID: UInt16?
    let productID: UInt16?
    let locationID: UInt32?
    let speed: Int?
    let classCode: Int
    let registryPath: String?

    var deviceID: String {
        if let locationID, locationID != 0 {
            return String(format: "usb-%08X", locationID)
        }
        return "usb-entry-\(entryID)"
    }

    var category: String {
        Category.name(for: name, classCode: classCode, isHub: classCode == 9)
    }

    var symbol: String {
        Category.symbol(for: name, classCode: classCode, isHub: classCode == 9)
    }

    var badge: String? {
        guard let speed else { return nil }
        switch speed {
        case 0: return "USB 1 · 1.5M"
        case 1: return "USB 1 · 12M"
        case 2: return "USB 2 · 480M"
        case 3: return "USB 3 · 5G"
        case 4: return "USB 3 · 10G"
        case 5: return "USB 3 · 20G"
        default: return nil
        }
    }

    var speedDetail: String? {
        guard let speed else { return nil }
        switch speed {
        case 0: return "1.5 Mbps"
        case 1: return "12 Mbps"
        case 2: return "480 Mbps"
        case 3: return "5 Gbps"
        case 4: return "10 Gbps"
        case 5: return "20 Gbps"
        default: return nil
        }
    }

    func device(children: [USBDevice]) -> USBDevice {
        var details: [USBDevice.Detail] = []
        if let vendorName {
            details.append(.init(label: L10n.t("Vendor"), value: vendorName))
        }
        if let vendorID, let productID, vendorID != 0 || productID != 0 {
            details.append(.init(
                label: L10n.t("IDs"),
                value: String(format: "0x%04X : 0x%04X", vendorID, productID)
            ))
        }
        if let serial {
            details.append(.init(label: L10n.t("Serial"), value: serial))
        }
        if let speedDetail {
            details.append(.init(label: L10n.t("Speed"), value: speedDetail))
        }
        if let locationID {
            details.append(.init(
                label: L10n.t("Location"),
                value: String(format: "0x%08X", locationID)
            ))
        }

        let subtitle: String
        if classCode == 9 {
            subtitle = children.isEmpty
                ? L10n.t("Hub")
                : L10n.count("usb.hubWithPorts", children.count)
        } else {
            subtitle = L10n.t(category)
        }

        return USBDevice(
            id: deviceID,
            name: name,
            subtitle: subtitle,
            symbol: symbol,
            badge: badge,
            isHub: classCode == 9,
            children: children,
            details: details,
            registryPath: registryPath
        )
    }
}

private enum Category {
    static func name(for name: String, classCode: Int, isHub: Bool) -> String {
        if isHub { return "Hub" }
        let lower = name.lowercased()

        if lower.contains("keyboard") { return "Keyboard" }
        if lower.contains("trackpad") { return "Trackpad" }
        if lower.contains("mouse") { return "Mouse" }
        if lower.contains("headset") || lower.contains("headphone") { return "Headphones" }
        if lower.contains("microphone") || lower.contains("mic") { return "Microphone" }
        if lower.contains("audio") || lower.contains("speaker") || lower.contains("dac") {
            return "Audio"
        }
        if lower.contains("ssd") || lower.contains("drive") || lower.contains("disk")
            || lower.contains("storage") || lower.contains("flash") {
            return "Storage"
        }
        if lower.contains("iphone") { return "iPhone" }
        if lower.contains("ipad") { return "iPad" }
        if lower.contains("android") || lower.contains("pixel") { return "Phone" }
        if lower.contains("camera") || lower.contains("webcam") { return "Camera" }
        if lower.contains("ethernet") || lower.contains("network") { return "Network" }
        if lower.contains("printer") { return "Printer" }
        if lower.contains("reader") { return "Card Reader" }
        if lower.contains("dock") { return "Dock" }

        switch classCode {
        case 0x01: return "Audio"
        case 0x02, 0x0A: return "Network"
        case 0x03: return "Input"
        case 0x06: return "Camera"
        case 0x07: return "Printer"
        case 0x08: return "Storage"
        case 0x0E: return "Video"
        case 0x11: return "Display"
        case 0xE0: return "Wireless"
        default: return "Device"
        }
    }

    static func symbol(for name: String, classCode: Int, isHub: Bool) -> String {
        if isHub { return "square.grid.2x2" }
        let lower = name.lowercased()

        if lower.contains("keyboard") { return "keyboard" }
        if lower.contains("trackpad") { return "trackpad" }
        if lower.contains("mouse") { return "computermouse" }
        if lower.contains("headset") || lower.contains("headphone") { return "headphones" }
        if lower.contains("microphone") || lower.contains("mic") { return "mic" }
        if lower.contains("audio") || lower.contains("speaker") || lower.contains("dac") {
            return "waveform"
        }
        if lower.contains("ssd") || lower.contains("drive") || lower.contains("disk")
            || lower.contains("storage") || lower.contains("flash") {
            return "externaldrive"
        }
        if lower.contains("iphone") || lower.contains("android") || lower.contains("pixel")
            || lower.contains("phone") {
            return "iphone"
        }
        if lower.contains("ipad") { return "ipad" }
        if lower.contains("camera") || lower.contains("webcam") { return "camera" }
        if lower.contains("ethernet") || lower.contains("network") { return "network" }
        if lower.contains("printer") { return "printer" }
        if lower.contains("reader") { return "sdcard" }
        if lower.contains("dock") { return "square.stack.3d.up" }

        switch classCode {
        case 0x01: return "waveform"
        case 0x02, 0x0A: return "network"
        case 0x03: return "keyboard"
        case 0x06: return "camera"
        case 0x07: return "printer"
        case 0x08: return "externaldrive"
        case 0x0E: return "video"
        case 0x11: return "display"
        case 0xE0: return "wifi"
        default: return "cable.connector"
        }
    }
}
