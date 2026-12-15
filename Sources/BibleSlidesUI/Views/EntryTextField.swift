import AppKit
import SwiftUI

/// A one-line field for a reference: the add field at the foot of the list and the field of a
/// row edited in place; the builder writes into the same fields. The system's text field,
/// because it hands ↑ ↓ Tab ↩ Esc over cleanly (SwiftUI's doesn't) and keeps the line breaks of
/// pasted lines (a list pasted into it adds an entry per line); nothing is corrected or replaced
/// as you type.
///
/// It takes the caret whenever `isFocused` turns true, and says when it took it (a click, Tab) and
/// when it lost it. A text the model sets while it has the caret (a click in the builder) replaces
/// its text as one change of the field's own, the caret after it. Its typing is undone by the
/// window's undo manager, like any text field's.
struct EntryTextField: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String
    /// VoiceOver's name for it.
    let label: String
    let isFocused: Bool
    /// The system's rounded bezel and focus ring; without them (the add field's capsule draws
    /// both) the bare text on a clear ground.
    var isBordered = true
    /// It took the caret.
    var onFocus: () -> Void = {}
    /// ↑ ↓ Tab ↩ Esc, while it has the caret: returns whether the key was taken. A key not taken
    /// does what it does in a field (Tab moves to the next control).
    var onKey: (EntryKey) -> Bool = { _ in false }
    /// It lost the caret.
    var onBlur: () -> Void = {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> ReferenceField {
        let field = ReferenceField(string: text)
        field.placeholderString = placeholder
        field.font = NSFont.preferredFont(forTextStyle: .body)
        if isBordered {
            field.bezelStyle = .roundedBezel
        } else {
            field.isBezeled = false
            field.isBordered = false
            field.drawsBackground = false
            field.focusRingType = .none
        }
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
        let editor = field.currentEditor() as? NSTextView
        if field.stringValue != text, editor?.hasMarkedText() != true {
            if let editor {
                // One change of the field's own, so ⌘Z in the field takes it back; the caret after it.
                let whole = NSRange(location: 0, length: (editor.string as NSString).length)
                if editor.shouldChangeText(in: whole, replacementString: text) {
                    editor.replaceCharacters(in: whole, with: text)
                    editor.didChangeText()
                }
                editor.selectedRange = NSRange(location: (text as NSString).length, length: 0)
            } else {
                field.stringValue = text
            }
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
            let key: EntryKey? = switch selector {
            case #selector(NSResponder.moveUp(_:)): .up
            case #selector(NSResponder.moveDown(_:)): .down
            case #selector(NSResponder.insertTab(_:)): .tab
            case #selector(NSResponder.insertNewline(_:)): .return
            case #selector(NSResponder.cancelOperation(_:)): .escape
            default: nil
            }
            return key.map(field.onKey) ?? false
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
