import AppKit
import Combine
import SwiftUI

@MainActor
final class WindowCoordinator {
    let store: NoteStore
    private var ribbonPanel: EdgeRibbonPanel?
    private var cardPanel: StickyCardPanel?
    private var cancellables = Set<AnyCancellable>()
    private var isCardExpanded = false

    private let ribbonPanelWidth: CGFloat = 28
    private let cardContentSize = NSSize(width: 276, height: 292)
    private let cardShadowPadding: CGFloat = 24
    private let cardGapFromRibbon: CGFloat = 8

    init(store: NoteStore) {
        self.store = store
        setupPanels()
        observeChanges()
    }

    private func setupPanels() {
        let screen = targetScreen()
        let ribbonRect = calculateRibbonFrame(on: screen)
        let ribbon = EdgeRibbonPanel(contentRect: ribbonRect)
        let ribbonView = RibbonStripView(
            store: store,
            onToggleNote: { [weak self] id in self?.toggleNote(id: id) },
            onCreateNote: { [weak self] in self?.createAndOpenNote() },
            onMoveNote: { [weak self] id, delta in self?.store.moveNote(id: id, delta: delta) },
            onNudgePosition: { [weak self] delta in
                self?.store.nudgeRibbonPosition(deltaRatio: delta)
                self?.repositionAll(animated: true)
            },
            onDeleteNote: { [weak self] id in self?.deleteNote(id: id) }
        )
        ribbon.contentView = FirstClickHostingView(rootView: ribbonView)
        if store.settings.ribbonsVisible {
            ribbon.orderFrontRegardless()
        }
        self.ribbonPanel = ribbon

        let cardRect = calculateCardFrame(on: screen, expanded: false)
        let card = StickyCardPanel(contentRect: cardRect)
        card.onEscape = { [weak self] in
            self?.collapseCard()
        }
        let cardView = StickyCardContainerView(
            store: store,
            onCollapse: { [weak self] in self?.collapseCard() },
            onDelete: { [weak self] id in self?.deleteNote(id: id) }
        )
        card.contentView = FirstClickHostingView(rootView: cardView)
        card.alphaValue = 0
        self.cardPanel = card
    }

    private func observeChanges() {
        store.$notes
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.repositionRibbon(animated: true)
                if let active = self.store.activeNote {
                    self.cardPanel?.applyVisibility(active.visibility)
                }
            }
            .store(in: &cancellables)

        store.$settings
            .receive(on: RunLoop.main)
            .sink { [weak self] settings in
                guard let self else { return }
                if settings.ribbonsVisible {
                    self.ribbonPanel?.orderFrontRegardless()
                } else {
                    self.ribbonPanel?.orderOut(nil)
                }
                self.repositionAll(animated: true)
            }
            .store(in: &cancellables)

        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.repositionAll(animated: false)
            }
        }
    }

    // MARK: - Actions

    func toggleNote(id: UUID) {
        if isCardExpanded && store.activeNoteID == id {
            collapseCard()
        } else {
            openNote(id: id)
        }
    }

    func openNote(id: UUID) {
        guard let note = store.notes.first(where: { $0.id == id }) else { return }
        store.activeNoteID = id
        guard let cardPanel else { return }
        cardPanel.applyVisibility(note.visibility)

        let screen = targetScreen()
        let finalFrame = calculateCardFrame(on: screen, expanded: true)

        if !isCardExpanded {
            let startFrame = calculateCardFrame(on: screen, expanded: false)
            cardPanel.setFrame(startFrame, display: false)
            cardPanel.alphaValue = 0
            NSApp.activate(ignoringOtherApps: true)
            cardPanel.makeKeyAndOrderFront(nil)
            isCardExpanded = true

            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.20
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                cardPanel.animator().setFrame(finalFrame, display: true)
                cardPanel.animator().alphaValue = 1
            }
        } else {
            NSApp.activate(ignoringOtherApps: true)
            cardPanel.makeKeyAndOrderFront(nil)
            cardPanel.setFrame(finalFrame, display: true)
        }
    }

    func collapseCard() {
        guard isCardExpanded, let cardPanel else { return }
        isCardExpanded = false
        let screen = targetScreen()
        let endFrame = calculateCardFrame(on: screen, expanded: false)

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.16
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            cardPanel.animator().setFrame(endFrame, display: true)
            cardPanel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            Task { @MainActor in
                guard let self, !self.isCardExpanded else { return }
                self.cardPanel?.orderOut(nil)
                self.store.activeNoteID = nil
            }
        })
    }

    func createAndOpenNote() {
        if !store.settings.ribbonsVisible {
            store.setRibbonsVisible(true)
        }
        let note = store.createNote()
        repositionRibbon(animated: true)
        openNote(id: note.id)
    }

    func deleteNote(id: UUID) {
        let wasActive = (store.activeNoteID == id)
        store.deleteNote(id: id)
        if wasActive {
            collapseCard()
        }
        repositionRibbon(animated: true)
    }

    func showRibbons() {
        store.setRibbonsVisible(true)
        ribbonPanel?.orderFrontRegardless()
    }

    // MARK: - Geometry

    private func targetScreen() -> NSScreen {
        let mouseLoc = NSEvent.mouseLocation
        if let hit = NSScreen.screens.first(where: { NSMouseInRect(mouseLoc, $0.frame, false) }) {
            return hit
        }
        return NSScreen.main ?? NSScreen.screens.first!
    }

    private func calculateRibbonFrame(on screen: NSScreen) -> NSRect {
        let visible = screen.visibleFrame
        let itemCount = max(1, store.notes.count)
        let ribbonHeight = RibbonStripView.ribbonHeight
        let spacing = RibbonStripView.spacing
        let addButtonHeight = RibbonStripView.addButtonHeight
        let verticalPadding = RibbonStripView.topPadding
        let rawHeight = CGFloat(itemCount) * ribbonHeight
            + CGFloat(max(0, itemCount - 1)) * spacing
            + spacing + addButtonHeight + verticalPadding * 2
        let height = min(visible.height - 40, max(100, rawHeight))

        let topOffset = visible.height * CGFloat(store.settings.ribbonVerticalRatio)
        let idealMaxY = visible.maxY - topOffset
        let originY = max(visible.minY + 20, min(visible.maxY - height - 16, idealMaxY - height * 0.25))
        let originX = screen.frame.maxX - ribbonPanelWidth

        return NSRect(x: originX, y: originY, width: ribbonPanelWidth, height: height)
    }

    private func calculateCardFrame(on screen: NSScreen, expanded: Bool) -> NSRect {
        let visible = screen.visibleFrame
        let totalW = cardContentSize.width + cardShadowPadding * 2
        let totalH = cardContentSize.height + cardShadowPadding * 2

        let ribbonFrame = ribbonPanel?.frame ?? calculateRibbonFrame(on: screen)
        // Align card visual top flush with the first ribbon's visual top
        let firstRibbonVisualTopY = ribbonFrame.maxY - RibbonStripView.topPadding
        let idealPanelMaxY = firstRibbonVisualTopY + cardShadowPadding
        let minOriginY = visible.minY + 12 - cardShadowPadding
        let maxOriginY = visible.maxY - totalH + cardShadowPadding - 12
        let originY = max(minOriginY, min(maxOriginY, idealPanelMaxY - totalH))

        let restingVisibleRightEdge = screen.frame.maxX - 18 - cardGapFromRibbon
        let expandedOriginX = restingVisibleRightEdge - cardContentSize.width - cardShadowPadding
        let collapsedOriginX = expandedOriginX + 32

        return NSRect(
            x: expanded ? expandedOriginX : collapsedOriginX,
            y: originY,
            width: totalW,
            height: totalH
        )
    }

    private func repositionRibbon(animated: Bool) {
        guard let ribbonPanel else { return }
        let frame = calculateRibbonFrame(on: targetScreen())
        if animated {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.18
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                ribbonPanel.animator().setFrame(frame, display: true)
            }
        } else {
            ribbonPanel.setFrame(frame, display: true)
        }
    }

    private func repositionAll(animated: Bool) {
        repositionRibbon(animated: animated)
        if isCardExpanded, let cardPanel {
            let frame = calculateCardFrame(on: targetScreen(), expanded: true)
            if animated {
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.18
                    ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                    cardPanel.animator().setFrame(frame, display: true)
                }
            } else {
                cardPanel.setFrame(frame, display: true)
            }
        }
    }
}
