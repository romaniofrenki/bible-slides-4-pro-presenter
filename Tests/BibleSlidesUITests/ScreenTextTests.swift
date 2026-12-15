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

    /// The bar for a theme that can't be read: its sentence, the file it looked for, and the
    /// offer of another file.
    @Test func aThemeProblemsNoticeNamesTheFileAndOffersAnother() async {
        let missing = harness.folder.appendingPathComponent("Nowhere/Theme")
        let model = await harness.model(themeFile: missing)
        #expect(model.problemNotice == ProblemNotice(sentence: "Can't find the theme file \"Theme\"",
                                                     detail: "Looked for " + (missing.path as NSString).abbreviatingWithTildeInPath,
                                                     offersThemeChoice: true))
    }

    /// A problem that isn't the theme file's (no translation chosen): the sentence alone.
    @Test func anotherProblemsNoticeIsItsSentenceAlone() async {
        let model = await harness.model()
        #expect(model.problemNotice == nil)
        model.setTranslations([], typedIn: nil)
        await model.settled()
        #expect(model.problemNotice?.sentence == model.problem)
        #expect(model.problemNotice?.detail == nil)
        #expect(model.problemNotice?.offersThemeChoice == false)
    }

    @Test func theInspectorsMenuItemSaysWhatItWillDo() async {
        let model = await harness.model()
        // Open at launch (E13): hidden first, to see both titles.
        model.inspectorIsOpen = false
        #expect(model.inspectorMenuTitle == "Show Inspector")
        model.inspectorIsOpen = true
        #expect(model.inspectorMenuTitle == "Hide Inspector")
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
        // The reason, in words: the outcome's own sentence (`SentenceTests`).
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

    /// The Review heading's count, at its trailing edge; none for an empty list.
    @Test func theReviewHeadingCountsTheReferences() async {
        let model = await harness.model()
        #expect(model.reviewCountText == nil)
        await model.read("Ин 3:16")
        #expect(model.reviewCountText == "1 reference")
        await model.read("Ин 3:16\nНечто 1:1\nИн 4:1\nИн 4:2\nИн 4:3")
        #expect(model.reviewCountText == "5 references")
    }

    @Test func theEmptyListSaysSo() async {
        let model = await harness.model()
        await model.read("Ин 3:16")
        #expect(model.reviewEmptyText == nil)
        model.remove(model.entries[0].id)
        #expect(model.reviewEmptyText == "The list is empty. Add a reference below.")
    }

    @Test func theIssueCountInWords() async {
        let model = await harness.model()
        await model.read("Ин 3:16")
        #expect(model.issueText == nil)
        await model.read("Нечто 1:1")
        #expect(model.issueText == "1 issue")
        await model.read("Нечто 1:1\nИн 9:1\nИн 3:16")
        #expect(model.issueText == "2 issues")
    }

    // MARK: - Preview

    @Test func previewGroupsGiveEachGroupItsNameCountColorAndLabels() async {
        let model = await harness.model()
        await model.read("Ин 3:16-18\nНечто 1:1\nПритчи 9:1")
        let groups = model.preview.groups
        #expect(groups.map(\.name) == ["Иоанна 3:16-18", "Притчи 9:1"])
        #expect(groups.map(\.slideCount) == ["2 slides", "1 slide"])
        #expect(groups.map { $0.slides.map(\.label) } == model.groups.map { $0.slides.map(\.label) })
        #expect(groups.map(\.color) == model.groups.map(\.color))
        #expect(groups.map(\.id) == model.groups.map(\.entryID))
        #expect(Set(groups.map(\.id)).count == 2)
    }

    @Test func thePreviewSaysWhyItIsEmpty() async throws {
        let model = await harness.model()
        #expect(model.previewEmptyText == "No slides yet: the list is empty.")
        await model.read("Нечто 1:1")
        #expect(model.previewEmptyText == "None of the entries gives slides. Fix or remove the marked ones.")
        await model.read("Ин 3:16")
        #expect(model.previewEmptyText == nil)

        model.chooseThemeFile(harness.folder.appendingPathComponent("missing/Theme"))
        await model.settled()
        #expect(model.previewEmptyText == "No slides until the theme file can be read.")

        model.chooseThemeFile(harness.themeFile)
        model.setTranslations([], typedIn: nil)
        await model.settled()
        #expect(model.previewEmptyText == "No slides until the problem above is solved.")
    }
}
