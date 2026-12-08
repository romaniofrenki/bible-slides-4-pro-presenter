@testable import BibleSlidesUI
import Foundation
import SlidesCore
import Testing

/// Editing and deleting an entry from the row's context menu and the `Entry` menu (E09-T02, IN-6,
/// IN-8), without any view: the actions take the entry they are given, so the row clicked is
/// acted on whichever is selected. Made-up translations; references only.
@MainActor
struct EntryActionsTests {
    let harness: Harness

    init() throws {
        harness = try Harness()
    }

    private func model(_ list: String) async -> AppModel {
        let model = await harness.model()
        await model.read(list)
        return model
    }

    // MARK: - Removing an entry by its ID

    @Test func removingAnotherRowKeepsTheSelection() async {
        let model = await model("Ин 3:16\nИн 4:1\nИн 3:17")
        let entries = model.entries.map(\.id)
        model.selection = entries[0]
        model.reviewFocus = .list
        model.removeEntry(entries[1])
        #expect(model.entries.map(\.text) == ["Ин 3:16", "Ин 3:17"])
        #expect(model.selection == entries[0])
        #expect(model.reviewFocus == .list)
        #expect(model.reviewAnnouncement == "Removed Ин 4:1")
        #expect(model.reviewAnnouncementCount == 1)
    }

    @Test func removingAnotherRowWithNothingSelectedSelectsNothing() async {
        let model = await model("Ин 3:16\nИн 4:1")
        model.selection = nil
        model.removeEntry(model.entries[1].id)
        #expect(model.selection == nil)
        #expect(model.entries.count == 1)
    }

    @Test func removingTheSelectedRowSelectsTheNextThePreviousAtTheEndAndFocusesTheFieldWithNoneLeft() async {
        let model = await model("Ин 3:16\nИн 4:1\nИн 3:17")
        let entries = model.entries.map(\.id)
        model.selection = entries[1]
        model.removeEntry(entries[1])
        #expect(model.selection == entries[2], "the next")
        model.removeEntry(entries[2])
        #expect(model.selection == entries[0], "the previous at the end")
        model.reviewFocus = .list
        model.removeEntry(entries[0])
        #expect(model.entries.isEmpty)
        #expect(model.selection == nil)
        #expect(model.reviewFocus == .addField)
    }

    /// `removeSelection` is `removeEntry` of the selected one.
    @Test func removingTheSelectionIsRemovingItsEntry() async {
        let byID = await model("Ин 3:16\nИн 4:1\nИн 3:17")
        let bySelection = await model("Ин 3:16\nИн 4:1\nИн 3:17")
        byID.selection = byID.entries[1].id
        bySelection.selection = bySelection.entries[1].id
        byID.removeEntry(byID.entries[1].id)
        bySelection.removeSelection()
        #expect(byID.entries.map(\.text) == bySelection.entries.map(\.text))
        #expect(byID.reviewAnnouncement == bySelection.reviewAnnouncement)
        #expect(byID.entries.firstIndex { $0.id == byID.selection } == bySelection.entries.firstIndex { $0.id == bySelection.selection })
    }

    @Test func removingAnEntryIsOneUndoStepWhichPutsItBack() async {
        let model = await model("Ин 3:16\nИн 4:1\nИн 3:17")
        let removed = model.entries[1]
        model.selection = model.entries[0].id
        model.removeEntry(removed.id)
        model.undo()
        #expect(model.entries.map(\.text) == ["Ин 3:16", "Ин 4:1", "Ин 3:17"])
        #expect(model.entries[1].id == removed.id)
        model.redo()
        #expect(model.entries.map(\.text) == ["Ин 3:16", "Ин 3:17"])
    }

    @Test func removingTheRowBeingEditedEndsItsEdit() async {
        let model = await model("Ин 3:16\nИн 4:1")
        let entry = model.entries[0].id
        model.beginEditing(entry)
        model.editText = "Ин 3:17"
        model.removeEntry(entry)
        #expect(model.editingEntry == nil)
        #expect(model.entries.map(\.text) == ["Ин 4:1"])
    }

    @Test func anEntryThatIsntThereIsNotRemoved() async {
        let model = await model("Ин 3:16")
        let gone = ListEntry(text: "Ин 4:1").id
        #expect(!model.canRemoveEntry(gone))
        model.removeEntry(gone)
        #expect(model.entries.count == 1)
        #expect(model.reviewAnnouncementCount == 0)
    }

    @Test func nothingIsRemovedBehindASheet() async {
        let model = await model("Ин 3:16\nИн 4:1")
        let entry = model.entries[1].id
        #expect(model.canRemoveEntry(entry))
        model.openExport()
        #expect(!model.canRemoveEntry(entry))
        model.removeEntry(entry)
        #expect(model.entries.count == 2)
        model.closeExport()
        #expect(model.canRemoveEntry(entry))
    }

    // MARK: - Editing from a menu

    @Test func editingFromAMenuOpensTheRowsFieldAndSelectsIt() async {
        let model = await model("Ин 3:16\nИн 4:1")
        let entry = model.entries[1].id
        model.selection = model.entries[0].id
        #expect(model.canBeginEditing(entry))
        model.beginEditing(entry)
        #expect(model.editingEntry == entry)
        #expect(model.editText == "Ин 4:1")
        #expect(model.selection == entry)
        #expect(model.reviewFocus == .editing)
        #expect(!model.canBeginEditing(entry), "not while that entry is being edited")
        #expect(model.canBeginEditing(model.entries[0].id))
    }

    @Test func theEditReadIsOneUndoStepAndAnnounced() async {
        let model = await model("Ин 3:16\nИн 4:1")
        let entry = model.entries[1].id
        model.beginEditing(entry)
        model.editText = "Ин 4:2"
        model.commitEditing()
        #expect(model.entries[1].text == "Ин 4:2")
        #expect(model.entries[1].id == entry)
        #expect(model.reviewAnnouncement == "Changed to Ин 4:2")
        model.undo()
        #expect(model.entries[1].text == "Ин 4:1")
    }

    @Test func editingAnotherRowReadsTheEditInProgressFirst() async {
        let model = await model("Ин 3:16\nИн 4:1")
        model.beginEditing(model.entries[0].id)
        model.editText = "Ин 3:17"
        model.beginEditing(model.entries[1].id)
        #expect(model.entries.map(\.text) == ["Ин 3:17", "Ин 4:1"])
        #expect(model.editingEntry == model.entries[1].id)
        #expect(model.editText == "Ин 4:1")
    }

    @Test func nothingIsEditedBehindASheetOrForAnEntryThatIsntThere() async {
        let model = await model("Ин 3:16")
        let entry = model.entries[0].id
        #expect(!model.canBeginEditing(ListEntry(text: "Ин 4:1").id))
        model.beginEditing(ListEntry(text: "Ин 4:1").id)
        #expect(model.editingEntry == nil)
        model.openExport()
        #expect(!model.canBeginEditing(entry))
        model.beginEditing(entry)
        #expect(model.editingEntry == nil)
    }

    // MARK: - Editing asked for from outside the list

    /// `Edit Reference` from a menu, or a double-click, while the add field (or the preview) has the
    /// keys: the list takes them first, and the edit begins once it has them, as ↩ on the list does.
    /// A field in the list takes the caret only from the list.
    @Test func editingAskedForFromTheAddFieldBeginsOnceTheListHasTheKeys() async {
        let model = await model("Ин 3:16\nИн 4:1")
        let entry = model.entries[1].id
        for focus in [ReviewFocus.addField] as [ReviewFocus?] + [nil] {
            model.reviewFocus = focus
            model.requestEditing(entry)
            #expect(model.editingEntry == nil, "not yet: the list hasn't the keys")
            #expect(model.reviewFocus == .list)
            #expect(model.selection == entry)
            model.reviewFocusChanged(.list, isFocused: true)
            #expect(model.editingEntry == entry)
            #expect(model.editText == "Ин 4:1")
            #expect(model.reviewFocus == .editing)
            model.cancelEditing()
            #expect(model.editingEntry == nil)
        }
    }

    @Test func editingAskedForFromTheListOrAnotherRowsFieldBeginsAtOnce() async {
        let model = await model("Ин 3:16\nИн 4:1")
        model.reviewFocus = .list
        model.requestEditing(model.entries[0].id)
        #expect(model.editingEntry == model.entries[0].id)
        model.editText = "Ин 3:17"
        model.requestEditing(model.entries[1].id)
        #expect(model.entries[0].text == "Ин 3:17", "the edit in progress read first")
        #expect(model.editingEntry == model.entries[1].id)
        #expect(model.reviewFocus == .editing)
    }

    /// The operator went elsewhere before the list took the keys: no edit opens later.
    @Test func anEditAskedForIsDroppedWhenAnotherPartTakesTheKeysFirst() async {
        let model = await model("Ин 3:16\nИн 4:1")
        model.reviewFocus = .addField
        model.requestEditing(model.entries[1].id)
        model.reviewFocusChanged(.addField, isFocused: true)
        model.reviewFocusChanged(.list, isFocused: true)
        #expect(model.editingEntry == nil)
        #expect(model.reviewFocus == .list)
    }

    @Test func anEditAskedForThatCantBeginChangesNothing() async {
        let model = await model("Ин 3:16")
        model.reviewFocus = .addField
        model.requestEditing(ListEntry(text: "Ин 4:1").id)
        #expect(model.reviewFocus == .addField)
        model.openExport()
        model.requestEditing(model.entries[0].id)
        #expect(model.reviewFocus == .addField)
        model.reviewFocusChanged(.list, isFocused: true)
        #expect(model.editingEntry == nil)
    }

    @Test func theEntryMenusEditReferenceAsksFromWhereverTheKeysAre() async {
        let model = await model("Ин 3:16\nИн 4:1")
        model.selection = model.entries[1].id
        model.reviewFocus = .addField
        model.editSelection()
        #expect(model.editingEntry == nil)
        #expect(model.reviewFocus == .list)
        model.reviewFocusChanged(.list, isFocused: true)
        #expect(model.editingEntry == model.entries[1].id)
    }

    // MARK: - The Entry menu's items

    @Test func theEntryMenusItemsActOnTheSelectedEntry() async {
        let model = await model("Ин 3:16\nИн 4:1")
        model.selection = nil
        #expect(!model.canEditSelection && !model.canRemoveSelection)
        model.selection = model.entries[1].id
        #expect(model.canEditSelection && model.canRemoveSelection)
        // From the list; from elsewhere it waits for the list (`theEntryMenusEditReferenceAsks…`).
        model.reviewFocus = .list
        model.editSelection()
        #expect(model.editingEntry == model.entries[1].id)
        #expect(!model.canEditSelection, "already being edited")
        model.cancelEditing()
        #expect(model.canEditSelection)
    }

    @Test func theEntryMenusItemsAreOffBehindASheet() async {
        let model = await model("Ин 3:16")
        model.selection = model.entries[0].id
        model.openExport()
        #expect(!model.canEditSelection && !model.canRemoveSelection)
        model.editSelection()
        #expect(model.editingEntry == nil)
    }

    /// ⌘⌫ is shown on `Delete` only while the list has the keys: in a field it deletes to the start of
    /// the line, and a menu's key equivalent would take it from the field.
    @Test func theDeleteKeyIsShownOnlyWhileTheListHasTheKeys() async {
        let model = await model("Ин 3:16")
        model.selection = model.entries[0].id
        model.reviewFocus = .list
        #expect(model.entryMenuShowsKeys)
        for focus in [ReviewFocus.addField, .editing] as [ReviewFocus?] + [nil] {
            model.reviewFocus = focus
            #expect(!model.entryMenuShowsKeys)
            #expect(model.canRemoveSelection, "the item still works by a click")
        }
    }

    // MARK: - ⌫ and ↩ stay with the list

    /// The list's keys are the list's alone: in the add field and in a row's field they type.
    @Test func returnAndDeleteActOnAnEntryOnlyWhileTheListHasTheFocus() async {
        let model = await model("Ин 3:16\nИн 4:1")
        model.selection = model.entries[0].id
        for focus in [ReviewFocus.addField, .editing] as [ReviewFocus?] + [nil] {
            model.reviewFocus = focus
            #expect(!model.handleListKey(.delete))
            #expect(!model.handleListKey(.return))
        }
        #expect(model.entries.count == 2)
        #expect(model.editingEntry == nil)
    }

    /// The list taking the window's focus (a click on a row) gives it the keys, whatever part had
    /// them: the next ⌫ removes the selected row.
    @Test func theListTakingTheFocusGivesItTheKeysWhateverHadThem() async {
        let model = await model("Ин 3:16\nИн 4:1")
        for before in [ReviewFocus.addField, .editing] as [ReviewFocus?] + [nil] {
            model.reviewFocus = before
            model.reviewFocusChanged(.list, isFocused: true)
            #expect(model.reviewFocus == .list)
        }
        model.selection = model.entries[0].id
        #expect(model.handleListKey(.delete))
        #expect(model.entries.map(\.text) == ["Ин 4:1"])
    }
}
