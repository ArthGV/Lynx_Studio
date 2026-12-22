import AppKit
import SwiftUI

/// A plain-text editor that colours Lynx and underlines one line.
struct CodeEditor: NSViewRepresentable {
    static let inset: CGFloat = 8

    let text: String
    var placeholder = ""
    var errorLine: Int?
    let onChange: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let view = CodeTextView(usingTextLayoutManager: false)
        view.delegate = context.coordinator
        view.font = .monospacedSystemFont(ofSize: Theme.codeSize, weight: .regular)
        view.textColor = NSColor(Theme.ink)
        view.drawsBackground = false
        view.isRichText = false
        view.allowsUndo = true
        view.textContainerInset = NSSize(width: 0, height: Self.inset)
        view.textContainer?.lineFragmentPadding = 0
        view.autoresizingMask = .width
        view.isVerticallyResizable = true
        view.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        // Lynx only knows straight quotes and plain dashes.
        view.isAutomaticQuoteSubstitutionEnabled = false
        view.isAutomaticDashSubstitutionEnabled = false
        view.isAutomaticTextReplacementEnabled = false
        view.isAutomaticSpellingCorrectionEnabled = false
        view.setAccessibilityLabel("Lynx script")

        let scroll = NSScrollView()
        scroll.documentView = view
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let view = scroll.documentView as? CodeTextView else { return }
        context.coordinator.parent = self
        view.insertionPointColor = NSColor(context.environment.accent.mark)
        view.placeholder = placeholder
        // Not while an accent or accented letter is being composed: replacing the text would break it.
        if view.string != text && !view.hasMarkedText() { view.string = text }
        view.colour(accent: context.environment.accent, errorLine: errorLine)
    }

    @MainActor final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: CodeEditor
        init(_ parent: CodeEditor) { self.parent = parent }

        func textDidChange(_ notification: Notification) {
            guard let view = notification.object as? NSTextView else { return }
            parent.onChange(view.string)
        }
    }
}

private final class CodeTextView: NSTextView {
    var placeholder = "" {
        didSet { if placeholder != oldValue { needsDisplay = true } }
    }

    func colour(accent: Accent, errorLine: Int?) {
        guard let layout = layoutManager else { return }
        // Temporary attributes only change the drawing, so they never enter the undo history.
        let whole = NSRange(location: 0, length: (string as NSString).length)
        for key in [NSAttributedString.Key.foregroundColor, .underlineStyle, .underlineColor] {
            layout.removeTemporaryAttribute(key, forCharacterRange: whole)
        }
        for token in Tokenizer.tokens(in: string) {
            let color: Color? = switch token.kind {
            case .keyword: accent.mark
            case .comment: Theme.dim
            case .text, .number, .identifier, .symbol: nil
            }
            guard let color else { continue }
            layout.addTemporaryAttribute(.foregroundColor, value: NSColor(color), forCharacterRange: token.range)
        }
        if let errorLine, let range = range(ofLine: errorLine) {
            let style = NSUnderlineStyle.thick.rawValue | NSUnderlineStyle.patternDot.rawValue
            layout.addTemporaryAttributes([.underlineStyle: style, .underlineColor: NSColor(Theme.error)], forCharacterRange: range)
        }
    }

    private func range(ofLine wanted: Int) -> NSRange? {
        var line = 0
        var found: NSRange?
        let whole = string as NSString
        whole.enumerateSubstrings(in: NSRange(location: 0, length: whole.length), options: .byLines) { _, range, _, stop in
            line += 1
            if line == wanted {
                found = range
                stop.pointee = true
            }
        }
        return found
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard string.isEmpty, let font else { return }
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor(Theme.dim)]
        placeholder.draw(at: NSPoint(x: 0, y: textContainerInset.height), withAttributes: attributes)
    }
}
