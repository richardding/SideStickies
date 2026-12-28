import SwiftUI

struct StickyCardContainerView: View {
    @ObservedObject var store: NoteStore
    let onCollapse: () -> Void
    let onDelete: (UUID) -> Void

    var body: some View {
        ZStack {
            if let note = store.activeNote {
                StickyCardView(
                    store: store,
                    note: note,
                    onCollapse: onCollapse,
                    onDelete: { onDelete(note.id) }
                )
                .padding(24) // room for soft drop shadow
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.clear)
    }
}

private final class StickyCardUIState: ObservableObject {
    @Published var showColorPicker = false
    @Published var confirmDelete = false
    @Published var hoveringCollapse = false
}

struct StickyCardView: View {
    @ObservedObject var store: NoteStore
    let note: StickyNote
    let onCollapse: () -> Void
    let onDelete: () -> Void

    @StateObject private var uiState = StickyCardUIState()

    private var language: AppLanguage { store.settings.language }
    private var l10n: L10n { L10n(language) }
    private var fontName: String? { store.effectiveFontName(for: note) }
    private var fontSize: Double { store.effectiveFontSize(for: note) }

    private var titleFont: Font {
        Font(FontCatalog.resolvedNSFont(family: fontName, size: fontSize + 2.5, weight: .bold))
    }

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            bodyEditor
            Rectangle()
                .fill(note.color.dividerColor)
                .frame(height: 1)
            footerBar
        }
        .background(NoteBackgroundView(color: note.color, style: note.style, opacity: store.settings.cardOpacity))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.black.opacity(0.08), lineWidth: 0.6)
        )
        .shadow(color: Color.black.opacity(0.26), radius: 14, x: 0, y: 7)
        .onChange(of: note.id) { _, _ in
            uiState.confirmDelete = false
            uiState.showColorPicker = false
        }
    }

    private var headerBar: some View {
        HStack(alignment: .center, spacing: 0) {
            TextField(
                l10n.titlePlaceholder,
                text: Binding(
                    get: { note.title },
                    set: { store.updateTitle(id: note.id, title: $0) }
                )
            )
            .textFieldStyle(.plain)
            .font(titleFont)
            .foregroundStyle(note.color.primaryTextColor)
            .padding(.leading, 14)
            .padding(.top, 12)
            .padding(.bottom, 6)

            Button(action: onCollapse) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.black.opacity(uiState.hoveringCollapse ? 0.08 : 0.0))
                        .frame(width: 30, height: 28)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(note.color.secondaryTextColor)
                }
                .frame(width: 46, height: 42)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(l10n.collapseNoteHelp)
            .onHover { inside in
                withAnimation(.easeOut(duration: 0.12)) {
                    uiState.hoveringCollapse = inside
                }
            }
        }
    }

    private var bodyEditor: some View {
        ChecklistTextView(
            noteID: note.id,
            text: Binding(
                get: { note.content },
                set: { store.updateContent(id: note.id, content: $0) }
            ),
            fontName: fontName,
            fontSize: fontSize,
            textColor: note.color.primaryTextNSColor,
            checkedColor: note.color.checkedTextNSColor,
            onEscape: onCollapse
        )
        .padding(.horizontal, 10)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var footerBar: some View {
        HStack(spacing: 5) {
            colorPickerButton
            visibilityPill
            Spacer(minLength: 4)
            if !uiState.confirmDelete {
                Text(note.formattedEditedTime)
                    .font(.system(size: 10, design: .monospaced))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(note.color.secondaryTextColor)
            }
            deleteControl
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var colorPickerButton: some View {
        Button(action: { uiState.showColorPicker.toggle() }) {
            Circle()
                .fill(note.color.ribbonBackground)
                .frame(width: 16, height: 16)
                .overlay(
                    Circle()
                        .stroke(note.color.dotStroke, lineWidth: 1.5)
                )
        }
        .buttonStyle(.plain)
        .help(l10n.changeColorHelp)
        .popover(isPresented: $uiState.showColorPicker, arrowEdge: .bottom) {
            HStack(spacing: 8) {
                ForEach(NoteColor.allCases) { c in
                    colorSwatchButton(for: c)
                }
            }
            .padding(10)
        }
    }

    private func colorSwatchButton(for c: NoteColor) -> some View {
        Button(action: {
            store.updateColor(id: note.id, color: c)
            uiState.showColorPicker = false
        }) {
            ZStack {
                Circle()
                    .fill(c.ribbonBackground)
                    .frame(width: 22, height: 22)
                    .overlay(
                        Circle()
                            .stroke(c.dotStroke, lineWidth: note.color == c ? 2.2 : 1)
                    )
                if note.color == c {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Color.black.opacity(0.65))
                }
            }
        }
        .buttonStyle(.plain)
        .help(c.displayName(in: language))
    }

    private var visibilityPill: some View {
        Button(action: { store.toggleVisibility(id: note.id) }) {
            HStack(spacing: 4) {
                Image(systemName: note.visibility.iconName)
                    .font(.system(size: 10, weight: .medium))
                Text(note.visibility.label(in: language))
                    .font(.system(size: 11, weight: .medium))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .foregroundStyle(note.color.secondaryTextColor)
            .padding(.horizontal, 7)
            .padding(.vertical, 3.5)
            .background(
                Capsule()
                    .fill(note.color.pillBackground)
            )
            .fixedSize(horizontal: true, vertical: false)
        }
        .buttonStyle(.plain)
        .help(l10n.toggleVisibilityHelp)
    }

    @ViewBuilder
    private var deleteControl: some View {
        if uiState.confirmDelete {
            Button(action: {
                uiState.confirmDelete = false
                onDelete()
            }) {
                Text(l10n.confirmDelete)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(Color.red.opacity(0.90))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(Capsule().fill(Color.red.opacity(0.14)))
            }
            .buttonStyle(.plain)
            .fixedSize(horizontal: true, vertical: false)
        } else {
            Button(action: {
                let state = uiState
                state.confirmDelete = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak state] in
                    state?.confirmDelete = false
                }
            }) {
                Image(systemName: "trash")
                    .font(.system(size: 12.5))
                    .foregroundStyle(note.color.secondaryTextColor)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(l10n.deleteNoteHelp)
        }
    }
}

/// Extension slot for P1 paper/gradient/binder/tape note skins.
struct NoteBackgroundView: View {
    let color: NoteColor
    let style: NoteStyleID
    var opacity: Double = 1.0

    var body: some View {
        switch style {
        case .classic, .lined, .gradient, .binder, .tape:
            color.cardBackground.opacity(opacity)
        }
    }
}
