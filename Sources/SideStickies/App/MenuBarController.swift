import AppKit
import Combine
import SwiftUI

@MainActor
final class MenuBarController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let menu: NSMenu
    private let fontPopover: NSPopover
    private let store: NoteStore
    private let coordinator: WindowCoordinator
    private let updateManager: UpdateManager
    private var cancellables = Set<AnyCancellable>()

    init(store: NoteStore, coordinator: WindowCoordinator, updateManager: UpdateManager) {
        self.store = store
        self.coordinator = coordinator
        self.updateManager = updateManager
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        self.menu = NSMenu()
        self.fontPopover = NSPopover()
        super.init()

        configureStatusItem()
        configureFontPopover()
        observeIconState()
    }

    private func observeIconState() {
        updateStatusIconAppearance()
        store.$notes
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.updateStatusIconAppearance() }
            .store(in: &cancellables)
        store.$currentSpaceID
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.updateStatusIconAppearance() }
            .store(in: &cancellables)
        store.$settings
            .map(\.language)
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] language in
                self?.statusItem.button?.toolTip = L10n(language).statusTooltip
            }
            .store(in: &cancellables)
    }

    private func updateStatusIconAppearance() {
        guard let button = statusItem.button else { return }
        // Dim the menu bar icon (native appearsDisabled style) when no notes exist in this space
        button.appearsDisabled = store.visibleNotes.isEmpty
    }

    private func configureStatusItem() {
        guard let button = statusItem.button else { return }
        button.image = makeModernStickyMenuIcon()
        button.toolTip = L10n(store.settings.language).statusTooltip
        menu.delegate = self
        statusItem.menu = menu
    }

    /// Custom crisp vector template icon (18x18): modern rounded sticky note with folded bottom-right corner.
    private func makeModernStickyMenuIcon() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { _ in
            NSColor.labelColor.setStroke()
            NSColor.labelColor.setFill()

            // Outer sticky note body (14.4 x 14.4 centered in 18x18) with folded bottom-right corner
            let left: CGFloat = 1.8
            let right: CGFloat = 16.2
            let bottom: CGFloat = 1.8
            let top: CGFloat = 16.2
            let r: CGFloat = 3.2
            let fold: CGFloat = 4.6

            let outline = NSBezierPath()
            outline.lineWidth = 1.55
            outline.lineJoinStyle = .round
            outline.lineCapStyle = .round

            // Start at top-left after corner radius, trace clockwise (flipped=false: y goes up)
            outline.move(to: NSPoint(x: left + r, y: top))
            outline.line(to: NSPoint(x: right - r, y: top))
            outline.curve(
                to: NSPoint(x: right, y: top - r),
                controlPoint1: NSPoint(x: right, y: top),
                controlPoint2: NSPoint(x: right, y: top)
            )
            // Right edge down to fold start
            outline.line(to: NSPoint(x: right, y: bottom + fold))
            // Diagonal folded corner to bottom edge
            outline.line(to: NSPoint(x: right - fold, y: bottom))
            // Bottom edge to bottom-left corner
            outline.line(to: NSPoint(x: left + r, y: bottom))
            outline.curve(
                to: NSPoint(x: left, y: bottom + r),
                controlPoint1: NSPoint(x: left, y: bottom),
                controlPoint2: NSPoint(x: left, y: bottom)
            )
            // Left edge up to top-left corner
            outline.line(to: NSPoint(x: left, y: top - r))
            outline.curve(
                to: NSPoint(x: left + r, y: top),
                controlPoint1: NSPoint(x: left, y: top),
                controlPoint2: NSPoint(x: left, y: top)
            )
            outline.close()
            outline.stroke()

            // Folded flap crease inside bottom-right corner
            let flap = NSBezierPath()
            flap.lineWidth = 1.4
            flap.lineJoinStyle = .round
            flap.lineCapStyle = .round
            let flapCornerR: CGFloat = 1.4
            flap.move(to: NSPoint(x: right - fold, y: bottom + 0.3))
            flap.line(to: NSPoint(x: right - fold, y: bottom + fold - flapCornerR))
            flap.curve(
                to: NSPoint(x: right - fold + flapCornerR, y: bottom + fold),
                controlPoint1: NSPoint(x: right - fold, y: bottom + fold),
                controlPoint2: NSPoint(x: right - fold, y: bottom + fold)
            )
            flap.line(to: NSPoint(x: right - 0.3, y: bottom + fold))
            flap.stroke()

            // Two minimalist note lines
            let line1 = NSBezierPath()
            line1.lineWidth = 1.45
            line1.lineCapStyle = .round
            line1.move(to: NSPoint(x: 4.8, y: 12.1))
            line1.line(to: NSPoint(x: 13.0, y: 12.1))
            line1.stroke()

            let line2 = NSBezierPath()
            line2.lineWidth = 1.45
            line2.lineCapStyle = .round
            line2.move(to: NSPoint(x: 4.8, y: 8.8))
            line2.line(to: NSPoint(x: 10.2, y: 8.8))
            line2.stroke()

            return true
        }
        image.isTemplate = true
        return image
    }

    private func configureFontPopover() {
        fontPopover.behavior = .transient
        fontPopover.animates = true
        let rootView = SettingsPopoverView(
            store: store,
            onClose: { [weak self] in
                self?.fontPopover.performClose(nil)
            }
        )
        fontPopover.contentViewController = NSHostingController(rootView: rootView)
    }

    // MARK: - NSMenuDelegate

    func menuWillOpen(_ menu: NSMenu) {
        coordinator.blurCardIfExpanded(deactivateApp: false)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let l10n = L10n(store.settings.language)

        // 1. New note (enforces 12-note cap)
        if store.canCreateMoreNotes {
            let newItem = NSMenuItem(title: l10n.newNote, action: #selector(menuCreateNote), keyEquivalent: "n")
            newItem.keyEquivalentModifierMask = [.control, .option]
            newItem.target = self
            menu.addItem(newItem)
        } else {
            let limitItem = NSMenuItem(title: l10n.newNoteLimitReached(NoteStore.maxNoteCount), action: nil, keyEquivalent: "")
            limitItem.isEnabled = false
            menu.addItem(limitItem)
        }

        // 2. Notes list submenu
        store.refreshActiveSpace()
        let notesRoot = NSMenuItem(title: l10n.notesList(count: store.notes.count, maxCount: NoteStore.maxNoteCount), action: nil, keyEquivalent: "")
        let notesSubmenu = NSMenu()
        if store.notes.isEmpty {
            let emptyItem = NSMenuItem(title: l10n.noNotes, action: nil, keyEquivalent: "")
            emptyItem.isEnabled = false
            notesSubmenu.addItem(emptyItem)
        } else {
            for note in store.notes {
                let baseTitle = note.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? l10n.untitledNote : note.title
                let isVisibleHere = store.isNoteVisibleInCurrentSpace(note)
                let displayTitle: String
                if !isVisibleHere, let bound = note.boundSpaceID {
                    if let idx = SpaceTracker.displayIndex(for: bound) {
                        displayTitle = l10n.noteInSpace(title: baseTitle, index: idx)
                    } else {
                        displayTitle = l10n.noteInOtherSpace(title: baseTitle)
                    }
                } else {
                    displayTitle = baseTitle
                }

                let item = NSMenuItem(
                    title: displayTitle,
                    action: isVisibleHere ? #selector(menuOpenNote(_:)) : nil,
                    keyEquivalent: ""
                )
                item.target = self
                item.representedObject = note.id
                item.image = colorDotImage(for: note.color)
                item.state = (isVisibleHere && store.activeNoteID == note.id) ? .on : .off
                item.isEnabled = isVisibleHere
                notesSubmenu.addItem(item)
            }
        }
        notesRoot.submenu = notesSubmenu
        menu.addItem(notesRoot)

        menu.addItem(.separator())

        // 3. Font submenu (quick common fonts + searchable full font picker)
        let currentFont = store.settings.defaultFontName ?? l10n.systemDefaultFontShort
        let fontRoot = NSMenuItem(title: l10n.fontMenuTitle(currentFont), action: nil, keyEquivalent: "")
        let fontSubmenu = NSMenu()

        let sysItem = NSMenuItem(title: l10n.systemDefaultFontMenu, action: #selector(menuSelectFont(_:)), keyEquivalent: "")
        sysItem.target = self
        sysItem.representedObject = FontCatalog.systemDefaultID
        sysItem.state = (store.settings.defaultFontName == nil) ? .on : .off
        fontSubmenu.addItem(sysItem)
        fontSubmenu.addItem(.separator())

        let quickFonts = Array(FontCatalog.availableFamilies().prefix(12))
        for family in quickFonts {
            let fItem = NSMenuItem(title: family, action: #selector(menuSelectFont(_:)), keyEquivalent: "")
            fItem.target = self
            fItem.representedObject = family
            fItem.state = (store.settings.defaultFontName == family) ? .on : .off
            fontSubmenu.addItem(fItem)
        }

        fontSubmenu.addItem(.separator())
        let moreFontItem = NSMenuItem(title: l10n.searchAllFonts, action: #selector(menuOpenFontPicker), keyEquivalent: "")
        moreFontItem.target = self
        fontSubmenu.addItem(moreFontItem)

        fontRoot.submenu = fontSubmenu
        menu.addItem(fontRoot)

        // 4. Font size submenu
        let currentSize = Int(store.settings.defaultFontSize)
        let sizeRoot = NSMenuItem(title: l10n.fontSizeMenuTitle(currentSize), action: nil, keyEquivalent: "")
        let sizeSubmenu = NSMenu()
        for sz in [11, 12, 13, 14, 15, 16, 18, 20, 22, 24] {
            let sItem = NSMenuItem(title: "\(sz) pt", action: #selector(menuSelectFontSize(_:)), keyEquivalent: "")
            sItem.target = self
            sItem.tag = sz
            sItem.state = (currentSize == sz) ? .on : .off
            sizeSubmenu.addItem(sItem)
        }
        sizeRoot.submenu = sizeSubmenu
        menu.addItem(sizeRoot)

        // 4.5 Opacity submenu
        let currentOpacityPct = Int((store.settings.cardOpacity * 100).rounded())
        let opacityRoot = NSMenuItem(title: l10n.opacityMenuTitle(currentOpacityPct), action: nil, keyEquivalent: "")
        let opacitySubmenu = NSMenu()
        let opacityPresets: [(String, Double)] = [
            (l10n.opacityOpaque, 1.0),
            ("95%", 0.95),
            ("90%", 0.90),
            ("85%", 0.85),
            ("80%", 0.80),
            ("70%", 0.70),
            ("60%", 0.60)
        ]
        for (label, value) in opacityPresets {
            let oItem = NSMenuItem(title: label, action: #selector(menuSelectOpacity(_:)), keyEquivalent: "")
            oItem.target = self
            oItem.representedObject = value
            oItem.state = abs(store.settings.cardOpacity - value) < 0.01 ? .on : .off
            opacitySubmenu.addItem(oItem)
        }
        opacityRoot.submenu = opacitySubmenu
        menu.addItem(opacityRoot)

        // 5. Ribbon position submenu
        let posRoot = NSMenuItem(title: l10n.ribbonPositionMenuTitle, action: nil, keyEquivalent: "")
        let posSubmenu = NSMenu()
        let presets: [(String, Double)] = [
            (l10n.ribbonPosTop, 0.08),
            (l10n.ribbonPosUpperDefault, 0.24),
            (l10n.ribbonPosCenter, 0.40),
            (l10n.ribbonPosLower, 0.56),
            (l10n.ribbonPosBottom, 0.70)
        ]
        for (label, ratio) in presets {
            let pItem = NSMenuItem(title: label, action: #selector(menuSelectRibbonPosition(_:)), keyEquivalent: "")
            pItem.target = self
            pItem.representedObject = ratio
            pItem.state = abs(store.settings.ribbonVerticalRatio - ratio) < 0.05 ? .on : .off
            posSubmenu.addItem(pItem)
        }
        posSubmenu.addItem(.separator())
        let upItem = NSMenuItem(title: l10n.nudgeUp, action: #selector(menuNudgeUp), keyEquivalent: "")
        upItem.target = self
        posSubmenu.addItem(upItem)
        let downItem = NSMenuItem(title: l10n.nudgeDown, action: #selector(menuNudgeDown), keyEquivalent: "")
        downItem.target = self
        posSubmenu.addItem(downItem)
        posRoot.submenu = posSubmenu
        menu.addItem(posRoot)

        // 6. Toggle ribbons visibility
        let visItem = NSMenuItem(title: l10n.showEdgeRibbons, action: #selector(menuToggleRibbons), keyEquivalent: "")
        visItem.target = self
        visItem.state = store.settings.ribbonsVisible ? .on : .off
        menu.addItem(visItem)

        // 7. Language submenu (English / 中文)
        let langRoot = NSMenuItem(title: l10n.languageMenuTitle, action: nil, keyEquivalent: "")
        let langSubmenu = NSMenu()
        for lang in AppLanguage.allCases {
            let langItem = NSMenuItem(title: lang.menuTitle, action: #selector(menuSelectLanguage(_:)), keyEquivalent: "")
            langItem.target = self
            langItem.representedObject = lang.rawValue
            langItem.state = (store.settings.language == lang) ? .on : .off
            langSubmenu.addItem(langItem)
        }
        langRoot.submenu = langSubmenu
        menu.addItem(langRoot)

        menu.addItem(.separator())

        // 8. Check for Updates
        let updateTitle: String
        switch updateManager.status {
        case .idle:
            updateTitle = l10n.checkForUpdates
        case .checking:
            updateTitle = l10n.checkingForUpdates
        case .downloading:
            updateTitle = l10n.downloadingUpdate
        }
        let updateItem = NSMenuItem(
            title: updateTitle,
            action: updateManager.status == .idle ? #selector(menuCheckForUpdates) : nil,
            keyEquivalent: ""
        )
        updateItem.target = self
        updateItem.isEnabled = (updateManager.status == .idle)
        menu.addItem(updateItem)

        // 9. Quit
        let quitItem = NSMenuItem(title: l10n.quitApp, action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    private func colorDotImage(for color: NoteColor) -> NSImage {
        let size = NSSize(width: 12, height: 12)
        let image = NSImage(size: size, flipped: false) { rect in
            let inset = rect.insetBy(dx: 1.5, dy: 1.5)
            let path = NSBezierPath(ovalIn: inset)
            color.ribbonNSColor.setFill()
            path.fill()
            color.dotStrokeNSColor.setStroke()
            path.lineWidth = 1.0
            path.stroke()
            return true
        }
        image.isTemplate = false
        return image
    }

    // MARK: - Actions

    @objc private func menuCreateNote() {
        coordinator.createAndOpenNote()
    }

    @objc private func menuOpenNote(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID else { return }
        coordinator.openNote(id: id)
    }

    @objc private func menuSelectFont(_ sender: NSMenuItem) {
        guard let family = sender.representedObject as? String else { return }
        store.setDefaultFont(family: family)
    }

    @objc private func menuOpenFontPicker() {
        guard let button = statusItem.button else { return }
        NSApp.activate(ignoringOtherApps: true)
        fontPopover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        fontPopover.contentViewController?.view.window?.makeKey()
    }

    @objc private func menuSelectFontSize(_ sender: NSMenuItem) {
        store.setDefaultFontSize(Double(sender.tag))
    }

    @objc private func menuSelectOpacity(_ sender: NSMenuItem) {
        guard let value = sender.representedObject as? Double else { return }
        store.setCardOpacity(value)
    }

    @objc private func menuSelectRibbonPosition(_ sender: NSMenuItem) {
        guard let ratio = sender.representedObject as? Double else { return }
        store.setRibbonVerticalRatio(ratio)
    }

    @objc private func menuNudgeUp() {
        store.nudgeRibbonPosition(deltaRatio: -0.06)
    }

    @objc private func menuNudgeDown() {
        store.nudgeRibbonPosition(deltaRatio: 0.06)
    }

    @objc private func menuToggleRibbons() {
        store.setRibbonsVisible(!store.settings.ribbonsVisible)
    }

    @objc private func menuSelectLanguage(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let language = AppLanguage(rawValue: raw) else { return }
        store.setLanguage(language)
    }

    @objc private func menuCheckForUpdates() {
        updateManager.checkForUpdates()
    }

    @objc private func menuQuit() {
        NSApp.terminate(nil)
    }
}
