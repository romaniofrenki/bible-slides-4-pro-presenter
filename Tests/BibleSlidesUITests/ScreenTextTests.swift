import BibleSlidesUI
import Foundation
import SlidesCore
import Testing

/// What the screens show that needs a rule: rows, counts, sentences, enabled states. The views
/// only read these, so they are tested here, without any view.
@MainActor
struct ScreenTextTests {
    let harness: Harness

    init() throws {
        harness = try Harness()
    }

    // MARK: - Paste

    @Test func readTheListIsOffWhileTheTextIsBlank() async {
        let model = await harness.model()
        #expect(!model.canReadList)
        model.pasteText = "  \n\t"
        #expect(!model.canReadList)
        model.pasteText = "Ин 3:16"
        #expect(model.canReadList)
    }

    /// In the workspace the pasted text is still there, but reading it again would drop the edits.
    @Test func readTheListIsOffInTheWorkspace() async {
        let model = await harness.model()
        await model.read("Ин 3:16")
        #expect(!model.pasteText.isEmpty)
        #expect(!model.canReadList)
    }

    @Test func undoGoesToTheTextOnPasteAndToTheModelInTheWorkspace() async {
        let model = await harness.model()
        #expect(model.undoesTextEditing)
        #expect(model.undoIsOn && model.redoIsOn, "the text decides on Paste")
        await model.read("Ин 3:16")
        #expect(!model.undoesTextEditing)
        #expect(!model.undoIsOn && !model.redoIsOn)
        model.remove(model.entries[0].id)
        #expect(model.undoIsOn && !model.redoIsOn)
        model.undo()
        #expect(!model.undoIsOn && model.redoIsOn)
        model.newList()
        #expect(model.undoesTextEditing)
    }

    @Test func aThemeProblemShowsItsFileWithTheHomeFolderShort() throws {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let inHome = ThemeProblem(file: home.appendingPathComponent("Themes/Theme"), sentence: "why")
        #expect(inHome.shownPath == "~/Themes/Theme")
        let elsewhere = ThemeProblem(file: URL(fileURLWithPath: "/Volumes/Disk/Theme"), sentence: "why")
        #expect(elsewhere.shownPath == "/Volumes/Disk/Theme")
    }

    // MARK: - Review

    @Test func reviewRowsGiveEachEntryItsTextAndResultInWords() async {
        let model = await harness.model()
        await model.read("Ин 3:16-17\nИн 3:16-18\nНечто 1:1\nИн 9:1")
        let rows = model.reviewRows
        #expect(rows.map(\.id) == model.entries.map(\.id))
        #expect(rows.map(\.text) == ["Ин 3:16-17", "Ин 3:16-18", "Нечто 1:1", "Ин 9:1"])
        #expect(rows[0].result == "1 slide")
        #expect(rows[1].result == "2 slides")
        #expect(rows.map(\.needsAttention) == [false, false, true, true])
        #expect(rows.map(\.status) == [.read, .read, .needsAttention, .needsAttention])
        // The reason, in words: until each outcome says its own sentence (task 2), its description.
        #expect(rows[2].result?.contains("Нечто") == true)
        #expect(rows[3].result?.isEmpty == false)
    }

    @Test func reviewRowsHaveNoResultBeforeAPlanOrWhenNothingCanBePlanned() async throws {
        let model = await harness.model(themeFile: harness.folder.appendingPathComponent("missing/Theme"))
        await model.read("Ин 3:16")
        #expect(model.reviewRows.map(\.result) == [nil])
        #expect(model.reviewRows.map(\.needsAttention) == [false])
        #expect(model.reviewRows.map(\.status) == [.notPlanned])
    }

    @Test func theEmptyListSaysSo() async {
        let model = await harness.model()
        await model.read("Ин 3:16")
        #expect(model.reviewEmptyText == nil)
        model.remove(model.entries[0].id)
        #expect(model.reviewEmptyText == "The list is empty. Add a reference below.")
    }

    @Test func theAttentionCountInWords() async {
        let model = await harness.model()
        await model.read("Ин 3:16")
        #expect(model.attentionText == nil)
        await model.read("Нечто 1:1")
        #expect(model.attentionText == "1 needs attention")
        await model.read("Нечто 1:1\nИн 9:1\nИн 3:16")
        #expect(model.attentionText == "2 need attention")
    }

    // MARK: - Preview

    @Test func previewGroupsGiveEachGroupItsNameCountColorAndLabels() async {
        let model = await harness.model()
        await model.read("Ин 3:16-18\nНечто 1:1\nПритчи 9:1")
        let groups = model.previewGroups
        #expect(groups.map(\.name) == ["Иоанна 3:16-18", "Притчи 9:1"])
        #expect(groups.map(\.slideCount) == ["2 slides", "1 slide"])
        #expect(groups.map(\.labels) == model.groups.map { $0.slides.map(\.label) })
        #expect(groups.map(\.color) == model.groups.map(\.color))
        #expect(groups.map(\.entryID) == model.groups.map(\.entryID))
        #expect(Set(groups.map(\.id)).count == 2)
    }

    @Test func thePreviewSaysWhyItIsEmpty() async throws {
        let model = await harness.model()
        #expect(model.previewEmptyText == "No slides yet: the list is empty.")
        await model.read("Нечто 1:1")
        #expect(model.previewEmptyText == "No entry of the list gives slides.")
        await model.read("Ин 3:16")
        #expect(model.previewEmptyText == nil)

        model.chooseThemeFile(harness.folder.appendingPathComponent("missing/Theme"))
        await model.settled()
        #expect(model.previewEmptyText == "Nothing planned yet.")
    }
}
