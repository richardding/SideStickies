import SwiftUI

private final class RibbonUIState: ObservableObject {
    @Published var hoveredID: UUID? = nil
    @Published var hoveringAdd = false
}

struct RibbonStripView: View {
    static let topPadding: CGFloat = 12
    static let ribbonHeight: CGFloat = 44
    static let spacing: CGFloat = 6
    static let addButtonHeight: CGFloat = 24

    @ObservedObject var store: NoteStore
    let onToggleNote: (UUID) -> Void
    let onCreateNote: () -> Void
    let onMoveNote: (UUID, Int) -> Void
    let onNudgePosition: (Double) -> Void
    let onDeleteNote: (UUID) -> Void

    @StateObject private var uiState = RibbonUIState()

    var body: some View {
        VStack(alignment: .trailing, spacing: Self.spacing) {
            ForEach(Array(store.notes.enumerated()), id: \.element.id) { index, note in
                let isActive = store.activeNoteID == note.id
                let isHovered = uiState.hoveredID == note.id

                RibbonTabItem(
                    note: note,
                    isActive: isActive,
                    isHovered: isHovered,
                    onTap: { onToggleNote(note.id) }
                )
                .onHover { inside in
                    withAnimation(.easeOut(duration: 0.14)) {
                        uiState.hoveredID = inside ? note.id : (uiState.hoveredID == note.id ? nil : uiState.hoveredID)
                    }
                }
                .contextMenu {
                    Button(isActive ? "收起便签" : "打开便签") {
                        onToggleNote(note.id)
                    }
                    Divider()
                    if index > 0 {
                        Button("上移一位") { onMoveNote(note.id, -1) }
                    }
                    if index < store.notes.count - 1 {
                        Button("下移一位") { onMoveNote(note.id, 1) }
                    }
                    Divider()
                    Button("整体向上挪动") { onNudgePosition(-0.08) }
                    Button("整体向下挪动") { onNudgePosition(0.08) }
                    Divider()
                    if store.canCreateMoreNotes {
                        Button("新建便签 (⌃⌥N)") { onCreateNote() }
                    } else {
                        Text("已达上限（最多 \(NoteStore.maxNoteCount) 个便签）")
                    }
                    Button("删除此便签", role: .destructive) { onDeleteNote(note.id) }
                }
            }

            // Subtle '+' ribbon at bottom (hidden once 12-note limit is reached)
            if store.canCreateMoreNotes {
                Button(action: onCreateNote) {
                    ZStack {
                        LeftRoundedShape(radius: 4.5)
                            .fill(Color(nsColor: .windowBackgroundColor).opacity(uiState.hoveringAdd ? 0.88 : 0.42))
                            .overlay(
                                LeftRoundedShape(radius: 4.5)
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
                .help("新建便签 (⌃⌥N)")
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
    let onTap: () -> Void

    private var width: CGFloat {
        if isHovered { return 14 }
        if isActive { return 11 }
        return 8
    }

    var body: some View {
        Button(action: onTap) {
            ZStack(alignment: .leading) {
                LeftRoundedShape(radius: 4.5)
                    .fill(note.color.ribbonBackground)
                    .overlay(
                        LeftRoundedShape(radius: 4.5)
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
        .help(note.title.isEmpty ? "未命名便签" : note.title)
    }
}

struct LeftRoundedShape: Shape {
    var radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let r = min(radius, min(rect.width, rect.height) / 2)
        var path = Path()
        path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + r, y: rect.minY))
        path.addArc(
            center: CGPoint(x: rect.minX + r, y: rect.minY + r),
            radius: r,
            startAngle: .degrees(-90),
            endAngle: .degrees(180),
            clockwise: true
        )
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - r))
        path.addArc(
            center: CGPoint(x: rect.minX + r, y: rect.maxY - r),
            radius: r,
            startAngle: .degrees(180),
            endAngle: .degrees(90),
            clockwise: true
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
