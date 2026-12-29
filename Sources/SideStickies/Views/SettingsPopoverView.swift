import SwiftUI

private final class SettingsUIState: ObservableObject {
    @Published var fontSearch = ""
}

/// Searchable full system font picker popover opened from Menu Bar -> Font -> Search All Fonts…
struct SettingsPopoverView: View {
    @ObservedObject var store: NoteStore
    let onClose: () -> Void

    @StateObject private var uiState = SettingsUIState()
    private let allFamilies = FontCatalog.availableFamilies()

    private var filteredFamilies: [String] {
        let q = uiState.fontSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return allFamilies }
        return allFamilies.filter { $0.lowercased().contains(q) }
    }

    var body: some View {
        let l10n = L10n(store.settings.language)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(l10n.chooseFontTitle)
                    .font(.system(size: 13.5, weight: .semibold))
                Spacer()
                Text("\(Int(store.settings.defaultFontSize)) pt")
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            TextField(l10n.searchFontsPlaceholder, text: $uiState.fontSearch)
                .textFieldStyle(.roundedBorder)
                .controlSize(.small)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    fontRow(title: l10n.systemDefaultFontMenu, family: nil)
                    ForEach(filteredFamilies, id: \.self) { family in
                        fontRow(title: family, family: family)
                    }
                }
            }
            .frame(height: 240)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.04)))
        }
        .padding(12)
        .frame(width: 270)
    }

    private func fontRow(title: String, family: String?) -> some View {
        let isSelected = store.settings.defaultFontName == family
        return Button(action: {
            store.setDefaultFont(family: family)
            onClose()
        }) {
            HStack {
                Text(title)
                    .font(Font(FontCatalog.resolvedNSFont(family: family, size: 13)))
                    .lineLimit(1)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Color.accentColor)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(isSelected ? Color.accentColor.opacity(0.14) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
