import BibleSlidesUI
import Foundation
import Testing

/// ⌘N never wipes a list without asking; the window's Undo and Redo reach the model's steps.
@MainActor
struct NewListAndUndoTests {
    let harness: Harness

    init() throws {
        harness = try Harness()
    }

    // MARK: - New List

    @Test func aNewListWithEntriesAsksFirst() async {
        let model = await harness.model()
        await model.read("Ин 3:16")
        model.requestNewList()
        #expect(model.pendingNewList)
        #expect(model.screen == .workspace && model.entries.count == 1, "nothing is cleared before the answer")

        model.cancelNewList()
        #expect(!model.pendingNewList)
        #expect(model.entries.count == 1)

        model.requestNewList()
        model.confirmNewList()
        #expect(!model.pendingNewList)
        #expect(model.screen == .paste)
        #expect(model.entries.isEmpty && model.pasteText.isEmpty)
    }

    @Test func aNewListWithoutEntriesOrOnPasteGoesStraight() async {
        let model = await harness.model()
        model.pasteText = "Ин 3:16"
        model.requestNewList()
        #expect(!model.pendingNewList)
        #expect(model.pasteText.isEmpty)

        await model.read("Ин 3:16")
        model.remove(model.entries[0].id)
        model.requestNewList()
        #expect(!model.pendingNewList)
        #expect(model.screen == .paste)
    }

    // MARK: - The window's undo manager

    @Test func theWindowsUndoAndRedoReachTheModelsSteps() async {
        let model = await harness.model()
        let manager = UndoManager()
        manager.groupsByEvent = false
        model.undoManager = manager
        await model.read("Ин 3:16")
        #expect(!manager.canUndo, "reading a list starts afresh")

        manager.beginUndoGrouping()
        model.setMode(.onePerVerse)
        manager.endUndoGrouping()
        #expect(manager.canUndo)

        manager.undo()
        #expect(model.workspace.job.mode == .joinIfFits)
        #expect(manager.canRedo)
        manager.redo()
        #expect(model.workspace.job.mode == .onePerVerse)
        #expect(manager.canUndo && !manager.canRedo)
        await model.settled()
    }

    @Test func aNewListClearsTheWindowsSteps() async {
        let model = await harness.model()
        let manager = UndoManager()
        manager.groupsByEvent = false
        model.undoManager = manager
        await model.read("Ин 3:16")
        manager.beginUndoGrouping()
        model.setMode(.onePerVerse)
        manager.endUndoGrouping()
        model.newList()
        #expect(!manager.canUndo && !manager.canRedo)
        await model.settled()
    }

    // MARK: - The toolbar's Undo and Redo

    /// One event's worth of undo, as the window's manager groups it.
    private func step(_ manager: UndoManager, _ action: () -> Void) {
        manager.beginUndoGrouping()
        action()
        manager.endUndoGrouping()
    }

    @Test func theToolbarsUndoAndRedoTakeTheMenusStepsAndKeepThemInStep() async {
        let model = await harness.model()
        let manager = UndoManager()
        manager.groupsByEvent = false
        model.undoManager = manager
        await model.read("Ин 3:16")
        step(manager) { model.setMode(.onePerVerse) }
        step(manager) { model.setMode(.fillSlides) }

        model.undoFromToolbar()
        #expect(model.workspace.job.mode == .onePerVerse)
        // The menu's Undo goes on from there: the window's stack moved with the model's.
        manager.undo()
        #expect(model.workspace.job.mode == .joinIfFits)
        #expect(!model.canUndo && !manager.canUndo)

        model.redoFromToolbar()
        #expect(model.workspace.job.mode == .onePerVerse)
        manager.redo()
        #expect(model.workspace.job.mode == .fillSlides)
        #expect(!model.canRedo && !manager.canRedo)

        // And from the menu's step back to the toolbar's.
        manager.undo()
        model.undoFromToolbar()
        #expect(model.workspace.job.mode == .joinIfFits)
        #expect(model.canUndo == manager.canUndo && model.canRedo == manager.canRedo)
        await model.settled()
    }

    @Test func theToolbarsUndoTakesWhatTheMenusWouldAFieldsTypingFirst() async {
        let model = await harness.model()
        let manager = UndoManager()
        manager.groupsByEvent = false
        model.undoManager = manager
        await model.read("Ин 3:16")
        step(manager) { model.setMode(.onePerVerse) }
        // A focused field's typing goes to the same manager, after the model's step.
        final class Field { var text = "Ин 3" }
        let field = Field()
        step(manager) {
            field.text = "Ин 3:1"
            manager.registerUndo(withTarget: field) { $0.text = "Ин 3" }
        }

        model.undoFromToolbar()
        #expect(field.text == "Ин 3", "the typing goes first, as with ⌘Z")
        #expect(model.workspace.job.mode == .onePerVerse)
        model.undoFromToolbar()
        #expect(model.workspace.job.mode == .joinIfFits)
        await model.settled()
    }

    @Test func withoutAWindowTheToolbarsUndoAndRedoAreTheModels() async {
        let model = await harness.model()
        await model.read("Ин 3:16")
        model.setMode(.onePerVerse)
        model.undoFromToolbar()
        #expect(model.workspace.job.mode == .joinIfFits)
        model.redoFromToolbar()
        #expect(model.workspace.job.mode == .onePerVerse)
        await model.settled()
    }

    @Test func theToolbarsUndoAndRedoAreOnOnlyWithAStepToTake() async {
        let model = await harness.model()
        await model.read("Ин 3:16")
        #expect(!model.canUndoFromToolbar && !model.canRedoFromToolbar)
        model.setMode(.onePerVerse)
        #expect(model.canUndoFromToolbar && !model.canRedoFromToolbar)
        model.undoFromToolbar()
        #expect(!model.canUndoFromToolbar && model.canRedoFromToolbar)
        await model.settled()
    }

    @Test func theToolbarsUndoAndRedoAreOffWhileASheetIsOpen() async {
        let model = await harness.model()
        await model.read("Ин 3:16")
        model.setMode(.onePerVerse)
        model.setMode(.fillSlides)
        model.undo()
        #expect(model.canUndoFromToolbar && model.canRedoFromToolbar)

        model.openThemeSheet()
        #expect(model.isShowingSheet)
        #expect(!model.canUndoFromToolbar && !model.canRedoFromToolbar)
        model.undoFromToolbar()
        model.redoFromToolbar()
        #expect(model.workspace.job.mode == .onePerVerse, "nothing changes behind the sheet")
        await model.settled()
    }
}
