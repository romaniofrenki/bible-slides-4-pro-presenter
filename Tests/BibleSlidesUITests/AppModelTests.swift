import BibleSlidesUI
import Foundation
import ProPresenterFixtures
import SlidesCore
import Testing

/// The model's actions, without any view: each changes the workspace as named and gives a new output.
@MainActor
struct AppModelTests {
    let harness: Harness

    init() throws {
        harness = try Harness()
    }

    // MARK: - Starting, reading and a new list

    @Test func startsOnPasteWithAnEmptyListAndThePlanOfIt() async {
        let model = await harness.model()
        #expect(model.screen == .paste)
        #expect(model.pasteText.isEmpty)
        #expect(model.entries.isEmpty)
        #expect(model.workspace.translationIDs == ["one"])
        #expect(model.workspace.typedInID == nil)
        #expect(model.output?.deck.groups == [])
        #expect(model.translations.map(\.id) == ["one"])
        #expect(model.problem == nil)
        #expect(model.themeProblem == nil)
        #expect(!model.isPlanning)
        #expect(!model.canUndo && !model.canRedo)
    }

    @Test func readListGivesOneEntryPerEntryWithItsStandaloneText() async {
        let model = await harness.model()
        await model.read("Ин 3:16; 4:1\nПритчи 9:1-2")
        #expect(model.screen == .workspace)
        #expect(model.entries.map(\.text) == ["Ин 3:16", "Ин 4:1", "Притчи 9:1-2"])
        #expect(model.groups.map(\.name) == ["Иоанна 3:16", "Иоанна 4:1", "Притчи 9:1-2"])
        #expect(model.groups.map(\.entryID) == model.entries.map(\.id))
        #expect(!model.canUndo)
    }

    @Test func readListKeepsTheListsSettings() async {
        let model = await harness.model()
        model.setMode(.onePerVerse)
        await model.read("Ин 3:16-17")
        #expect(model.workspace.job.mode == .onePerVerse)
        #expect(model.runs == [[[16], [17]]])
    }

    @Test func newListGoesBackToAnEmptyPasteScreenAndForgetsUndo() async {
        let model = await harness.model()
        await model.read("Ин 3:16")
        model.remove(model.entries[0].id)
        model.selection = UUID()
        model.newList()
        await model.settled()
        #expect(model.screen == .paste)
        #expect(model.pasteText.isEmpty)
        #expect(model.entries.isEmpty)
        #expect(model.selection == nil)
        #expect(model.groups.isEmpty)
        #expect(!model.canUndo && !model.canRedo)
    }

    // MARK: - Settings

    @Test func setModeReplans() async {
        let model = await harness.model()
        await model.read("Ин 3:16-17")
        #expect(model.runs == [[[16, 17]]])
        model.setMode(.onePerVerse)
        await model.settled()
        #expect(model.workspace.job.mode == .onePerVerse)
        #expect(model.runs == [[[16], [17]]])
    }

    @Test func setReferenceModeReplans() async throws {
        let model = await harness.model()
        model.setMode(.onePerVerse)
        await model.read("Ин 3:16-17")
        let reference = BasicThemeFixture.regularReferenceID
        #expect(model.groups[0].slides[0].boxes[reference]?.text == BoxText(plain: "Иоанна 3:16"))
        model.setReferenceMode(.passage)
        await model.settled()
        #expect(model.workspace.job.referenceMode == .passage)
        #expect(model.groups[0].slides[0].boxes[reference]?.text == BoxText(plain: "Иоанна 3:16-17"))
    }

    @Test func setShowVerseNumbersReplans() async {
        let model = await harness.model()
        await model.read("Ин 3:16")
        let verse = BasicThemeFixture.regularVerseID
        #expect(model.groups[0].slides[0].boxes[verse]?.text.segments.first?.verseNumber == 16)
        model.setShowVerseNumbers(false)
        await model.settled()
        #expect(!model.workspace.job.showVerseNumbers)
        #expect(model.groups[0].slides[0].boxes[verse]?.text.segments.first?.verseNumber == nil)
    }

    /// On (the default), a reference box moves up by the lines its verse box leaves empty; off,
    /// every box keeps its layout's place.
    @Test func setReferenceFollowsTextReplansAndIsUndone() async {
        let model = await harness.model()
        await model.read("Ин 3:16")
        #expect(model.workspace.job.referenceFollowsText)
        #expect(model.groups[0].slides[0].boxes.values.contains { $0.frame != nil })
        model.setReferenceFollowsText(false)
        await model.settled()
        #expect(!model.workspace.job.referenceFollowsText)
        #expect(model.groups[0].slides[0].boxes.values.allSatisfy { $0.frame == nil })
        model.undo()
        await model.settled()
        #expect(model.workspace.job.referenceFollowsText)
        #expect(model.groups[0].slides[0].boxes.values.contains { $0.frame != nil })
    }

    /// Off (the default), a reference is its text; on, each language's reference ends with its
    /// translation's short name (OUT-13); one undo step.
    @Test func setShowTranslationNameReplansAndIsUndone() async {
        let model = await harness.model()
        await model.read("Ин 3:16")
        let reference = BasicThemeFixture.regularReferenceID
        #expect(!model.workspace.job.showTranslationName)
        #expect(model.groups[0].slides[0].boxes[reference]?.text == BoxText(plain: "Иоанна 3:16"))
        model.setShowTranslationName(true)
        await model.settled()
        #expect(model.workspace.job.showTranslationName)
        #expect(model.groups[0].slides[0].boxes[reference]?.text == BoxText(plain: "Иоанна 3:16 (one)"))
        #expect(model.groups[0].slides[0].label == "Иоанна 3:16")
        model.undo()
        await model.settled()
        #expect(!model.workspace.job.showTranslationName)
        #expect(model.groups[0].slides[0].boxes[reference]?.text == BoxText(plain: "Иоанна 3:16"))
        #expect(!model.canUndo)
    }

    @Test func setTranslationsReplansInTwoLanguages() async {
        let model = await harness.model()
        await model.read("Ин 3:16")
        model.setTranslations(["one", "two"], typedIn: "two")
        await model.settled()
        #expect(model.workspace.translationIDs == ["one", "two"])
        #expect(model.workspace.typedInID == "two")
        #expect(model.translations.map(\.id) == ["one", "two"])
        #expect(model.groups.map(\.layoutID) == [BasicThemeFixture.doubleLayoutID])
    }

    @Test func aTypedInTranslationThatIsNotChosenIsDropped() async {
        let model = await harness.model()
        model.setTranslations(["one"], typedIn: "two")
        #expect(model.workspace.typedInID == nil)
    }

    @Test func theTypedInChoiceMattersOnlyWhenTheNumberingsDiffer() async {
        let model = await harness.model()
        #expect(!model.translationsNumberDifferently)
        model.setTranslations(["one", "two"], typedIn: nil)
        await model.settled()
        #expect(!model.translationsNumberDifferently)
        model.setTranslations(["one", "other"], typedIn: nil)
        await model.settled()
        #expect(model.translationsNumberDifferently)
    }

    // MARK: - Entries

    // Breaks set by hand have no action yet (they come with the preview's tickets); `fix` changes
    // only the text, so whatever else hangs on the entry stays.
    @Test func fixKeepsTheEntrysIDAndColor() async throws {
        let model = await harness.model()
        await model.read("Ин 3:16-18")
        let id = model.entries[0].id
        model.setColor(red, for: id)
        model.fix(id, text: "Ин 4:1")
        await model.settled()
        #expect(model.entries.map(\.id) == [id])
        #expect(model.entries[0].text == "Ин 4:1")
        #expect(model.entries[0].color == red)
        #expect(model.groups.map(\.name) == ["Иоанна 4:1"])
    }

    @Test func addPutsTheNewEntriesAfterTheGivenOne() async {
        let model = await harness.model()
        await model.read("Ин 3:16; Ин 4:1")
        let first = model.entries[0].id
        model.add("Притчи 9:1", after: first)
        await model.settled()
        #expect(model.entries.map(\.text) == ["Ин 3:16", "Притчи 9:1", "Ин 4:1"])
        #expect(model.groups.map(\.name) == ["Иоанна 3:16", "Притчи 9:1", "Иоанна 4:1"])
    }

    @Test func addWithoutAnEntryAppendsAndSeveralLinesAddSeveralEntries() async {
        let model = await harness.model()
        await model.read("Ин 3:16")
        model.add("Ин 4:1\nПритчи 9:1; 9:2", after: nil)
        await model.settled()
        #expect(model.entries.map(\.text) == ["Ин 3:16", "Ин 4:1", "Притчи 9:1", "Притчи 9:2"])
        #expect(model.groups.count == 4)
    }

    @Test func addingNothingChangesNothing() async {
        let model = await harness.model()
        await model.read("Ин 3:16")
        model.add("  \n", after: nil)
        #expect(model.entries.count == 1)
        #expect(!model.canUndo)
    }

    @Test func removeTakesTheEntryAndItsSelectionAway() async {
        let model = await harness.model()
        await model.read("Ин 3:16; Ин 4:1")
        let first = model.entries[0].id
        model.selection = first
        model.remove(first)
        await model.settled()
        #expect(model.entries.map(\.text) == ["Ин 4:1"])
        #expect(model.selection == nil)
        #expect(model.groups.map(\.name) == ["Иоанна 4:1"])
    }

    @Test func setColorColorsTheEntrysGroup() async {
        let model = await harness.model()
        await model.read("Ин 3:16; Ин 4:1")
        model.setColor(green, for: model.entries[1].id)
        await model.settled()
        #expect(model.entries[1].color == green)
        #expect(model.groups[1].color == green)
        model.setColor(nil, for: model.entries[1].id)
        await model.settled()
        #expect(model.groups[1].color == Palette.standard.color(at: 1))
    }

    @Test func entriesThatNeedAttentionAreTheUnreadAndTheFailed() async {
        let model = await harness.model()
        #expect(model.attentionCount == 0)
        await model.read("Ин 3:16; Нечто 1:1\nИн 99:1\nИн 4:1")
        #expect(model.attentionCount == 2)
        model.remove(model.entries[1].id)
        await model.settled()
        #expect(model.attentionCount == 1)
    }

    // MARK: - Undo and redo (review focus 2)

    @Test(arguments: UndoableAction.allCases)
    func everyChangeUndoesAndRedoesWithItsOwnOutput(_ action: UndoableAction) async {
        let model = await harness.model()
        // One verse per slide, so the reference mode shows on a slide.
        model.setMode(.onePerVerse)
        await model.read("Ин 3:16-17; Ин 4:1")
        let before = model.workspace
        let outputBefore = model.output

        action.apply(to: model)
        await model.settled()
        let after = model.workspace
        let outputAfter = model.output
        #expect(after != before)
        #expect(outputAfter != outputBefore)
        #expect(model.canUndo && !model.canRedo)

        model.undo()
        await model.settled()
        #expect(model.workspace == before)
        #expect(model.output == outputBefore)
        #expect(!model.canUndo && model.canRedo)

        model.redo()
        await model.settled()
        #expect(model.workspace == after)
        #expect(model.output == outputAfter)
        #expect(model.canUndo && !model.canRedo)
    }

    @Test func aNewChangeAfterAnUndoDropsTheRedo() async {
        let model = await harness.model()
        await model.read("Ин 3:16-17")
        model.setMode(.onePerVerse)
        model.undo()
        #expect(model.canRedo)
        model.setShowVerseNumbers(false)
        #expect(!model.canRedo)
        await model.settled()
        #expect(model.workspace.job.mode == .joinIfFits)
        #expect(!model.workspace.job.showVerseNumbers)
    }

    @Test func undoStepsBackOneChangeAtATime() async {
        let model = await harness.model()
        await model.read("Ин 3:16-17")
        model.setMode(.onePerVerse)
        model.setShowVerseNumbers(false)
        model.undo()
        #expect(model.workspace.job.mode == .onePerVerse)
        #expect(model.workspace.job.showVerseNumbers)
        model.undo()
        #expect(model.workspace.job.mode == .joinIfFits)
        #expect(!model.canUndo)
    }

    @Test func aChangeToTheSameValueIsNoUndoStep() async {
        let model = await harness.model()
        await model.read("Ин 3:16")
        model.setMode(.joinIfFits)
        #expect(!model.canUndo)
    }

    @Test func selectionInspectorAndPasteTextAreNotUndone() async {
        let model = await harness.model()
        await model.read("Ин 3:16; Ин 4:1")
        model.setMode(.onePerVerse)
        model.selection = model.entries[1].id
        model.inspectorIsOpen = true
        model.pasteText = "kept"
        model.undo()
        #expect(model.selection == model.entries[1].id)
        #expect(model.inspectorIsOpen)
        #expect(model.pasteText == "kept")
    }
}

/// Each action that registers an undo step, on the list `Ин 3:16-17; Ин 4:1` planned one verse per slide.
enum UndoableAction: CaseIterable, CustomTestStringConvertible, Sendable {
    case setTranslations, setMode, setReferenceMode, setShowVerseNumbers, setShowTranslationName, fix, add, remove, setColor
    case commitEditing, commitAdd, removeSelection

    @MainActor
    func apply(to model: AppModel) {
        let first = model.entries[0].id
        switch self {
        case .setTranslations: model.setTranslations(["one", "two"], typedIn: nil)
        case .setMode: model.setMode(.joinIfFits)
        case .setReferenceMode: model.setReferenceMode(.passage)
        case .setShowVerseNumbers: model.setShowVerseNumbers(false)
        case .setShowTranslationName: model.setShowTranslationName(true)
        case .fix: model.fix(first, text: "Притчи 9:1")
        case .add: model.add("Притчи 9:1", after: first)
        case .remove: model.remove(first)
        case .setColor: model.setColor(red, for: first)
        case .commitEditing:
            model.beginEditing(first)
            model.editText = "Притчи 9:1"
            model.commitEditing()
        case .commitAdd:
            model.selection = first
            model.addText = "Притчи 9:1\nПритчи 9:2"
            model.commitAdd()
        case .removeSelection:
            model.selection = first
            model.removeSelection()
        }
    }

    var testDescription: String { String(describing: self) }
}
