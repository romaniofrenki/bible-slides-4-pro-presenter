import AppKit
import SwiftUI

/// The Paste screen's text area: the system's plain text view in its scroll view, in the body text
/// style, with the caret in it once it is in the window. A file dropped on it goes to `dropFile`:
/// the system's text view would type the file's path instead. `isTargeted` is true while a file is
/// over it. Tab and Shift-Tab move to the next and previous control: a list never needs a tab.
///
/// Its own typing is undone by the window's undo manager, like any text view's; a text set by the
/// model (a dropped file, a new list) replaces the whole text as one undoable change.
struct PasteTextArea: NSViewRepresentable {
    @Binding var text: String
    @Binding var isTargeted: Bool
    let dropFile: @MainActor (URL) -> Void

    /// The system's body text style.
    static let font = NSFont.preferredFont(forTextStyle: .body)
    /// The example the empty area shows, and VoiceOver's hint.
    static let example = "Ин 3:16; Притчи 9:1-6"
    /// The space between the area's edges and the text.
    static let inset = NSSize(width: 6, height: 8)

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = FileDropTextView.scrollableTextView()
        scrollView.drawsBackground = false
        scrollView.autohidesScrollers = true
        let textView = scrollView.documentView as! FileDropTextView
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.drawsBackground = false
        textView.font = Self.font
        textView.textColor = .textColor
        textView.textContainerInset = Self.inset
        // References aren't words: nothing is corrected or replaced as they are typed.
        textView.isContinuousSpellCheckingEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.setAccessibilityLabel("List of references")
        textView.setAccessibilityHelp("For example: \(Self.example)")
        textView.string = text
        textView.delegate = context.coordinator
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.area = self
        guard let textView = scrollView.documentView as? FileDropTextView else { return }
        textView.onFile = { dropFile($0) }
        textView.onTargeted = { targeted in
            if isTargeted != targeted { isTargeted = targeted }
        }
        guard textView.string != text, !textView.hasMarkedText() else { return }
        // As an edit of the text view's own, so the undo manager's typing steps stay in step.
        let whole = NSRange(location: 0, length: (textView.string as NSString).length)
        if textView.shouldChangeText(in: whole, replacementString: text) {
            textView.replaceCharacters(in: whole, with: text)
            textView.didChangeText()
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var area: PasteTextArea

        init(_ area: PasteTextArea) {
            self.area = area
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView, area.text != textView.string else { return }
            area.text = textView.string
        }

        /// Tab and Shift-Tab leave the area, so the controls under it can be reached by the keyboard.
        /// When the window's key view loop doesn't move on from the area, the area's own next or
        /// previous valid key view takes the focus.
        func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            guard let window = textView.window else { return false }
            switch selector {
            case #selector(NSResponder.insertTab(_:)):
                window.selectNextKeyView(nil)
                if window.firstResponder === textView, let next = textView.nextValidKeyView {
                    window.makeFirstResponder(next)
                }
            case #selector(NSResponder.insertBacktab(_:)):
                window.selectPreviousKeyView(nil)
                if window.firstResponder === textView, let previous = textView.previousValidKeyView {
                    window.makeFirstResponder(previous)
                }
            default:
                return false
            }
            return true
        }
    }
}

/// The system's text view, but a dragged file is handed over instead of typed as its path; text
/// dragged in is taken as usual. It takes the caret when it first comes into a window.
final class FileDropTextView: NSTextView {
    var onFile: ((URL) -> Void)?
    var onTargeted: ((Bool) -> Void)?
    private var tookFocus = false

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard !tookFocus, window != nil else { return }
        tookFocus = true
        // A turn later: SwiftUI sets the window's first responder while it builds the window.
        DispatchQueue.main.async { [weak self] in
            guard let self, let window = self.window else { return }
            window.makeFirstResponder(self)
        }
    }

    /// The first file the drag carries; nil for a drag of text or of anything else.
    private func file(in drag: NSDraggingInfo) -> URL? {
        drag.draggingPasteboard.readObjects(forClasses: [NSURL.self],
                                            options: [.urlReadingFileURLsOnly: true])?.first as? URL
    }

    override func draggingEntered(_ drag: NSDraggingInfo) -> NSDragOperation {
        guard file(in: drag) != nil else { return super.draggingEntered(drag) }
        onTargeted?(true)
        return .copy
    }

    override func draggingUpdated(_ drag: NSDraggingInfo) -> NSDragOperation {
        file(in: drag) != nil ? .copy : super.draggingUpdated(drag)
    }

    override func draggingExited(_ drag: NSDraggingInfo?) {
        onTargeted?(false)
        super.draggingExited(drag)
    }

    override func prepareForDragOperation(_ drag: NSDraggingInfo) -> Bool {
        file(in: drag) != nil || super.prepareForDragOperation(drag)
    }

    override func performDragOperation(_ drag: NSDraggingInfo) -> Bool {
        guard let file = file(in: drag) else { return super.performDragOperation(drag) }
        onTargeted?(false)
        onFile?(file)
        return true
    }

    override func concludeDragOperation(_ drag: NSDraggingInfo?) {
        if let drag, file(in: drag) != nil { return }
        super.concludeDragOperation(drag)
    }

    override func draggingEnded(_ drag: NSDraggingInfo) {
        onTargeted?(false)
        super.draggingEnded(drag)
    }
}
