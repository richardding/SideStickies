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
                .moveToActiveSpace,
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
