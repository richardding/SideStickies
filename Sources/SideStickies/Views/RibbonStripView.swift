import SwiftUI

private final class RibbonUIState: ObservableObject {
    @Published var hoveredID: UUID? = nil
    @Published var hoveringAdd = false
}

struct RibbonStripView: View {
    static let topPadding: CGFloat = 10
    static let edgeFillet: CGFloat = 3.5
    static let ribbonHeight: CGFloat = 44 // includes top & bottom concave edge fillets
    static let spacing: CGFloat = -1
    static let addButtonHeight: CGFloat = 28

    @ObservedObject var store: NoteStore
    let onToggleNote: (UUID) -> Void
    let onCreateNote: () -> Void
    let onMoveNote: (UUID, Int) -> Void
    let onNudgePosition: (Double) -> Void
    let onDeleteNote: (UUID) -> Void

    @StateObject private var uiState = RibbonUIState()

    var body: some View {
        let shownNotes = store.visibleNotes
        let l10n = L10n(store.settings.language)
        VStack(alignment: .trailing, spacing: Self.spacing) {
            ForEach(Array(shownNotes.enumerated()), id: \.element.id) { index, note in
                let isActive = store.activeNoteID == note.id
                let isHovered = uiState.hoveredID == note.id

                RibbonTabItem(
                    note: note,
                    isActive: isActive,
                    isHovered: isHovered,
                    untitledFallback: l10n.untitledNote,
                    onTap: { onToggleNote(note.id) }
                )
                .onHover { inside in
                    withAnimation(.easeOut(duration: 0.14)) {
                        uiState.hoveredID = inside ? note.id : (uiState.hoveredID == note.id ? nil : uiState.hoveredID)
                    }
                }
                .contextMenu {
                    Button(isActive ? l10n.collapseNote : l10n.openNote) {
                        onToggleNote(note.id)
                    }
                    Divider()
                    if index > 0 {
                        Button(l10n.moveUp) { onMoveNote(note.id, -1) }
                    }
                    if index < shownNotes.count - 1 {
                        Button(l10n.moveDown) { onMoveNote(note.id, 1) }
                    }
                    Divider()
                    Button(l10n.nudgeAllUp) { onNudgePosition(-0.08) }
                    Button(l10n.nudgeAllDown) { onNudgePosition(0.08) }
                    Divider()
                    if store.canCreateMoreNotes {
                        Button(l10n.newNoteWithShortcut) { onCreateNote() }
                    } else {
                        Text(l10n.noteLimitReached(NoteStore.maxNoteCount))
                    }
                    Button(l10n.deleteThisNote, role: .destructive) { onDeleteNote(note.id) }
                }
            }

            // Subtle '+' ribbon at bottom (hidden once 12-note limit is reached)
            if store.canCreateMoreNotes {
                Button(action: onCreateNote) {
                    ZStack {
                        EdgeRibbonShape(outerRadius: 3.5, edgeFillet: Self.edgeFillet)
                            .fill(Color(nsColor: .windowBackgroundColor).opacity(uiState.hoveringAdd ? 0.88 : 0.42))
                            .overlay(
                                EdgeRibbonShape(outerRadius: 3.5, edgeFillet: Self.edgeFillet)
                                    .stroke(Color.primary.opacity(uiState.hoveringAdd ? 0.18 : 0.10), lineWidth: 0.5)
                            )
                            .shadow(color: .black.opacity(uiState.hoveringAdd ? 0.22 : 0.10), radius: 2.5, x: -1, y: 1)

                        Image(systemName: "plus")
                            .font(.system(size: 8.5, weight: .semibold))
                            .foregroundStyle(.primary.opacity(uiState.hoveringAdd ? 0.85 : 0.55))
                    }
                    .frame(width: uiState.hoveringAdd ? 14 : 8, height: Self.addButtonHeight)
                }
                .buttonStyle(.plain)
                .help(l10n.newNoteWithShortcut)
                .onHover { inside in
                    withAnimation(.easeOut(duration: 0.14)) {
                        uiState.hoveringAdd = inside
                    }
                }
            }
        }
        .padding(.vertical, Self.topPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        .background(Color.clear)
    }
}

private struct RibbonTabItem: View {
    let note: StickyNote
    let isActive: Bool
    let isHovered: Bool
    let untitledFallback: String
    let onTap: () -> Void

    private var width: CGFloat {
        if isHovered { return 14 }
        if isActive { return 11 }
        return 8
    }

    var body: some View {
        Button(action: onTap) {
            ZStack(alignment: .leading) {
                EdgeRibbonShape(outerRadius: 4, edgeFillet: RibbonStripView.edgeFillet)
                    .fill(note.color.ribbonBackground)
                    .overlay(
                        EdgeRibbonShape(outerRadius: 4, edgeFillet: RibbonStripView.edgeFillet)
                            .stroke(
                                isActive ? Color.white.opacity(0.65) : Color.black.opacity(0.14),
                                lineWidth: isActive ? 1.0 : 0.5
                            )
                    )
                    .shadow(color: .black.opacity(isActive ? 0.24 : 0.15), radius: isActive ? 4 : 2.5, x: -1, y: 1)

                if isHovered || isActive {
                    RoundedRectangle(cornerRadius: 0.75)
                        .fill(Color.black.opacity(isActive ? 0.28 : 0.16))
                        .frame(width: 1.5, height: 14)
                        .padding(.leading, 3)
                }
            }
            .frame(width: width, height: RibbonStripView.ribbonHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(note.title.isEmpty ? untitledFallback : note.title)
    }
}

/// Ribbon tongue docked to the right screen edge:
/// convex rounded corners on the left, concave (inverted) fillets flaring smoothly into the right edge.
struct EdgeRibbonShape: Shape {
    var outerRadius: CGFloat
    var edgeFillet: CGFloat

    func path(in rect: CGRect) -> Path {
        let f = min(edgeFillet, rect.height / 4, rect.width * 0.5)
        let bodyTop = rect.minY + f
        let bodyBottom = rect.maxY - f
        let bodyHeight = max(0, bodyBottom - bodyTop)
        let r = min(outerRadius, bodyHeight / 2, max(0, rect.width - f))

        var path = Path()
        // Start at top-right tip flush with screen edge
        path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        // Top-right concave (inverted) fillet
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - f, y: bodyTop),
            control: CGPoint(x: rect.maxX, y: bodyTop)
        )
        // Top edge heading left
        path.addLine(to: CGPoint(x: rect.minX + r, y: bodyTop))
        // Top-left convex corner
        path.addQuadCurve(
            to: CGPoint(x: rect.minX, y: bodyTop + r),
            control: CGPoint(x: rect.minX, y: bodyTop)
        )
        // Left vertical edge
        path.addLine(to: CGPoint(x: rect.minX, y: bodyBottom - r))
        // Bottom-left convex corner
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + r, y: bodyBottom),
            control: CGPoint(x: rect.minX, y: bodyBottom)
        )
        // Bottom edge heading right
        path.addLine(to: CGPoint(x: rect.maxX - f, y: bodyBottom))
        // Bottom-right concave (inverted) fillet flaring down to screen edge
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.maxY),
            control: CGPoint(x: rect.maxX, y: bodyBottom)
        )
        path.closeSubpath()
        return path
    }
}
