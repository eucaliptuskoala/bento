import XCTest
@testable import BentoCore

final class PaletteExportTests: XCTestCase {
    func testCSSUsesValidUniqueNamesInPaletteOrder() {
        let entries = [
            entry("#C24A25", "Café / Ink"),
            entry("#4F6F4A", "cafe ink"),
            entry("#3E6F8E", "Café Ink 2"),
            entry("#101010", "*/ {}"),
            entry("#E8C67A"),
            entry("#123456", "12 accent")
        ]
        XCTAssertEqual(PaletteExport.css(entries), """
            :root {
              --color-cafe-ink: #C24A25; /* #C24A25 */
              --color-cafe-ink-2: #4F6F4A; /* #4F6F4A */
              --color-cafe-ink-2-2: #3E6F8E; /* #3E6F8E */
              --color-101010: #101010; /* #101010 */
              --color-e8c67a: #E8C67A; /* #E8C67A */
              --color-12-accent: #123456; /* #123456 */
            }

            """)
    }

    func testASEContainsAGroupAndNamedRGBSwatches() throws {
        let entries = [entry("#C24A25", "色 🎨"), entry("#4F6F4A")]
        var reader = ASEReader(bytes: Array(PaletteExport.ase(entries)))
        let magic = try reader.take(4)
        XCTAssertEqual(String(decoding: magic, as: UTF8.self), "ASEF")
        XCTAssertEqual(try reader.uint16(), 1)
        XCTAssertEqual(try reader.uint16(), 0)
        XCTAssertEqual(try reader.uint32(), 4)

        var group = try reader.block(type: 0xC001)
        XCTAssertEqual(try group.name(), "Bento Palette")
        XCTAssertTrue(group.isAtEnd)

        for entry in entries {
            var swatch = try reader.block(type: 1)
            XCTAssertEqual(try swatch.name(), entry.displayName)
            let mode = try swatch.take(4)
            XCTAssertEqual(String(decoding: mode, as: UTF8.self), "RGB ")
            let rgb = entry.color.srgb
            for expected in [rgb.red, rgb.green, rgb.blue] {
                XCTAssertEqual(Double(Float32(bitPattern: try swatch.uint32())), expected, accuracy: 0.000001)
            }
            XCTAssertEqual(try swatch.uint16(), 2)
            XCTAssertTrue(swatch.isAtEnd)
        }
        XCTAssertTrue(try reader.block(type: 0xC002).isAtEnd)
        XCTAssertTrue(reader.isAtEnd)
    }

    private func entry(_ hex: String, _ name: String? = nil) -> ColorEntry {
        ColorEntry(color: BentoColor(hex: hex)!, name: name)
    }

    private struct ASEReader {
        let bytes: [UInt8]
        private var offset = 0

        init(bytes: [UInt8]) { self.bytes = bytes }

        var isAtEnd: Bool { offset == bytes.count }

        mutating func take(_ count: Int) throws -> ArraySlice<UInt8> {
            let end = offset + count
            guard end <= bytes.count else { throw ReadError.badBlock }
            defer { offset = end }
            return bytes[offset..<end]
        }

        mutating func uint16() throws -> UInt16 {
            try take(2).reduce(UInt16(0)) { $0 << 8 | UInt16($1) }
        }

        mutating func uint32() throws -> UInt32 {
            try take(4).reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
        }

        mutating func block(type: UInt16) throws -> ASEReader {
            XCTAssertEqual(try uint16(), type)
            let length = Int(try uint32())
            return ASEReader(bytes: Array(try take(length)))
        }

        mutating func name() throws -> String {
            let units = Int(try uint16())
            guard units > 0 else { throw ReadError.badBlock }
            let characters = try (1..<units).map { _ in try uint16() }
            XCTAssertEqual(try uint16(), 0)
            return String(decoding: characters, as: UTF16.self)
        }

        private enum ReadError: Error { case badBlock }
    }
}
