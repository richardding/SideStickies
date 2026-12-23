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
    private var globalClickMonitor: Any?
    private var localClickMonitor: Any?

    private let ribbonPanelWidth: CGFloat = 22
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
            },
            onDeleteNote: { [weak self] id in self?.deleteNote(id: id) }
        )
        ribbon.contentView = FirstClickHostingView(rootView: ribbonView)
        if store.settings.ribbonsVisible {
            ribbon.orderFrontRegardless()
        }
        self.ribbonPanel = ribbon

        let cardRect = calculateCardFrame(on: screen, expanded: false, ribbonFrame: ribbonRect, noteID: nil)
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
                self.repositionAll(animated: true)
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

        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleActiveSpaceChanged()
            }
        }

        // Clicking anywhere outside SideStickies (desktop / other apps) blurs the sticky card
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                self?.blurCardIfExpanded(deactivateApp: false)
            }
        }

        // Clicking anywhere in our app outside the sticky card (ribbon panel, menu bar icon, etc.) blurs the card
        localClickMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            if let self, let cardPanel = self.cardPanel {
                let clickedWindow = event.window
                let isInsideCardOrPopover = (clickedWindow === cardPanel) || (clickedWindow?.parent === cardPanel)
                if !isInsideCardOrPopover {
                    self.blurCardIfExpanded(deactivateApp: false)
                }
            }
            return event
        }
    }

    deinit {
        if let globalClickMonitor { NSEvent.removeMonitor(globalClickMonitor) }
        if let localClickMonitor { NSEvent.removeMonitor(localClickMonitor) }
    }

    func blurCardIfExpanded(deactivateApp: Bool) {
        guard isCardExpanded, let cardPanel else { return }
        cardPanel.blurCard()
        if deactivateApp {
            NSApp.deactivate()
        }
    }

    private func handleActiveSpaceChanged() {
        store.refreshActiveSpace()
        if isCardExpanded, let active = store.activeNote, !store.isNoteVisibleInCurrentSpace(active) {
            collapseCard(animated: false)
        }
        repositionAll(animated: false)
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
        store.refreshActiveSpace()
        guard let note = store.notes.first(where: { $0.id == id }),
              store.isNoteVisibleInCurrentSpace(note) else { return }
        store.activeNoteID = id
        guard let cardPanel else { return }
        cardPanel.applyVisibility(note.visibility)

        let screen = targetScreen()
        let targetRibbonFrame = calculateRibbonFrame(on: screen)
        let finalFrame = calculateCardFrame(on: screen, expanded: true, ribbonFrame: targetRibbonFrame, noteID: id)

        if !isCardExpanded {
            let startFrame = calculateCardFrame(on: screen, expanded: false, ribbonFrame: targetRibbonFrame, noteID: id)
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
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.16
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                cardPanel.animator().setFrame(finalFrame, display: true)
            }
        }
    }

    func collapseCard(animated: Bool = true) {
        guard isCardExpanded, let cardPanel else { return }
        isCardExpanded = false
        cardPanel.blurCard()
        NSApp.deactivate()
        let screen = targetScreen()
        let targetRibbonFrame = calculateRibbonFrame(on: screen)
        let endFrame = calculateCardFrame(on: screen, expanded: false, ribbonFrame: targetRibbonFrame, noteID: store.activeNoteID)

        if !animated {
            cardPanel.alphaValue = 0
            cardPanel.orderOut(nil)
            store.activeNoteID = nil
            return
        }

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
        guard store.canCreateMoreNotes else {
            NSSound.beep()
            return
        }
        if !store.settings.ribbonsVisible {
            store.setRibbonsVisible(true)
        }
        guard let note = store.createNote() else {
            NSSound.beep()
            return
        }
        repositionAll(animated: true)
        openNote(id: note.id)
    }

    func deleteNote(id: UUID) {
        let wasActive = (store.activeNoteID == id)
        store.deleteNote(id: id)
        if wasActive {
            collapseCard()
        }
        repositionAll(animated: true)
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
        let itemCount = store.visibleNotes.count
        let ribbonHeight = RibbonStripView.ribbonHeight
        let spacing = RibbonStripView.spacing
        let addButtonHeight = store.canCreateMoreNotes ? ((itemCount > 0 ? spacing : 0) + RibbonStripView.addButtonHeight) : 0
        let verticalPadding = RibbonStripView.topPadding
        let rawHeight = CGFloat(itemCount) * ribbonHeight
            + CGFloat(max(0, itemCount - 1)) * spacing
            + addButtonHeight + verticalPadding * 2
        let height = min(visible.height - 32, max(60, rawHeight))

        // Anchor the top edge of the ribbon strip directly to ribbonVerticalRatio
        let desiredTopY = visible.maxY - visible.height * CGFloat(store.settings.ribbonVerticalRatio)
        let clampedOriginY = max(visible.minY + 12, min(visible.maxY - height - 8, desiredTopY - height))
        let originX = screen.frame.maxX - ribbonPanelWidth

        return NSRect(x: originX, y: clampedOriginY, width: ribbonPanelWidth, height: height)
    }

    private func calculateCardFrame(on screen: NSScreen, expanded: Bool, ribbonFrame: NSRect, noteID: UUID?) -> NSRect {
        let visible = screen.visibleFrame
        let totalW = cardContentSize.width + cardShadowPadding * 2
        let totalH = cardContentSize.height + cardShadowPadding * 2

        let shownNotes = store.visibleNotes
        let noteIndex = noteID.flatMap { id in shownNotes.firstIndex(where: { $0.id == id }) } ?? 0
        let ribbonStep = RibbonStripView.ribbonHeight + RibbonStripView.spacing
        // Align card visual top flush with its own ribbon's main body top edge (clamped to screen bottom)
        let ownRibbonVisualTopY = ribbonFrame.maxY
            - RibbonStripView.topPadding
            - RibbonStripView.edgeFillet
            - CGFloat(noteIndex) * ribbonStep
        let idealPanelMaxY = ownRibbonVisualTopY + cardShadowPadding
        let minOriginY = visible.minY + 12 - cardShadowPadding
        let maxOriginY = visible.maxY - totalH + cardShadowPadding - 8
        let originY = max(minOriginY, min(maxOriginY, idealPanelMaxY - totalH))

        let restingVisibleRightEdge = screen.frame.maxX - 12 - cardGapFromRibbon
        let expandedOriginX = restingVisibleRightEdge - cardContentSize.width - cardShadowPadding
        let collapsedOriginX = expandedOriginX + 28

        return NSRect(
            x: expanded ? expandedOriginX : collapsedOriginX,
            y: originY,
            width: totalW,
            height: totalH
        )
    }

    private func repositionAll(animated: Bool) {
        let screen = targetScreen()
        let newRibbonFrame = calculateRibbonFrame(on: screen)
        let newCardFrame = isCardExpanded
            ? calculateCardFrame(on: screen, expanded: true, ribbonFrame: newRibbonFrame, noteID: store.activeNoteID)
            : nil

        if animated {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.18
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                ribbonPanel?.animator().setFrame(newRibbonFrame, display: true)
                if let newCardFrame {
                    cardPanel?.animator().setFrame(newCardFrame, display: true)
                }
            }
        } else {
            ribbonPanel?.setFrame(newRibbonFrame, display: true)
            if let newCardFrame {
                cardPanel?.setFrame(newCardFrame, display: true)
            }
        }
    }
}
