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
}
