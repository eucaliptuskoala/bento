import Foundation

/// Optional modules that can be shown in the panel and configured during
/// first-run setup or later in Settings.
public enum AppFeature: String, CaseIterable, Identifiable, Codable, Sendable {
    case focus
    case awake
    case devices
    case color

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .focus: return "Focus"
        case .awake: return "Awake"
        case .devices: return "Devices"
        case .color: return "Color"
        }
    }

    public var summary: String {
        switch self {
        case .focus: return "Pomodoro timer, breaks and presets."
        case .awake: return "Keep the Mac awake for a chosen time."
        case .devices: return "USB devices, hubs and safe eject."
        case .color: return "Screen picker, palettes and contrast."
        }
    }
}
