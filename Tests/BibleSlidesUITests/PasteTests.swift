import BibleSlidesUI
import Foundation
import SlidesCore
import Testing

/// The Paste screen's rules, without any view: the translation choices, reading the list, the
/// settings changed before any list, and a dropped file.
@MainActor
struct PasteTests {
    let harness: Harness

    init() throws {
        harness = try Harness()
    }

    // MARK: - The translation choices

    /// The pickers have their choices from the first instant, before any translation is loaded:
    /// each known translation, by its name.
    @Test func theChoicesAreKnownFromTheStart() async {
        let model = AppModel(harness.dependencies())
        #expect(model.translationChoices == testTranslationIDs.map { TranslationChoice(id: $0, name: "Name of \($0)") })
        #expect(model.language1ID == "one")
        await model.settled()
        #expect(model.translationChoices.map(\.id) == testTranslationIDs, "the same after the first plan")
    }

    @Test func theDefaultsAreLanguage1AndNone() async {
        let model = await harness.model()
        #expect(model.language1ID == "one")
        #expect(model.language2ID == nil, "language 2 is none by default")
        #expect(model.typedInChoiceID == "one", "the list is typed in language 1's translation by default")
    }

    @Test func choosingLanguage2AddsItAndReplans() async {
        let model = await harness.model()
        model.language2ID = "two"
        await model.settled()
        #expect(model.workspace.translationIDs == ["one", "two"])
        #expect(model.translations.map(\.id) == ["one", "two"])
        model.language1ID = "other"
        #expect(model.workspace.translationIDs == ["other", "two"])
    }

    @Test func language2SetToLanguage1sTranslationIsNone() async {
        let model = await harness.model()
        model.language2ID = "one"
        #expect(model.workspace.translationIDs == ["one"])
        #expect(model.language2ID == nil)
    }

    @Test func language1SetToLanguage2sTranslationDropsLanguage2AndTheTypedInChoice() async {
        let model = await harness.model()
        model.language2ID = "other"
        model.typedInChoiceID = "other"
        await model.settled()
        #expect(model.translationsNumberDifferently)
        #expect(model.workspace.typedInID == "other")

        model.language1ID = "other"
        await model.settled()
        #expect(model.workspace.translationIDs == ["other"])
        #expect(model.workspace.typedInID == nil)
        #expect(model.typedInChoiceID == "other")
        #expect(model.translations.map(\.id) == ["other"], "the list replans")
        #expect(!model.translationsNumberDifferently)
    }

    @Test func language2SetToNoneResetsTheTypedInChoiceToLanguage1() async {
        let model = await harness.model()
        await model.read("Ин 3:16")
        model.language2ID = "other"
        model.typedInChoiceID = "other"
        await model.settled()
        #expect(model.workspace.typedInID == "other")

        model.language2ID = nil
        await model.settled()
        #expect(model.workspace.translationIDs == ["one"])
        #expect(model.typedInChoiceID == "one")
        #expect(model.workspace.typedInID == nil)
        #expect(model.translations.map(\.id) == ["one"], "the list replans")
        #expect(model.groups.map(\.name) == ["Иоанна 3:16"])
    }

    /// A remembered translation that can't be loaded stays chosen, among the choices; why it
    /// can't be used is a sentence over the screen.
    @Test func aTranslationThatCantBeLoadedIsChosenAndSaidInASentence() async {
        harness.preferences.set(["broken"], forKey: "translationIDs")
        let model = await harness.model()
        #expect(model.language1ID == "broken")
        #expect(model.translationChoices.contains { $0.id == "broken" })
        #expect(model.problem != nil)
        #expect(model.problemNotice?.sentence == model.problem)

        model.language1ID = "one"
        await model.settled()
        #expect(model.problem == nil)
    }

    @Test func typedInLanguage1IsNoChoiceOfItsOwn() async {
        let model = await harness.model()
        model.language2ID = "other"
        model.typedInChoiceID = "other"
        model.typedInChoiceID = "one"
        #expect(model.workspace.typedInID == nil)
        #expect(model.typedInChoiceID == "one")
    }

    // MARK: - Reading the list

    @Test func blankTextIsNotRead() async {
        let model = await harness.model()
        model.pasteText = "  \n\t \n"
        #expect(!model.canReadList)
        model.readList()
        #expect(model.screen == .paste)
        #expect(model.entries.isEmpty)
        #expect(model.pasteText == "  \n\t \n", "the text is left as it was")
    }

    @Test func readingTheListIsOnlyOnPaste() async {
        let model = await harness.model()
        await model.read("Ин 3:16")
        model.fix(model.entries[0].id, text: "Ин 4:1")
        model.readList()
        #expect(model.entries.map(\.text) == ["Ин 4:1"], "reading again would drop the edits")
    }

    @Test func readingOpensTheWorkspaceWithOneEntryPerReferenceInOrder() async {
        let model = await harness.model()
        await model.read("Притчи 9:1-6\n\nИн 3:16; 4:1")
        #expect(model.screen == .workspace)
        #expect(model.entries.map(\.text) == ["Притчи 9:1-6", "Ин 3:16", "Ин 4:1"])
    }

    // MARK: - Settings before any list

    @Test func aSettingChangedOnPasteIsRememberedButIsNoUndoStep() async {
        let model = await harness.model()
        let manager = UndoManager()
        manager.groupsByEvent = false
        model.undoManager = manager
        manager.beginUndoGrouping()
        model.setMode(.onePerVerse)
        model.language2ID = "two"
        manager.endUndoGrouping()
        #expect(!model.canUndo)
        // An empty group still counts for `canUndo`: undoing it must change nothing.
        manager.undo()
        #expect(model.workspace.job.mode == .onePerVerse)
        #expect(model.workspace.translationIDs == ["one", "two"])
        #expect(harness.preferences.values["splitMode"] as? String == SplitMode.onePerVerse.rawValue)
        await model.settled()

        let next = await harness.model()
        #expect(next.workspace.job.mode == .onePerVerse)
        #expect(next.workspace.translationIDs == ["one", "two"])
    }

    @Test func aSettingChangedInTheWorkspaceIsAnUndoStep() async {
        let model = await harness.model()
        await model.read("Ин 3:16")
        model.language2ID = "two"
        #expect(model.canUndo)
        model.undo()
        #expect(model.workspace.translationIDs == ["one"])
        await model.settled()
    }

    // MARK: - A dropped file

    @Test func aUTF8FileWithABOMAndWindowsLineEndsFillsTheText() async throws {
        let model = await harness.model()
        let file = try harness.write(Data([0xEF, 0xBB, 0xBF]) + Data("Ин 3:16\r\nПритчи 9:1-6\r\n".utf8), as: "list.txt")
        model.pasteText = "old"
        model.dropFile(file)
        #expect(model.pasteText == "Ин 3:16\nПритчи 9:1-6\n")
        #expect(model.pasteNotice == nil)
    }

    @Test func aUTF16FileFillsTheText() async throws {
        let model = await harness.model()
        let text = "Ин 3:16\rПритчи 9:1"
        let file = try harness.write(try #require(text.data(using: .utf16)), as: "list16.txt")
        model.dropFile(file)
        #expect(model.pasteText == "Ин 3:16\nПритчи 9:1")
        #expect(model.pasteNotice == nil)
    }

    @Test(arguments: [
        ("picture.png", Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D])),
        ("latin1.txt", Data([0x63, 0x61, 0x66, 0xE9, 0x0A])),
    ])
    func aFileThatIsntTextLeavesTheTextAndSaysWhy(name: String, data: Data) async throws {
        let model = await harness.model()
        let file = try harness.write(data, as: name)
        model.pasteText = "kept"
        model.dropFile(file)
        #expect(model.pasteText == "kept")
        #expect(model.pasteNotice == "The file \"\(name)\" isn't text")
    }

    @Test func aFileLargerThan1MBLeavesTheTextAndSaysWhy() async throws {
        let model = await harness.model()
        let file = try harness.write(Data(repeating: 0x41, count: 1_048_577), as: "big.txt")
        model.pasteText = "kept"
        model.dropFile(file)
        #expect(model.pasteText == "kept")
        #expect(model.pasteNotice == "The file \"big.txt\" is larger than 1 MB: too large for a list")
    }

    @Test func aFileOf1MBIsTaken() async throws {
        let model = await harness.model()
        let file = try harness.write(Data(repeating: 0x41, count: 1_048_576), as: "edge.txt")
        model.dropFile(file)
        #expect(model.pasteText.count == 1_048_576)
    }

    @Test func aFileThatCantBeReadSaysSo() async {
        let model = await harness.model()
        model.dropFile(harness.folder.appendingPathComponent("gone.txt"))
        #expect(model.pasteNotice == "Can't read the file \"gone.txt\"")
        model.dropFile(harness.folder)
        #expect(model.pasteNotice == "Can't read the file \"\(harness.folder.lastPathComponent)\"", "a folder")
        let dangling = harness.folder.appendingPathComponent("dangling.txt")
        try? FileManager.default.createSymbolicLink(at: dangling, withDestinationURL: harness.folder.appendingPathComponent("gone.txt"))
        model.dropFile(dangling)
        #expect(model.pasteNotice == "Can't read the file \"dangling.txt\"", "a link to nothing")
    }

    /// The refusal of a document: like every notice, it names the file, without a full stop.
    static func notPlainText(_ name: String) -> String {
        "The file \"\(name)\" isn't plain text: paste the list instead"
    }

    /// A document of a word processor or a PDF: its markup would fill the text area.
    @Test(arguments: ["notes.rtf", "NOTES.RTF", "letter.doc", "letter.docx", "scan.pdf"])
    func aDocumentLeavesTheTextAndSaysItIsntPlainText(name: String) async throws {
        let model = await harness.model()
        let file = try harness.write(Data("{\\rtf1\\ansi Ин 3:16}".utf8), as: name)
        model.pasteText = "kept"
        model.dropFile(file)
        #expect(model.pasteText == "kept")
        #expect(model.pasteNotice == Self.notPlainText(name))
    }

    @Test func rtfIsKnownByItsFirstBytesWhateverItsName() async throws {
        let model = await harness.model()
        let file = try harness.write(Data([0xEF, 0xBB, 0xBF]) + Data("{\\rtf1\\ansi Ин 3:16}".utf8), as: "list.txt")
        model.pasteText = "kept"
        model.dropFile(file)
        #expect(model.pasteText == "kept")
        #expect(model.pasteNotice == Self.notPlainText("list.txt"))
    }

    /// TextEdit's document with pictures: a folder.
    @Test func anRTFDPackageIsntPlainText() async throws {
        let model = await harness.model()
        let file = try harness.write(Data("{\\rtf1 Ин 3:16}".utf8), as: "notes.rtfd/TXT.rtf").deletingLastPathComponent()
        model.dropFile(file)
        #expect(model.pasteNotice == Self.notPlainText("notes.rtfd"))
    }

    @Test func aLinkToATextFileIsFollowed() async throws {
        let model = await harness.model()
        let target = try harness.write(Data("Ин 3:16".utf8), as: "real/list.txt")
        let link = harness.folder.appendingPathComponent("link.txt")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
        model.dropFile(link)
        #expect(model.pasteText == "Ин 3:16")
        #expect(model.pasteNotice == nil)
    }

    /// A link from a web page dropped on the window: not a file, so nothing happens.
    @Test func aWebLinkIsIgnoredWithoutANotice() async throws {
        let model = await harness.model()
        model.pasteText = "kept"
        model.dropFile(try #require(URL(string: "https://example.com/list.txt")))
        #expect(model.pasteText == "kept")
        #expect(model.pasteNotice == nil)
    }

    /// `Open List…` (⌘O) feeds the chosen file to `dropFile`, the dropped file's own path; both
    /// are for Paste only.
    @Test func aListIsOpenedOnlyOnPaste() async throws {
        let model = await harness.model()
        #expect(model.canOpenList)
        let file = try harness.write(Data("Ин 4:1".utf8), as: "list.txt")
        await model.read("Ин 3:16")
        #expect(!model.canOpenList)
        model.dropFile(file)
        #expect(model.pasteText == "Ин 3:16", "the workspace's list isn't read again")
        #expect(model.pasteNotice == nil)

        model.newList()
        #expect(model.canOpenList)
        model.dropFile(file)
        #expect(model.pasteText == "Ин 4:1")
    }

    /// The view announces the notice each time the count grows: a second refusal with the same
    /// sentence is announced too. A file taken, or an edit, doesn't count.
    @Test func everyRefusalIsCounted() async throws {
        let model = await harness.model()
        #expect(model.refusalCount == 0)
        let binary = try harness.write(Data([0, 1, 2]), as: "b.bin")
        model.dropFile(binary)
        #expect(model.refusalCount == 1)
        model.dropFile(binary)
        #expect(model.refusalCount == 2, "the same sentence again")
        model.dropFile(try harness.write(Data("Ин 3:16".utf8), as: "ok.txt"))
        model.pasteText = "Ин"
        #expect(model.refusalCount == 2)
        model.dropFile(harness.folder.appendingPathComponent("gone.txt"))
        #expect(model.refusalCount == 3)
    }

    @Test func theNoticeGoesWithTheNextEditOrDrop() async throws {
        let model = await harness.model()
        let binary = try harness.write(Data([0, 1, 2]), as: "b.bin")
        model.dropFile(binary)
        #expect(model.pasteNotice != nil)
        model.pasteText = "Ин"
        #expect(model.pasteNotice == nil)

        model.dropFile(binary)
        #expect(model.pasteNotice != nil)
        model.dropFile(try harness.write(Data("Ин 3:16".utf8), as: "ok.txt"))
        #expect(model.pasteNotice == nil)
        #expect(model.pasteText == "Ин 3:16")
    }
}
