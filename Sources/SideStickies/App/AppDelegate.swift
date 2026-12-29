import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var store: NoteStore!
    private var coordinator: WindowCoordinator!
    private var updateManager: UpdateManager!
    private var menuBar: MenuBarController!
    private let hotKeyManager = HotKeyManager()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        installEditMainMenu()

        let store = NoteStore()
        self.store = store

        let coordinator = WindowCoordinator(store: store)
        self.coordinator = coordinator

        let updateManager = UpdateManager(store: store, coordinator: coordinator)
        self.updateManager = updateManager

        self.menuBar = MenuBarController(store: store, coordinator: coordinator, updateManager: updateManager)

        hotKeyManager.registerControlOptionN { [weak self] in
            Task { @MainActor in
                self?.coordinator.createAndOpenNote()
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotKeyManager.unregister()
        store?.saveImmediately()
    }

    /// Standard Edit menu so ⌘C/⌘V/⌘X/⌘A/⌘Z work reliably inside NSTextView for LSUIElement apps.
    private func installEditMainMenu() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Quit SideStickies", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redoItem = NSMenuItem(title: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        redoItem.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(redoItem)
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        NSApp.mainMenu = mainMenu
    }
}
