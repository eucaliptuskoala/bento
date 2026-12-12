import Foundation

public enum PaletteExport {
    public static func css(_ entries: [ColorEntry]) -> String {
        var used = Set<String>()
        var lines = [":root {"]
        for entry in entries {
            let slug = (entry.name ?? "")
                .folding(options: [.diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
                .lowercased()
                .split { !$0.isASCII || !($0.isLetter || $0.isNumber) }
                .joined(separator: "-")
            let stem = slug.isEmpty ? entry.color.hex.dropFirst().lowercased() : slug
            let base = "--color-\(stem)"
            var name = base
            var suffix = 2
            while !used.insert(name).inserted {
                name = "\(base)-\(suffix)"
                suffix += 1
            }
            lines.append("  \(name): \(entry.color.hex); /* \(entry.color.hex) */")
        }
        lines.append("}\n")
        return lines.joined(separator: "\n")
    }

    public static func ase(_ entries: [ColorEntry]) -> Data {
        var result = Data("ASEF".utf8)
        result.appendBigEndian(UInt16(1)) // ASE version 1.0
        result.appendBigEndian(UInt16(0))
        result.appendBigEndian(UInt32(entries.count + 2)) // Group start and end
        result.appendASEBlock(0xC001, payload: aseName("Bento Palette"))

        for entry in entries {
            var payload = aseName(entry.displayName)
            payload.append(contentsOf: "RGB ".utf8)
            let rgb = entry.color.srgb
            for channel in [rgb.red, rgb.green, rgb.blue] {
                payload.appendBigEndian(Float32(channel).bitPattern)
            }
            payload.appendBigEndian(UInt16(2)) // Normal process color
            result.appendASEBlock(0x0001, payload: payload)
        }
        result.appendASEBlock(0xC002, payload: Data())
        return result
    }

    private static func aseName(_ name: String) -> Data {
        // The field has a 16-bit limit in code units, including the trailing NUL.
        let units = String(decoding: name.utf16.prefix(Int(UInt16.max) - 1), as: UTF16.self).utf16
        var data = Data()
        data.appendBigEndian(UInt16(units.count + 1))
        for unit in units { data.appendBigEndian(unit) }
        data.appendBigEndian(UInt16(0))
        return data
    }
}

private extension Data {
    mutating func appendBigEndian<Value: FixedWidthInteger>(_ value: Value) {
        var encoded = value.bigEndian
        Swift.withUnsafeBytes(of: &encoded) { append(contentsOf: $0) }
    }

    mutating func appendASEBlock(_ type: UInt16, payload: Data) {
        appendBigEndian(type)
        appendBigEndian(UInt32(payload.count))
        append(payload)
    }
}
