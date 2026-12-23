import AppKit
import SwiftUI

struct ChecklistTextView: NSViewRepresentable {
    let noteID: UUID
    @Binding var text: String
    let fontName: String?
    let fontSize: Double
    let textColor: NSColor
    let checkedColor: NSColor
    let onEscape: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.scrollerStyle = .overlay

        let textView = ChecklistNSTextView()
        textView.delegate = context.coordinator
        textView.onEscape = onEscape
        textView.onCheckboxToggled = { [weak coordinator = context.coordinator] in
            coordinator?.syncTextFromView()
        }
        textView.drawsBackground = false
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainerInset = NSSize(width: 2, height: 4)
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.lineFragmentPadding = 2
        textView.insertionPointColor = textColor

        scrollView.documentView = textView
        context.coordinator.textView = textView
        context.coordinator.loadedNoteID = noteID
        context.coordinator.applyAppearance(
            fontName: fontName,
            fontSize: fontSize,
            textColor: textColor,
            checkedColor: checkedColor
        )
        context.coordinator.setStringPreservingStyle(text)

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = context.coordinator.textView else { return }
        textView.onEscape = onEscape

        let noteSwitched = (context.coordinator.loadedNoteID != noteID)
        let styleChanged = context.coordinator.needsStyleUpdate(
            fontName: fontName,
            fontSize: fontSize,
            textColor: textColor,
            checkedColor: checkedColor
        )

        if styleChanged {
            context.coordinator.applyAppearance(
                fontName: fontName,
                fontSize: fontSize,
                textColor: textColor,
                checkedColor: checkedColor
            )
        }

        // Never clobber text while Chinese/Japanese IME is actively composing marked text
        if noteSwitched {
            context.coordinator.loadedNoteID = noteID
            context.coordinator.setStringPreservingStyle(text)
            textView.window?.makeFirstResponder(textView)
        } else if !textView.hasMarkedText() && textView.string != text {
            context.coordinator.setStringPreservingStyle(text)
        } else if styleChanged && !textView.hasMarkedText() {
            context.coordinator.restyleAllLines()
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: ChecklistTextView
        weak var textView: ChecklistNSTextView?
        var loadedNoteID: UUID?

        private var currentFontName: String?
        private var currentFontSize: Double = 0
        private var currentTextColor: NSColor?
        private var currentCheckedColor: NSColor?
        private var isProgrammaticUpdate = false

        init(_ parent: ChecklistTextView) {
            self.parent = parent
        }

        func needsStyleUpdate(fontName: String?, fontSize: Double, textColor: NSColor, checkedColor: NSColor) -> Bool {
            currentFontName != fontName
                || abs(currentFontSize - fontSize) > 0.01
                || currentTextColor != textColor
                || currentCheckedColor != checkedColor
        }

        func applyAppearance(fontName: String?, fontSize: Double, textColor: NSColor, checkedColor: NSColor) {
            currentFontName = fontName
            currentFontSize = fontSize
            currentTextColor = textColor
            currentCheckedColor = checkedColor

            guard let textView else { return }
            let font = FontCatalog.resolvedNSFont(family: fontName, size: fontSize, weight: .regular)
            textView.bodyFont = font
            textView.symbolFont = NSFont.systemFont(ofSize: font.pointSize, weight: .regular)
            textView.bodyTextColor = textColor
            textView.checkedTextColor = checkedColor
            textView.insertionPointColor = textColor
            textView.typingAttributes = textView.defaultTypingAttributes()
        }

        func setStringPreservingStyle(_ newString: String) {
            guard let textView else { return }
            isProgrammaticUpdate = true
            let selected = textView.selectedRange()
            textView.string = newString
            textView.restyleAllLines()
            let maxLen = (textView.string as NSString).length
            let clampedLoc = min(selected.location, maxLen)
            textView.setSelectedRange(NSRange(location: clampedLoc, length: 0))
            isProgrammaticUpdate = false
        }

        func restyleAllLines() {
            textView?.restyleAllLines()
        }

        func syncTextFromView() {
            guard let textView, !isProgrammaticUpdate else { return }
            let latest = textView.string
            if parent.text != latest {
                parent.text = latest
            }
        }

        func textDidChange(_ notification: Notification) {
            guard let textView, !isProgrammaticUpdate else { return }
            if textView.hasMarkedText() {
                return
            }

            isProgrammaticUpdate = true
            textView.convertInlineChecklistShortcutIfNeeded()
            textView.restyleAllLines()
            textView.typingAttributes = textView.defaultTypingAttributes()
            isProgrammaticUpdate = false

            syncTextFromView()
        }
    }
}

final class ChecklistNSTextView: NSTextView {
    static let uncheckedPrefix = "☐ "
    static let checkedPrefix = "☑ "
    static let uncheckedChar: unichar = 0x2610
    static let checkedChar: unichar = 0x2611

    var bodyFont: NSFont = NSFont.systemFont(ofSize: 14.5)
    var symbolFont: NSFont = NSFont.systemFont(ofSize: 14.5)
    var bodyTextColor: NSColor = NSColor.labelColor
    var checkedTextColor: NSColor = NSColor.secondaryLabelColor
    var onEscape: (() -> Void)?
    var onCheckboxToggled: (() -> Void)?

    func defaultParagraphStyle() -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 4.5
        style.paragraphSpacing = 3
        return style
    }

    func defaultTypingAttributes() -> [NSAttributedString.Key: Any] {
        [
            .font: bodyFont,
            .foregroundColor: bodyTextColor,
            .paragraphStyle: defaultParagraphStyle(),
            .strikethroughStyle: 0
        ]
    }

    override func cancelOperation(_ sender: Any?) {
        if hasMarkedText() {
            unmarkText()
            return
        }
        onEscape?()
    }

    override func insertNewline(_ sender: Any?) {
        if hasMarkedText() {
            super.insertNewline(sender)
            return
        }

        let nsText = string as NSString
        let sel = selectedRange()
        let lineRange = nsText.lineRange(for: NSRange(location: sel.location, length: 0))
        let line = nsText.substring(with: lineRange)
        let trimmedLine = line.trimmingCharacters(in: .newlines)

        if trimmedLine == "☐" || trimmedLine == "☐ " || trimmedLine == "☑" || trimmedLine == "☑ " {
            // Empty checklist line -> exit checklist
            let contentRange = NSRange(location: lineRange.location, length: (trimmedLine as NSString).length)
            if shouldChangeText(in: contentRange, replacementString: "") {
                textStorage?.replaceCharacters(in: contentRange, with: "")
                didChangeText()
            }
            return
        }

        if line.hasPrefix(Self.uncheckedPrefix) || line.hasPrefix(Self.checkedPrefix) {
            super.insertNewline(sender)
            insertText(Self.uncheckedPrefix, replacementRange: selectedRange())
            return
        }

        super.insertNewline(sender)
    }

    override func mouseDown(with event: NSEvent) {
        let localPoint = convert(event.locationInWindow, from: nil)
        if toggleCheckboxIfHit(at: localPoint) {
            return
        }
        super.mouseDown(with: event)
    }

    override func mouseMoved(with event: NSEvent) {
        let localPoint = convert(event.locationInWindow, from: nil)
        if checkboxIndex(at: localPoint) != nil {
            NSCursor.pointingHand.set()
        } else {
            super.mouseMoved(with: event)
        }
    }

    private func checkboxIndex(at point: NSPoint) -> Int? {
        guard let layoutManager, let textContainer else { return nil }
        let containerPoint = NSPoint(
            x: point.x - textContainerOrigin.x,
            y: point.y - textContainerOrigin.y
        )
        let nsText = string as NSString
        guard nsText.length > 0 else { return nil }

        var fraction: CGFloat = 0
        let charIndex = layoutManager.characterIndex(
            for: containerPoint,
            in: textContainer,
            fractionOfDistanceBetweenInsertionPoints: &fraction
        )

        // Check charIndex and charIndex - 1 for generous click hit area on the box
        for candidate in [charIndex, charIndex - 1] where candidate >= 0 && candidate < nsText.length {
            let ch = nsText.character(at: candidate)
            if ch == Self.uncheckedChar || ch == Self.checkedChar {
                let glyphIndex = layoutManager.glyphIndexForCharacter(at: candidate)
                var rect = layoutManager.boundingRect(forGlyphRange: NSRange(location: glyphIndex, length: 1), in: textContainer)
                rect = rect.insetBy(dx: -4, dy: -3)
                if rect.contains(containerPoint) {
                    return candidate
                }
            }
        }
        return nil
    }

    private func toggleCheckboxIfHit(at point: NSPoint) -> Bool {
        guard let idx = checkboxIndex(at: point) else { return false }
        let nsText = string as NSString
        let current = nsText.character(at: idx)
        let replacement = (current == Self.uncheckedChar) ? "☑" : "☐"
        let range = NSRange(location: idx, length: 1)

        let prevSelection = selectedRange()
        if shouldChangeText(in: range, replacementString: replacement) {
            textStorage?.replaceCharacters(in: range, with: replacement)
            restyleAllLines()
            setSelectedRange(prevSelection)
            onCheckboxToggled?()
            return true
        }
        return false
    }

    /// Converts leading "[] " or "【】 " into "☐ " as the user types.
    func convertInlineChecklistShortcutIfNeeded() {
        guard let storage = textStorage else { return }
        let nsText = storage.string as NSString
        let sel = selectedRange()
        guard sel.length == 0, sel.location >= 3 else { return }

        let lineRange = nsText.lineRange(for: NSRange(location: sel.location, length: 0))
        let prefixLen = sel.location - lineRange.location
        guard prefixLen == 3 else { return }

        let prefix = nsText.substring(with: NSRange(location: lineRange.location, length: 3))
        if prefix == "[] " || prefix == "【】 " {
            let replaceRange = NSRange(location: lineRange.location, length: 3)
            storage.replaceCharacters(in: replaceRange, with: Self.uncheckedPrefix)
            setSelectedRange(NSRange(location: lineRange.location + 2, length: 0))
        }
    }

    func restyleAllLines() {
        guard let storage = textStorage else { return }
        let fullRange = NSRange(location: 0, length: storage.length)
        guard fullRange.length > 0 else { return }

        let nsText = storage.string as NSString
        let paragraph = defaultParagraphStyle()

        storage.beginEditing()
        storage.setAttributes([
            .font: bodyFont,
            .foregroundColor: bodyTextColor,
            .paragraphStyle: paragraph,
            .strikethroughStyle: 0
        ], range: fullRange)

        var offset = 0
        while offset < nsText.length {
            let lineRange = nsText.lineRange(for: NSRange(location: offset, length: 0))
            let line = nsText.substring(with: lineRange)

            if line.hasPrefix(Self.uncheckedPrefix) || line.hasPrefix(Self.checkedPrefix) {
                // Keep checkbox symbol crisp regardless of selected font family
                let boxRange = NSRange(location: lineRange.location, length: 1)
                storage.addAttribute(.font, value: symbolFont, range: boxRange)

                if line.hasPrefix(Self.checkedPrefix) {
                    storage.addAttribute(.foregroundColor, value: checkedTextColor, range: lineRange)
                    let textStart = lineRange.location + 2
                    var textLen = lineRange.length - 2
                    if line.hasSuffix("\n") { textLen -= 1 }
                    if textLen > 0 {
                        let bodyRange = NSRange(location: textStart, length: textLen)
                        storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: bodyRange)
                    }
                }
            }

            offset = NSMaxRange(lineRange)
        }
        storage.endEditing()
    }
}
