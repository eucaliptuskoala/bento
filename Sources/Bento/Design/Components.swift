import BentoCore
import Combine
import SwiftUI

/// SwiftUI macro plugins are not shipped with Command Line Tools, so local
/// view state uses ObservableObject instead of `@State` for now.
final class HoverState: ObservableObject {
    @Published var isHovering = false
}

struct Hairline: View {
    var body: some View {
        Rectangle()
            .fill(Palette.hairline)
            .frame(height: 0.5)
    }
}

struct SectionHeader: View {
    let title: String
    var trailing: String?

    init(_ title: String, trailing: String? = nil) {
        self.title = title
        self.trailing = trailing
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(L10n.t(title))
                .font(Typo.section)
                .tracking(Typo.sectionTracking)
                .foregroundStyle(Palette.secondary)
            Spacer(minLength: 0)
            if let trailing {
                Text(L10n.t(trailing))
                    .font(Typo.small)
                    .foregroundStyle(Palette.secondary)
                    .lineLimit(1)
            }
        }
    }
}

struct ActionText: View {
    let title: String
    var color: Color = Palette.ink
    let action: () -> Void

    @StateObject private var hover = HoverState()

    var body: some View {
        Button(action: action) {
            Text(L10n.t(title))
                .font(Typo.action)
                .foregroundStyle(hover.isHovering ? Palette.persimmon : color)
        }
        .buttonStyle(.plain)
        .onHover { hover.isHovering = $0 }
    }
}

struct ActionIcon: View {
    let systemName: String
    let help: String
    var color: Color = Palette.secondary
    let action: () -> Void

    @StateObject private var hover = HoverState()

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(hover.isHovering ? Palette.persimmon : color)
                .frame(width: 20, height: 18)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover.isHovering = $0 }
        .help(L10n.t(help))
        .accessibilityLabel(L10n.t(help))
    }
}

struct Chip: View {
    let title: String
    let isSelected: Bool
    var horizontalPadding: CGFloat = 8
    let action: () -> Void

    @StateObject private var hover = HoverState()

    var body: some View {
        Button(action: action) {
            Text(L10n.t(title))
                .font(Typo.small)
                .monospacedDigit()
                .foregroundStyle(isSelected ? Palette.matcha : (hover.isHovering ? Palette.ink : Palette.secondary))
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(isSelected ? Palette.matcha.opacity(0.12) : Color.clear)
                )
        }
        .buttonStyle(.plain)
        .onHover { hover.isHovering = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct Badge: View {
    let text: String

    var body: some View {
        Text(text)
            .font(Typo.badge)
            .foregroundStyle(Palette.secondary)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 6)
            .padding(.vertical, 2.5)
            .background(
                Capsule()
                    .stroke(Palette.hairline, lineWidth: 0.75)
            )
    }
}

struct PaneTabButton: View {
    let title: String
    let accessibilityLabel: String
    let isSelected: Bool
    let action: () -> Void

    @StateObject private var hover = HoverState()

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Text(L10n.t(title))
                    .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(
                        isSelected
                            ? Palette.persimmon
                            : (hover.isHovering ? Palette.ink : Palette.secondary)
                    )
                Rectangle()
                    .fill(isSelected ? Palette.persimmon : Color.clear)
                    .frame(height: 2)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover.isHovering = $0 }
        .accessibilityLabel(L10n.t(accessibilityLabel))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct IconTile: View {
    let symbol: String

    var body: some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(Palette.selection)
            .frame(width: 22, height: 22)
            .overlay(
                Image(systemName: symbol)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Palette.ink.opacity(0.8))
            )
    }
}

struct CycleDots: View {
    let completed: Int
    var total: Int = 4

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<max(total, 1), id: \.self) { index in
                Circle()
                    .fill(index < completed ? Palette.persimmon : Palette.hairline)
                    .frame(width: 3, height: 3)
            }
        }
    }
}
