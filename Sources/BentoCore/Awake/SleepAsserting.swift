import Foundation

public protocol SleepAsserting: AnyObject {
    var isActive: Bool { get }
    @discardableResult
    func acquire(reason: String) -> Bool
    func release()
}

/// Used by previews and tests where a real IOPM assertion is unnecessary.
public final class NoopSleepAssertion: SleepAsserting {
    private var active = false

    public init() {}

    public var isActive: Bool {
        active
    }

    @discardableResult
    public func acquire(reason: String) -> Bool {
        active = true
        return true
    }

    public func release() {
        active = false
    }
}
