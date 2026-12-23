import AppKit
import SwiftUI

@MainActor
final class MenuBarController: NSObject {
    private let statusItem: NSStatusItem
    private let popover: NSPopover
    private let store: NoteStore
    private let coordinator: WindowCoordinator

    init(store: NoteStore, coordinator: WindowCoordinator) {
        self.store = store
        self.coordinator = coordinator
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        self.popover = NSPopover()
        super.init()

        configureStatusItem()
        configurePopover()
    }

    private func configureStatusItem() {
        guard let button = statusItem.button else { return }
        if let image = NSImage(systemSymbolName: "note.text", accessibilityDescription: "SideStickies") {
            let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
            let configured = image.withSymbolConfiguration(config) ?? image
            configured.isTemplate = true
            button.image = configured
        } else {
            button.title = "S"
        }
        button.toolTip = "SideStickies — 屏幕即时贴"
        button.action = #selector(handleStatusItemClick(_:))
        button.target = self
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    private func configurePopover() {
        popover.behavior = .transient
        popover.animates = true
        let rootView = SettingsPopoverView(
            store: store,
            onOpenNote: { [weak self] id in
                self?.popover.performClose(nil)
                self?.coordinator.openNote(id: id)
            },
            onCreateNote: { [weak self] in
                self?.popover.performClose(nil)
                self?.coordinator.createAndOpenNote()
            },
            onQuit: {
                NSApp.terminate(nil)
            }
        )
        popover.contentViewController = NSHostingController(rootView: rootView)
    }

    @objc private func handleStatusItemClick(_ sender: AnyObject?) {
        guard let event = NSApp.currentEvent else {
            togglePopover()
            return
        }
        if event.type == .rightMouseUp {
            showContextMenu()
        } else {
            togglePopover()
        }
    }

    private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            NSApp.activate(ignoringOtherApps: true)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    private func showContextMenu() {
        let menu = NSMenu()
        let newItem = NSMenuItem(title: "新建便签 (⌃⌥N)", action: #selector(menuCreateNote), keyEquivalent: "")
        newItem.target = self
        menu.addItem(newItem)

        let toggleTitle = store.settings.ribbonsVisible ? "隐藏边缘丝带" : "显示边缘丝带"
        let toggleItem = NSMenuItem(title: toggleTitle, action: #selector(menuToggleRibbons), keyEquivalent: "")
        toggleItem.target = self
        menu.addItem(toggleItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "退出 SideStickies", action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuCreateNote() {
        coordinator.createAndOpenNote()
    }

    @objc private func menuToggleRibbons() {
        store.setRibbonsVisible(!store.settings.ribbonsVisible)
    }

    @objc private func menuQuit() {
        NSApp.terminate(nil)
    }
}
