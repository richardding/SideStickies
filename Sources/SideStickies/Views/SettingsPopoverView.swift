import SwiftUI

private final class SettingsUIState: ObservableObject {
    @Published var fontSearch = ""
    @Published var showFontList = false
}

struct SettingsPopoverView: View {
    @ObservedObject var store: NoteStore
    let onOpenNote: (UUID) -> Void
    let onCreateNote: () -> Void
    let onQuit: () -> Void

    @StateObject private var uiState = SettingsUIState()
    private let allFamilies = FontCatalog.availableFamilies()

    private var filteredFamilies: [String] {
        let q = uiState.fontSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return allFamilies }
        return allFamilies.filter { $0.lowercased().contains(q) }
    }

    private var currentFontLabel: String {
        store.settings.defaultFontName ?? "系统默认"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "note.text")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Text("SideStickies")
                        .font(.system(size: 14, weight: .semibold))
                }
                Spacer()
                Button(action: onCreateNote) {
                    Label("新建", systemImage: "plus")
                        .font(.system(size: 12, weight: .medium))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .help("全局快捷键 ⌃⌥N")
            }

            Divider()

            // Quick notes list
            VStack(alignment: .leading, spacing: 6) {
                Text("便签列表 (\(store.notes.count))")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)

                ScrollView {
                    VStack(spacing: 3) {
                        ForEach(store.notes) { note in
                            Button(action: { onOpenNote(note.id) }) {
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(note.color.ribbonBackground)
                                        .frame(width: 9, height: 9)
                                        .overlay(Circle().stroke(note.color.dotStroke, lineWidth: 0.8))

                                    Text(note.title.isEmpty ? "未命名便签" : note.title)
                                        .font(.system(size: 12.5))
                                        .lineLimit(1)
                                        .foregroundStyle(.primary)

                                    Spacer()

                                    Text(note.relativeEditedText)
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(.tertiary)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(store.activeNoteID == note.id ? Color.accentColor.opacity(0.14) : Color.clear)
                                )
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(maxHeight: 132)
            }

            Divider()

            // Font settings (P0)
            VStack(alignment: .leading, spacing: 8) {
                Text("字体与外观")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)

                HStack {
                    Text("字体")
                        .font(.system(size: 12.5))
                    Spacer()
                    Button(action: { uiState.showFontList.toggle() }) {
                        HStack(spacing: 4) {
                            Text(currentFontLabel)
                                .font(.system(size: 12))
                                .lineLimit(1)
                            Image(systemName: uiState.showFontList ? "chevron.up" : "chevron.down")
                                .font(.system(size: 10))
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.07)))
                    }
                    .buttonStyle(.plain)
                }

                if uiState.showFontList {
                    VStack(spacing: 6) {
                        TextField("搜索中/英文字体…", text: $uiState.fontSearch)
                            .textFieldStyle(.roundedBorder)
                            .controlSize(.small)

                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 2) {
                                fontRow(title: "系统默认 (SF / 苹方)", family: nil)
                                ForEach(filteredFamilies, id: \.self) { family in
                                    fontRow(title: family, family: family)
                                }
                            }
                        }
                        .frame(height: 140)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.04)))
                    }
                }

                HStack {
                    Text("字号")
                        .font(.system(size: 12.5))
                    Spacer()
                    HStack(spacing: 8) {
                        Button(action: { store.setDefaultFontSize(store.settings.defaultFontSize - 1) }) {
                            Image(systemName: "minus")
                                .frame(width: 22, height: 22)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Text("\(Int(store.settings.defaultFontSize)) pt")
                            .font(.system(size: 12, design: .monospaced))
                            .frame(width: 44)

                        Button(action: { store.setDefaultFontSize(store.settings.defaultFontSize + 1) }) {
                            Image(systemName: "plus")
                                .frame(width: 22, height: 22)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }

                Toggle(
                    "显示右边缘丝带",
                    isOn: Binding(
                        get: { store.settings.ribbonsVisible },
                        set: { store.setRibbonsVisible($0) }
                    )
                )
                .font(.system(size: 12.5))
                .toggleStyle(.switch)
                .controlSize(.small)

                HStack(spacing: 8) {
                    Text("丝带位置")
                        .font(.system(size: 12.5))
                    Slider(
                        value: Binding(
                            get: { store.settings.ribbonVerticalRatio },
                            set: { store.setRibbonVerticalRatio($0) }
                        ),
                        in: 0.12...0.82
                    )
                    .controlSize(.small)
                }
            }

            Divider()

            // Footer
            HStack {
                Text("⌃⌥N 新建 · Esc 收起 · [] 待办")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("退出") {
                    onQuit()
                }
                .buttonStyle(.plain)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .frame(width: 296)
    }

    private func fontRow(title: String, family: String?) -> some View {
        let isSelected = store.settings.defaultFontName == family
        return Button(action: {
            store.setDefaultFont(family: family)
            uiState.showFontList = false
        }) {
            HStack {
                Text(title)
                    .font(Font(FontCatalog.resolvedNSFont(family: family, size: 12.5)))
                    .lineLimit(1)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Color.accentColor)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(isSelected ? Color.accentColor.opacity(0.14) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
