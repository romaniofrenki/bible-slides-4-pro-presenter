import AppKit
import SwiftUI

/// The menus: every action of the window with its shortcut. Those whose ticket isn't built yet
/// are there, with their shortcut, and off.
struct AppCommands: Commands {
    let model: AppModel

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            // The one window starts over; never a second window.
            Button("New List") { model.newList() }
                .keyboardShortcut("n")
        }
        CommandGroup(replacing: .saveItem) {
            // E06-T06: the Export sheet.
            Button("Export…") {}
                .keyboardShortcut("e")
                .disabled(true)
        }
        CommandGroup(replacing: .undoRedo) {
            Button("Undo") { undo(redo: false) }
                .keyboardShortcut("z")
                .disabled(!model.undoIsOn)
            Button("Redo") { undo(redo: true) }
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .disabled(!model.redoIsOn)
        }
        CommandMenu("List") {
            Button("Read the List") { model.readList() }
                .keyboardShortcut(.return)
                .disabled(!model.canReadList)
            // E06-T03: the add field and the builder.
            Button("Add") {}
                .keyboardShortcut("l")
                .disabled(true)
            // E06-T03: walking through the entries that need attention.
            Button("Next Issue") {}
                .keyboardShortcut("'")
                .disabled(true)
        }
        CommandGroup(before: .toolbar) {
            Button("Show or Hide Inspector") { model.inspectorIsOpen.toggle() }
                .keyboardShortcut("i", modifiers: [.command, .option])
            Divider()
        }
    }

    /// On Paste, the text being typed has its own steps; in the workspace, the model's.
    private func undo(redo: Bool) {
        if model.undoesTextEditing {
            NSApp.sendAction(redo ? Selector(("redo:")) : Selector(("undo:")), to: nil, from: nil)
        } else if redo {
            model.redo()
        } else {
            model.undo()
        }
    }
}
