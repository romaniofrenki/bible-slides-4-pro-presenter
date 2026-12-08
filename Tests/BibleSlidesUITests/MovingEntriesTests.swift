@testable import BibleSlidesUI
import Foundation
import SlidesCore
import Testing

/// Moving entries in the list (IN-8), without any view: a drag's move, ⌥⌘↑ / ⌥⌘↓ on the
/// selected entry, what a moved entry keeps, its undo step, the selection, the rows' dots and a
/// move while a plan is still running. Made-up translations; references only.
@MainActor
struct MovingEntriesTests {
    let harness: Harness

    init() throws {
        harness = try Harness()
    }

    private func model(_ list: String) async -> AppModel {
        let model = await harness.model()
        await model.read(list)
        return model
    }

    /// A model over `list`, with a window's undo manager that groups only what a test groups:
    /// every change must be made in an `event`.
    private func undoModel(_ list: String) async -> (AppModel, UndoManager) {
        let model = await harness.model()
        let manager = UndoManager()
        manager.groupsByEvent = false
        model.undoManager = manager
        await model.read(list)
        return (model, manager)
    }

    /// `action` as one event of the window: one group on the undo manager.
    private func event(_ manager: UndoManager, _ action: () -> Void) {
        manager.beginUndoGrouping()
        action()
        manager.endUndoGrouping()
    }

    private func texts(_ model: AppModel) -> [String] { model.entries.map(\.text) }

    // MARK: - A drag's move

    @Test func aDragMovesTheRowBeforeTheDestinationAsOneUndoStep() async {
        let (model, manager) = await undoModel("Ин 3:16\nИн 3:17\nИн 3:18")
        let ids = model.entries.map(\.id)
        event(manager) { model.move(entries: [0], to: 3) }
        #expect(texts(model) == ["Ин 3:17", "Ин 3:18", "Ин 3:16"])
        #expect(model.entries.map(\.id) == [ids[1], ids[2], ids[0]])

        manager.undo()
        #expect(model.entries.map(\.id) == ids)
        #expect(!manager.canUndo, "one move is one step")
        manager.redo()
        #expect(model.entries.map(\.id) == [ids[1], ids[2], ids[0]])
        await model.settled()
    }

    @Test func aDragMovesARowUp() async {
        let model = await model("Ин 3:16\nИн 3:17\nИн 3:18")
        model.move(entries: [2], to: 0)
        #expect(texts(model) == ["Ин 3:18", "Ин 3:16", "Ин 3:17"])
        await model.settled()
    }

    @Test func aMovedEntryKeepsItsIDColorModeAndBreaks() async {
        let model = await model("Ин 3:16-18\nИн 4:1")
        let moved = model.entries[0].id
        model.setColor(red, for: moved)
        model.setMode(.onePerVerse, for: moved)
        await model.settled()
        guard case .planned(let passage) = model.output?.results[moved] else {
            Issue.record("the entry should be planned")
            return
        }
        model.setDecision(.newSlide, unit: passage.units[1].id, entry: moved)
        let before = model.entries[0]

        model.move(entries: [0], to: 2)
        #expect(model.entries[1] == before)
        #expect(model.entries[1].id == moved)
        await model.settled()
        #expect(model.groups.map(\.entryID) == [model.entries[0].id, moved])
        #expect(model.groups[1].color == red)
    }

    @Test func severalRowsFromTheSystemMoveAsABlockInTheirOrder() async {
        let (model, manager) = await undoModel("Ин 1:1\nИн 2:1\nИн 3:1\nИн 4:1")
        event(manager) { model.move(entries: [0, 2], to: 4) }
        #expect(texts(model) == ["Ин 2:1", "Ин 4:1", "Ин 1:1", "Ин 3:1"])
        manager.undo()
        #expect(texts(model) == ["Ин 1:1", "Ин 2:1", "Ин 3:1", "Ин 4:1"])
        #expect(!manager.canUndo)
        await model.settled()
    }

    // A move that changes nothing is called outside any undo group: the manager doesn't group by
    // event, so a step registered there would raise at once (and an empty group, as `event`
    // leaves, would count as a step of the manager's own).

    @Test func offsetsAndDestinationsOutsideTheListDontCrash() async {
        let (model, manager) = await undoModel("Ин 1:1\nИн 2:1")
        model.move(entries: [7], to: 0)
        model.move(entries: [], to: 1)
        #expect(texts(model) == ["Ин 1:1", "Ин 2:1"])
        #expect(!manager.canUndo && !model.canUndo)
        event(manager) { model.move(entries: [0], to: 9) }
        #expect(texts(model) == ["Ин 2:1", "Ин 1:1"])
        await model.settled()
    }

    // MARK: - Nothing changes: no step

    @Test func aMoveThatChangesNothingAddsNoUndoStep() async {
        let (model, manager) = await undoModel("Ин 1:1\nИн 2:1\nИн 3:1")
        // Before itself and after itself: the same place.
        model.move(entries: [1], to: 1)
        model.move(entries: [1], to: 2)
        model.selection = model.entries[0].id
        model.moveSelection(by: -1)
        model.selection = model.entries[2].id
        model.moveSelection(by: 1)
        #expect(texts(model) == ["Ин 1:1", "Ин 2:1", "Ин 3:1"])
        #expect(!manager.canUndo && !model.canUndo)
        await model.settled()
    }

    @Test func aListOfOneEntryHasNothingToMove() async {
        let (model, manager) = await undoModel("Ин 3:16")
        model.selection = model.entries[0].id
        #expect(!model.canMoveSelectionUp)
        #expect(!model.canMoveSelectionDown)
        model.moveSelection(by: 1)
        model.moveSelection(by: -1)
        model.move(entries: [0], to: 0)
        model.move(entries: [0], to: 1)
        #expect(texts(model) == ["Ин 3:16"])
        #expect(!manager.canUndo && !model.canUndo)
    }

    // MARK: - The keys and the selection

    @Test func theKeysAreOffAtTheEndsAndWithoutASelection() async {
        let model = await model("Ин 1:1\nИн 2:1\nИн 3:1")
        #expect(!model.canMoveSelectionUp && !model.canMoveSelectionDown)
        model.selection = model.entries[0].id
        #expect(!model.canMoveSelectionUp && model.canMoveSelectionDown)
        model.selection = model.entries[1].id
        #expect(model.canMoveSelectionUp && model.canMoveSelectionDown)
        model.selection = model.entries[2].id
        #expect(model.canMoveSelectionUp && !model.canMoveSelectionDown)
        model.openThemeSheet()
        #expect(!model.canMoveSelectionUp, "nothing changes the list behind a sheet")
        model.closeThemeSheet()
    }

    @Test func theSelectedEntryMovesOnePlaceAndStaysSelected() async {
        let (model, manager) = await undoModel("Ин 1:1\nИн 2:1\nИн 3:1")
        let moved = model.entries[1].id
        model.selection = moved
        event(manager) { model.moveSelection(by: -1) }
        #expect(texts(model) == ["Ин 2:1", "Ин 1:1", "Ин 3:1"])
        #expect(model.selection == moved)
        #expect(model.reviewAnnouncement == "Moved Ин 2:1")
        event(manager) { model.moveSelection(by: 1) }
        event(manager) { model.moveSelection(by: 1) }
        #expect(texts(model) == ["Ин 1:1", "Ин 3:1", "Ин 2:1"])
        #expect(model.selection == moved)

        manager.undo()
        #expect(texts(model) == ["Ин 1:1", "Ин 2:1", "Ин 3:1"])
        #expect(model.selection == moved)
        manager.redo()
        #expect(texts(model) == ["Ин 1:1", "Ин 3:1", "Ин 2:1"])
        #expect(model.selection == moved)
        await model.settled()
    }

    @Test func aDraggedRowBecomesTheSelection() async {
        let model = await model("Ин 1:1\nИн 2:1\nИн 3:1")
        model.selection = model.entries[0].id
        let dragged = model.entries[2].id
        model.move(entries: [2], to: 1)
        #expect(model.selection == dragged)
        // A block keeps the selection when it is in it.
        model.move(entries: [0, 1], to: 3)
        #expect(model.selection == dragged)
        await model.settled()
    }

    @Test func addingAndRemovingAfterMovesLandNextToTheSelection() async {
        let model = await model("Ин 1:1\nИн 2:1\nИн 3:1")
        let moved = model.entries[0].id
        model.selection = moved
        model.moveSelection(by: 1)
        model.moveSelection(by: 1)
        model.moveSelection(by: -1)
        #expect(texts(model) == ["Ин 2:1", "Ин 1:1", "Ин 3:1"])

        model.addText = "Ин 4:1"
        model.commitAdd()
        #expect(texts(model) == ["Ин 2:1", "Ин 1:1", "Ин 4:1", "Ин 3:1"])
        model.selection = moved
        model.removeSelection()
        #expect(texts(model) == ["Ин 2:1", "Ин 4:1", "Ин 3:1"])
        #expect(model.selection == model.entries[1].id)
        await model.settled()
    }

    // MARK: - Colors and planning

    @Test func aPaletteColorFollowsThePlaceAtOnceAndAnOwnColorMovesWithItsEntry() async {
        let model = await model("Ин 1:1\nИн 2:1\nИн 3:1")
        let palette = Palette.standard
        model.setColor(red, for: model.entries[2].id)
        await model.settled()
        #expect(model.reviewRows.map(\.color) == [palette.color(at: 0), palette.color(at: 1), red])

        model.move(entries: [0], to: 3)
        #expect(model.isPlanning, "the dots change before the plan ends")
        #expect(model.reviewRows.map(\.text) == ["Ин 2:1", "Ин 3:1", "Ин 1:1"])
        #expect(model.reviewRows.map(\.color) == [palette.color(at: 0), red, palette.color(at: 1)])
        await model.settled()
        #expect(model.reviewRows.map(\.color) == model.groups.map(\.color))
    }

    @Test func anEntryThatGivesNoSlidesTakesNoPaletteColorWhenMoved() async {
        let model = await model("Нечто 1:1\nИн 2:1\nИн 3:1")
        model.move(entries: [0], to: 3)
        let palette = Palette.standard
        #expect(model.reviewRows.map(\.color) == [palette.color(at: 0), palette.color(at: 1), nil])
        await model.settled()
    }

    @Test(.timeLimit(.minutes(1)))
    func aMoveDuringAReplanEndsWithTheNewestPlanInTheListsOrder() async {
        let gate = GateMeasurer(blockingOn: "И 4:")
        let model = await harness.model(measurer: gate)
        // The list's plan waits on the gate, in the old order.
        model.pasteText = "Ин 4:1\nИн 2:1\nИн 3:1"
        model.readList()
        #expect(model.isPlanning)
        model.fix(model.entries[0].id, text: "Ин 1:1")
        model.move(entries: [0], to: 3)
        let order = model.entries.map(\.id)
        await waitUntil { !model.isPlanning }
        #expect(model.groups.compactMap(\.entryID) == order)
        #expect(model.preview.groups.map(\.id) == order)

        gate.open()
        await model.settled()
        #expect(model.groups.compactMap(\.entryID) == order)
        #expect(model.preview.groups.map(\.id) == order)
        #expect(model.reviewRows.map(\.color) == model.groups.map(\.color))
    }
}
