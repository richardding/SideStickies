import AppKit
import SwiftUI

final class StickyCardPanel: NSPanel {
    var onEscape: (() -> Void)?

    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        self.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.floatingWindow)) + 1)
        self.isFloatingPanel = true
        self.hidesOnDeactivate = false
        self.isOpaque = false
        self.backgroundColor = .clear
        self.hasShadow = false
        self.isMovableByWindowBackground = false
        applyVisibility(.everywhere)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown || event.type == .rightMouseDown {
            // Stay non-activating so we never steal frontmost app or block Space switching
            if !isKeyWindow {
                makeKey()
            }
        }
        super.sendEvent(event)
    }

    /// Handle standard editing shortcuts inside a non-activating panel without requiring NSApp.activate.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard let key = event.charactersIgnoringModifiers?.lowercased() else {
            return super.performKeyEquivalent(with: event)
        }
        if flags == .command {
            switch key {
            case "c": return NSApp.sendAction(#selector(NSText.copy(_:)), to: nil, from: self)
            case "v": return NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: self)
            case "x": return NSApp.sendAction(#selector(NSText.cut(_:)), to: nil, from: self)
            case "a": return NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: self)
            case "z": return NSApp.sendAction(Selector(("undo:")), to: nil, from: self)
            default: break
            }
        } else if flags == [.command, .shift], key == "z" {
            return NSApp.sendAction(Selector(("redo:")), to: nil, from: self)
        }
        return super.performKeyEquivalent(with: event)
    }

    override func resignKey() {
        super.resignKey()
        // Clear text editor first responder so the caret disappears immediately on blur
        if firstResponder != nil {
            makeFirstResponder(nil)
        }
    }

    func blurCard() {
        if let textView = firstResponder as? NSTextView, textView.hasMarkedText() {
            textView.unmarkText()
        }
        makeFirstResponder(nil)
        resignKey()
    }

    func applyVisibility(_ scope: VisibilityScope) {
        switch scope {
        case .everywhere:
            self.collectionBehavior = [
                .canJoinAllSpaces,
                .fullScreenAuxiliary,
                .ignoresCycle
            ]
        case .currentSpace:
            self.collectionBehavior = [
                .fullScreenAuxiliary,
                .ignoresCycle
            ]
        }
    }

    override func cancelOperation(_ sender: Any?) {
        // Only dismiss when IME is not actively composing marked text
        if let textView = firstResponder as? NSTextView, textView.hasMarkedText() {
            textView.unmarkText()
            return
        }
        onEscape?()
    }
}
