import AppKit
import SwiftUI

/// A one-line field for a reference: the add field at the foot of the list and the field of a
/// row edited in place (the builder, E06-T04, writes into the same fields). The system's text
/// field, because it hands ↩ and Esc over cleanly and keeps the line breaks of pasted lines (a
/// list pasted into it adds an entry per line); nothing is corrected or replaced as you type.
///
/// It takes the caret whenever `isFocused` turns true, and says when it took it (a click, Tab) and
/// when it lost it. Its typing is undone by the window's undo manager, like any text field's.
struct EntryTextField: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String
    /// VoiceOver's name for it.
    let label: String
    let isFocused: Bool
    /// It took the caret.
    var onFocus: () -> Void = {}
    /// ↩.
    var onCommit: () -> Void = {}
    /// Esc.
    var onCancel: () -> Void = {}
    /// It lost the caret.
    var onBlur: () -> Void = {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> ReferenceField {
        let field = ReferenceField(string: text)
        field.placeholderString = placeholder
        field.font = NSFont.preferredFont(forTextStyle: .body)
        field.bezelStyle = .roundedBezel
        field.lineBreakMode = .byTruncatingTail
        field.cell?.wraps = false
        field.cell?.isScrollable = true
        // Not single-line mode: that turns a pasted list's line breaks into spaces.
        field.usesSingleLineMode = false
        field.setAccessibilityLabel(label)
        field.delegate = context.coordinator
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    func updateNSView(_ field: ReferenceField, context: Context) {
        context.coordinator.field = self
        field.onFocus = onFocus
        // Text being composed by an input method isn't the field's text yet.
        if field.stringValue != text, (field.currentEditor() as? NSTextView)?.hasMarkedText() != true {
            field.stringValue = text
        }
        if isFocused, field.currentEditor() == nil {
            // A turn later: SwiftUI may still be moving the window's first responder.
            DispatchQueue.main.async { [weak field] in
                guard let field, let window = field.window, field.currentEditor() == nil else { return }
                window.makeFirstResponder(field)
            }
        }
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var field: EntryTextField

        init(_ field: EntryTextField) {
            self.field = field
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let control = notification.object as? NSTextField, field.text != control.stringValue else { return }
            field.text = control.stringValue
        }

        func controlTextDidEndEditing(_ notification: Notification) {
            field.onBlur()
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            switch selector {
            case #selector(NSResponder.insertNewline(_:)):
                field.onCommit()
            case #selector(NSResponder.cancelOperation(_:)):
                field.onCancel()
            default:
                return false
            }
            return true
        }
    }
}

/// The system's text field, which says when it takes the caret, puts the caret after its text, and
/// types references as they are: no spelling correction or substitution in its field editor.
final class ReferenceField: NSTextField {
    var onFocus: () -> Void = {}

    override func becomeFirstResponder() -> Bool {
        guard super.becomeFirstResponder() else { return false }
        if let editor = currentEditor() as? NSTextView {
            editor.isContinuousSpellCheckingEnabled = false
            editor.isAutomaticSpellingCorrectionEnabled = false
            editor.isAutomaticQuoteSubstitutionEnabled = false
            editor.isAutomaticDashSubstitutionEnabled = false
            editor.isAutomaticTextReplacementEnabled = false
            // The caret after the text, not the text selected: a fix is usually a small one.
            editor.selectedRange = NSRange(location: (editor.string as NSString).length, length: 0)
        }
        onFocus()
        return true
    }
}
