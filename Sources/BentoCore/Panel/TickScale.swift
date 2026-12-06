import Foundation

public enum TickScale {
    public static func minutes(forFraction fraction: Double) -> Int {
        let clamped = min(max(fraction, 0), 1)
        return Int((1 + clamped * 119).rounded())
    }
}
