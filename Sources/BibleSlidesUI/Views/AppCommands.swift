import AppKit
import SwiftUI

/// The menus: every action of the window with its shortcut. Those whose ticket isn't built yet
/// are there, with their shortcut, and off.
struct AppCommands: Commands {
    let model: AppModel

    var body: some Commands {
        // The app menu: the theme and its boxes (TH-3) and the translations.
        CommandGroup(after: .appSettings) {
            Button("Theme…") { model.openThemeSheet() }
                .keyboardShortcut("t", modifiers: [.command, .shift])
                .disabled(!model.canOpenThemeSheet)
            // The sources the pickers offer; one to import or remove (SRC-4, SRC-5).
            Button("Translations…") { model.openTranslationsSheet() }
                .keyboardShortcut("l", modifiers: [.command, .option])
                .disabled(!model.canOpenTranslationsSheet)
        }
        CommandGroup(replacing: .newItem) {
            // The one window starts over; never a second window.
            // Asks first when the workspace has entries.
            Button("New List") { model.requestNewList() }
                .keyboardShortcut("n")
                .disabled(!model.canStartNewList)
            Button("Open List…") { openList() }
                .keyboardShortcut("o")
                .disabled(!model.canOpenList)
        }
        CommandGroup(replacing: .saveItem) {
            Button("Export…") { model.openExport() }
                .keyboardShortcut("e")
                .disabled(!model.canOpenExport)
        }
        // Edit ▸ Undo and Redo are the system's: a focused text field undoes its typing, and
        // otherwise the window's undo manager undoes the model's steps (`AppModel.undoManager`).
        CommandMenu("List") {
            Button("Read the List") { model.readList() }
                .keyboardShortcut(.return)
                .disabled(!model.canReadList)
            // The caret to the add field at the foot of the list.
            Button("Add Reference") { model.focusAddField() }
                .keyboardShortcut("l")
                .disabled(!model.canAddReference)
            // The issues, in list order: entries that need attention, slides that overflow or lack a counterpart.
            Button("Next Issue") { model.nextIssue() }
                .keyboardShortcut("'")
                .disabled(!model.canGoToNextIssue)
        }
        // The selected entry: its place in the list (IN-8), its splitting mode (SPL-7) and its breaks.
        CommandMenu("Entry") {
            // ↩ and ⌫ stay the list's: a menu's plain key would take them from the fields. `Delete`
            // shows ⌘⌫ (the list's convention) only while the list has the keys.
            Button("Edit Reference") { model.editSelection() }
                .disabled(!model.canEditSelection)
            Button("Delete") { model.removeSelection() }
                .modifier(ShortcutWhile(model.entryMenuShowsKeys, KeyboardShortcut(.delete, modifiers: .command)))
                .disabled(!model.canRemoveSelection)
            Divider()
            Button("Move Up") { model.moveSelection(by: -1) }
                .keyboardShortcut(.upArrow, modifiers: [.command, .option])
                .disabled(!model.canMoveSelectionUp)
            Button("Move Down") { model.moveSelection(by: 1) }
                .keyboardShortcut(.downArrow, modifiers: [.command, .option])
                .disabled(!model.canMoveSelectionDown)
            Divider()
            EntryModePicker(model: model, entry: model.selection, title: "Splitting")
            Divider()
            Button("Clear Breaks") { model.clearBreaksOfSelection() }
                .disabled(!model.canClearBreaksOfSelection)
        }
        // Breaks by hand on the verse under the large slide's cursor (PRV-3). The plain keys
        // `B`, `J`, `A` and ⌫ do the same in the large view; a plain key is never a menu shortcut.
        CommandMenu("Slide") {
            ForEach(BreakChoice.allCases, id: \.self) { choice in
                Button(choice.title) { model.choose(choice) }
                    .keyboardShortcut(Self.shortcut(of: choice), modifiers: [.command, .option])
                    .disabled(!model.canChoose(choice))
            }
        }
        // Edit ▸ Delete is the system's: the list's delete command (⌫ while it has the focus)
        // removes the selected entry, so the item is on only then (`ReviewPane`).
        CommandGroup(before: .toolbar) {
            Button(model.inspectorMenuTitle) { model.inspectorIsOpen.toggle() }
                .keyboardShortcut("i", modifiers: [.command, .option])
            Divider()
            // The thumbnails' size, as the slider under the slides sets it.
            Button("Larger Slides") { model.preview.enlargeThumbnails() }
                .keyboardShortcut("+")
                .disabled(!model.preview.canEnlargeThumbnails)
            Button("Smaller Slides") { model.preview.shrinkThumbnails() }
                .keyboardShortcut("-")
                .disabled(!model.preview.canShrinkThumbnails)
            // Space does the same, but only in the preview: a plain key is never a menu shortcut.
            Button(model.preview.largeSlideMenuTitle) { model.preview.toggleLargeSlide() }
                .keyboardShortcut("y")
                .disabled(!model.preview.canToggleLargeSlide)
            Divider()
        }
    }

    /// ⌥⌘ and the choice's key: B, J, A, ⌫.
    private static func shortcut(of choice: BreakChoice) -> KeyEquivalent {
        switch choice {
        case .newSlide: "b"
        case .join: "j"
        case .alone: "a"
        case .automatic: .delete
        }
    }

    /// The standard open panel for one file of any kind, as a sheet on the window; the file goes
    /// where a dropped one goes (`dropFile`), which says why when it can't be taken.
    private func openList() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        let model = model
        let open = { (response: NSApplication.ModalResponse) in
            if response == .OK, let file = panel.url { model.dropFile(file) }
        }
        if let window = NSApp.keyWindow ?? NSApp.mainWindow {
            panel.beginSheetModal(for: window, completionHandler: open)
        } else {
            open(panel.runModal())
        }
    }
}

/// A menu item's shortcut, only while `isOn`.
private struct ShortcutWhile: ViewModifier {
    let isOn: Bool
    let shortcut: KeyboardShortcut

    init(_ isOn: Bool, _ shortcut: KeyboardShortcut) {
        self.isOn = isOn
        self.shortcut = shortcut
    }

    @ViewBuilder func body(content: Content) -> some View {
        if isOn { content.keyboardShortcut(shortcut) } else { content }
    }
}
