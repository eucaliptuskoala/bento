import BentoCore
import SwiftUI

struct ColorPalettePage: View {
    let model: ColorModel
    let onChooseColor: (BentoColor) -> Void
    let onExport: (PaletteFileFormat) -> Void

    @StateObject private var rename = ColorNameEditor()
    @FocusState private var nameFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            toolbar

            if let id = rename.entryID {
                nameField(for: id)
            } else if let color = model.current {
                selectionActions(for: color)
            }

            Hairline()
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 14) {
                    pinnedSection
                    recentSection
                }
                .padding(.vertical, 2)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var toolbar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("EXPORT PALETTE")
                    .font(Typo.section)
                    .tracking(Typo.sectionTracking)
                    .foregroundStyle(Palette.secondary)
                Text(exportSource)
                    .font(Typo.small)
                    .foregroundStyle(Palette.ink)
            }
            Spacer(minLength: 0)
            Menu {
                ForEach(PaletteFileFormat.allCases, id: \.self) { format in
                    Button(L10n.t(format.title)) { onExport(format) }
                }
            } label: {
                Label("export…", systemImage: "square.and.arrow.up")
                    .font(Typo.action)
                    .foregroundStyle(Palette.persimmon)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .disabled(model.exportEntries.isEmpty)
            .accessibilityLabel("Export palette")
        }
    }

    private var exportSource: String {
        if !model.pinned.isEmpty {
            return L10n.format("export.pinned", model.pinned.count)
        }
        if !model.recents.isEmpty {
            return L10n.format("export.recent", model.recents.count)
        }
        return model.current == nil
            ? L10n.t("No colors to export")
            : L10n.t("Current color")
    }

    private func selectionActions(for color: BentoColor) -> some View {
        HStack(spacing: 12) {
            ColorTile(color: color).frame(width: 16, height: 16)
            Text(color.hex)
                .font(Typo.monoSmall)
                .foregroundStyle(Palette.ink)
            Spacer(minLength: 0)
            if let entry = model.pinned.first(where: { $0.color == color }) {
                ActionText(title: "rename", color: Palette.ink) {
                    rename.text = entry.name ?? ""
                    rename.entryID = entry.id
                }
                .accessibilityLabel(L10n.format("Rename %@", entry.displayName))
                ActionText(title: "unpin", color: Palette.secondary) { model.unpin(color) }
                    .accessibilityLabel(L10n.format("Unpin %@", entry.displayName))
            } else if model.pinned.count < ColorModel.maxPinned {
                ActionText(title: "pin", color: Palette.persimmon) { model.pin(color) }
                    .accessibilityLabel(L10n.format("Pin %@", color.hex))
            } else {
                Text("Pin limit reached")
                    .font(Typo.small)
                    .foregroundStyle(Palette.secondary)
            }
        }
        .frame(height: 26)
    }

    private func nameField(for id: UUID) -> some View {
        HStack(spacing: 9) {
            TextField("Color name", text: $rename.text)
                .textFieldStyle(.roundedBorder)
                .font(Typo.body)
                .focused($nameFocused)
                .accessibilityLabel("Color name")
                .help(L10n.format(
                    "Up to %lld characters; leave blank to use HEX",
                    ColorEntry.maxNameLength
                ))
                .onSubmit { saveName(for: id) }
                .onExitCommand { rename.entryID = nil }
                .onAppear { nameFocused = true }
            ActionText(title: "save", color: Palette.persimmon) { saveName(for: id) }
                .accessibilityLabel("Save color name")
            ActionText(title: "cancel", color: Palette.secondary) { rename.entryID = nil }
                .accessibilityLabel("Cancel rename")
        }
        .frame(height: 26)
    }

    private func saveName(for id: UUID) {
        model.rename(id: id, to: rename.text)
        rename.entryID = nil
    }

    private var pinnedSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            SectionHeader("PINNED", trailing: "\(model.pinned.count)/\(ColorModel.maxPinned)")
            if model.pinned.isEmpty {
                Text("Pin a color to keep it and give it a name.")
                    .font(Typo.small)
                    .foregroundStyle(Palette.secondary)
            } else {
                swatchGrid(model.pinned, columns: 3, height: 32)
            }
        }
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 12) {
                SectionHeader("RECENT", trailing: "\(model.recents.count)/\(ColorModel.maxRecents)")
                if !model.recents.isEmpty {
                    ActionText(title: "clearRecents", color: Palette.secondary) { model.clearHistory() }
                        .accessibilityLabel("Clear recent colors")
                }
            }
            if model.recents.isEmpty {
                Text("New colors appear here as you pick them.")
                    .font(Typo.small)
                    .foregroundStyle(Palette.secondary)
            } else {
                swatchGrid(model.recents, columns: 6, height: 24)
            }
        }
    }

    private func swatchGrid(_ entries: [ColorEntry], columns: Int, height: CGFloat) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: columns), spacing: 9) {
            ForEach(entries) { entry in
                let selected = entry.color == model.current
                Button {
                    rename.entryID = nil
                    onChooseColor(entry.color)
                } label: {
                    VStack(spacing: 4) {
                        ColorTile(color: entry.color, isSelected: selected).frame(height: height)
                        Text(entry.displayName)
                            .font(.system(size: entry.name == nil ? 9 : 11, design: entry.name == nil ? .monospaced : .default))
                            .foregroundStyle(Palette.ink)
                            .lineLimit(1)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(entry.name.map { "\($0), \(entry.color.hex)" } ?? entry.color.hex)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .help(L10n.format(
                    "Choose and copy %@",
                    entry.displayName == entry.color.hex
                        ? entry.color.hex
                        : "\(entry.displayName) (\(entry.color.hex))"
                ))
            }
        }
    }
}

private final class ColorNameEditor: ObservableObject {
    @Published var entryID: UUID?
    @Published var text = ""
}
