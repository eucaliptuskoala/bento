/// WCAG 2.2 text contrast (success criteria 1.4.3 and 1.4.6).
public enum ContrastRequirement {
    case aaNormal, aaLarge, aaaNormal, aaaLarge

    public var minimumRatio: Double {
        switch self {
        case .aaLarge: return 3
        case .aaNormal, .aaaLarge: return 4.5
        case .aaaNormal: return 7
        }
    }

    public func isMet(by ratio: Double) -> Bool {
        ratio >= minimumRatio
    }
}
