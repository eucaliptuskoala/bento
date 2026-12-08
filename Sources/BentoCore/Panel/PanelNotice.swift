import Foundation

/// A transient message shown inside the panel when a system notification is
/// unavailable.
public struct PanelNotice: Identifiable, Equatable {
    public let id: UUID
    public let title: String
    public let body: String
    public let symbol: String

    public init(
        id: UUID = UUID(),
        title: String,
        body: String,
        symbol: String
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.symbol = symbol
    }
}
