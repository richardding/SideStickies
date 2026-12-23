import SwiftUI

private final class RibbonUIState: ObservableObject {
    @Published var hoveredID: UUID? = nil
    @Published var hoveringAdd = false
}

struct RibbonStripView: View {
    @ObservedObject var store: NoteStore
    let onToggleNote: (UUID) -> Void
    let onCreateNote: () -> Void
    let onMoveNote: (UUID, Int) -> Void
    let onNudgePosition: (Double) -> Void
    let onDeleteNote: (UUID) -> Void

    @StateObject private var uiState = RibbonUIState()

    var body: some View {
        VStack(alignment: .trailing, spacing: 7) {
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
                    Button("新建便签 (⌃⌥N)") { onCreateNote() }
                    Button("删除此便签", role: .destructive) { onDeleteNote(note.id) }
                }
            }

            // Subtle '+' ribbon at bottom for quick note creation
            Button(action: onCreateNote) {
                ZStack {
                    LeftRoundedShape(radius: 9)
                        .fill(Color(nsColor: .windowBackgroundColor).opacity(uiState.hoveringAdd ? 0.88 : 0.42))
                        .overlay(
                            LeftRoundedShape(radius: 9)
                                .stroke(Color.primary.opacity(uiState.hoveringAdd ? 0.18 : 0.10), lineWidth: 0.5)
                        )
                        .shadow(color: .black.opacity(uiState.hoveringAdd ? 0.22 : 0.10), radius: 4, x: -1, y: 1)

                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.primary.opacity(uiState.hoveringAdd ? 0.85 : 0.55))
                        .padding(.leading, 2)
                }
                .frame(width: uiState.hoveringAdd ? 32 : 20, height: 32)
            }
            .buttonStyle(.plain)
            .help("新建便签 (⌃⌥N)")
            .onHover { inside in
                withAnimation(.easeOut(duration: 0.14)) {
                    uiState.hoveringAdd = inside
                }
            }
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
        .background(Color.clear)
    }
}

private struct RibbonTabItem: View {
    let note: StickyNote
    let isActive: Bool
    let isHovered: Bool
    let onTap: () -> Void

    private var width: CGFloat {
        if isHovered { return 36 }
        if isActive { return 32 }
        return 24
    }

    var body: some View {
        Button(action: onTap) {
            ZStack(alignment: .leading) {
                LeftRoundedShape(radius: 10)
                    .fill(note.color.ribbonBackground)
                    .overlay(
                        LeftRoundedShape(radius: 10)
                            .stroke(
                                isActive ? Color.white.opacity(0.65) : Color.black.opacity(0.12),
                                lineWidth: isActive ? 1.2 : 0.5
                            )
                    )
                    .shadow(color: .black.opacity(isActive ? 0.28 : 0.18), radius: isActive ? 6 : 4, x: -2, y: 1)

                if isHovered || isActive {
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(Color.black.opacity(isActive ? 0.28 : 0.16))
                        .frame(width: 3, height: 18)
                        .padding(.leading, 7)
                }
            }
            .frame(width: width, height: 46)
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
