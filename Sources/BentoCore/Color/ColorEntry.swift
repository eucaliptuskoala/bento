import Foundation

public struct ColorEntry: Identifiable, Equatable, Codable, Sendable {
    public static let maxNameLength = 40

    public let id: UUID
    public let color: BentoColor
    public let name: String?

    public var displayName: String { name ?? color.hex }

    public init(id: UUID = UUID(), color: BentoColor, name: String? = nil) {
        self.id = id
        self.color = color
        let singleLine = (name ?? "")
            .replacingOccurrences(of: "\0", with: " ")
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        let trimmed = String(singleLine.prefix(Self.maxNameLength))
            .trimmingCharacters(in: .whitespaces)
        self.name = trimmed.isEmpty ? nil : trimmed
    }
}
