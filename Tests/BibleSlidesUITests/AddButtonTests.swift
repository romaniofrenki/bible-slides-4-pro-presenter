@testable import BibleSlidesUI
import Foundation
import SlidesCore
import Testing

/// The `Add` button by the add field (E09-T01, IN-8), without any view: it does what ↩ in the
/// add field does, and is on while the field has text and no sheet is open. Made-up
/// translations; references and book names only.
@MainActor
struct AddButtonTests {
    let harness: Harness

    init() throws {
        harness = try Harness()
    }

    private func model(_ list: String) async -> AppModel {
        let model = await harness.model()
        await model.read(list)
        return model
    }

    // MARK: - When it is on

    @Test func theButtonIsOnWhileTheFieldHasTextAndOffWhileItIsBlank() async {
        let model = await model("Ин 3:16")
        #expect(!model.canCommitAdd)
        model.addText = "   \n "
        #expect(!model.canCommitAdd, "only blanks: nothing to add")
        model.addText = "Притчи 9:1"
        #expect(model.canCommitAdd)
        model.addText = ""
        #expect(!model.canCommitAdd)
    }

    @Test func theButtonIsOffWhileASheetIsOpen() async {
        let model = await model("Ин 3:16")
        model.addText = "Притчи 9:1"
        #expect(model.canCommitAdd)
        model.openExport()
        #expect(!model.canCommitAdd)
        model.addFromField()
        #expect(model.entries.count == 1, "nothing changes the list behind a sheet")
        #expect(model.addText == "Притчи 9:1")
        model.closeExport()
        #expect(model.canCommitAdd)

        model.openThemeSheet()
        #expect(!model.canCommitAdd)
    }

    @Test func theButtonIsOffOnPaste() async {
        let model = await harness.model()
        model.addText = "Ин 3:16"
        #expect(!model.canCommitAdd)
    }

    // MARK: - What it does

    /// A click is ↩ in the add field: the same entries in the same place, the last one selected,
    /// the caret kept in the field, the builder left as ↩ leaves it, one undo step, the same
    /// announcement.
    @Test func aClickDoesExactlyWhatReturnDoes() async {
        let byKey = await model("Ин 3:16\nИн 4:1")
        let byClick = await model("Ин 3:16\nИн 4:1")
        for model in [byKey, byClick] {
            model.selection = model.entries[0].id
            model.focusAddField()
            model.addText = "Притчи 9:1-6\nПритчи 9:8"
        }
        #expect(byKey.handleEntryKey(.return))
        byClick.addFromField()

        for model in [byKey, byClick] {
            #expect(model.entries.map(\.text) == ["Ин 3:16", "Притчи 9:1-6", "Притчи 9:8", "Ин 4:1"])
            #expect(model.selection == model.entries[2].id)
            #expect(model.reviewFocus == .addField)
            #expect(model.reviewAnnouncement == "Added 2 entries")
            #expect(model.reviewAnnouncementCount == 1)
        }
        #expect(byClick.addText == byKey.addText)
        #expect(byClick.builder?.column == byKey.builder?.column)

        byClick.undo()
        #expect(byClick.entries.map(\.text) == ["Ин 3:16", "Ин 4:1"], "one undo step")
    }

    /// When the list is typed in a translation that numbers differently, ↩ leaves the field
    /// holding the same book for the next entry: the button too.
    @Test func aClickLeavesTheFieldOnTheSameBookAsReturnDoes() async {
        let byKey = await harness.model()
        let byClick = await harness.model()
        for model in [byKey, byClick] {
            model.setTranslations(["one", "other"], typedIn: "other")
            await model.read("Ин 3:16")
            model.focusAddField()
            model.addText = "Pr 9:1-6"
        }
        _ = byKey.handleEntryKey(.return)
        byClick.addFromField()
        #expect(byKey.addText != "", "the book is kept for the next entry")
        #expect(byClick.addText == byKey.addText)
        #expect(byClick.reviewFocus == .addField)
    }

    @Test func oneReturnInTheAddFieldAddsOnce() async {
        let model = await model("Ин 3:16")
        model.focusAddField()
        model.addText = "Притчи 9:1"
        #expect(model.handleEntryKey(.return))
        #expect(model.entries.map(\.text) == ["Ин 3:16", "Притчи 9:1"])
        #expect(model.reviewAnnouncementCount == 1)
    }

    /// ↩ in a row's field reads that edit and never adds what the add field holds.
    @Test func returnInARowsFieldReadsTheEditAndAddsNothing() async {
        let model = await model("Ин 3:16\nИн 4:1")
        model.addText = "Притчи 9:1"
        model.beginEditing(model.entries[1].id)
        model.editText = "Ин 4:2"
        #expect(model.handleEntryKey(.return))
        #expect(model.entries.map(\.text) == ["Ин 3:16", "Ин 4:2"])
        #expect(model.addText == "Притчи 9:1")
    }

    @Test func aBlankFieldAddsNothingEvenWhenAsked() async {
        let model = await model("Ин 3:16")
        let before = model.workspace
        model.addText = "  "
        model.addFromField()
        #expect(model.workspace == before)
        #expect(model.reviewAnnouncementCount == 0)
    }
}
