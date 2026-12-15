@testable import BibleSlidesUI
import Foundation
import SlidesCore
import Testing

/// The Review list without any view: its rows, choosing a candidate, editing in place, adding
/// from the field, removing, `Next Issue`, and which keys act while which part has the focus.
/// Made-up translations; references and book names only.
@MainActor
struct ReviewListTests {
    let harness: Harness

    init() throws {
        harness = try Harness()
    }

    private func model(_ list: String) async -> AppModel {
        let model = await harness.model()
        await model.read(list)
        return model
    }

    // MARK: - Rows

    /// A row's first line is the reference as typed, its second how it was read (E13: the
    /// operator scans for what they typed; the reading is the check), the slide count at its end.
    @Test func aReadRowShowsTheReferenceAsTypedHowItWasReadItsSlidesAndItsColor() async {
        let model = await model("Ин 3:16-18\nНечто 1:1")
        let rows = model.reviewRows
        #expect(rows[0].text == "Ин 3:16-18")
        #expect(rows[0].reading == "Иоанна 3:16-18")
        #expect(rows[0].trailingText == "2 slides")
        #expect(rows[0].message == nil)
        #expect(rows[0].color == model.groups[0].color)
        #expect(rows[0].color != nil)
        #expect(rows[0].candidates.isEmpty)
    }

    /// An entry that needs attention: its typed text, why under it and `Issue` at its end; no
    /// reading and no color.
    @Test func aRowThatNeedsAttentionShowsTheTypedTextWhyAndIssue() async {
        let model = await model("Нечто 1:1")
        let row = model.reviewRows[0]
        #expect(row.text == "Нечто 1:1")
        #expect(row.reading == nil)
        #expect(row.message == "No book called \"Нечто\"")
        #expect(row.trailingText == "Issue")
        #expect(row.color == nil)
    }

    /// The reading shows whenever it isn't the typed text: other numbers or only the book's
    /// name written out.
    @Test func theReadingShowsWhenItIsNotTheTypedText() async {
        let model = await model("Ин 3:16-16\nИн 3:17")
        #expect(model.reviewRows.map(\.text) == ["Ин 3:16-16", "Ин 3:17"])
        #expect(model.reviewRows.map(\.reading) == ["Иоанна 3:16", "Иоанна 3:17"])
    }

    /// Typed as it is read: the second line is left out.
    @Test func theReadingIsLeftOutWhenItIsTheTypedText() async {
        let model = await model("Иоанна 3:16")
        #expect(model.reviewRows[0].reading == nil)
        #expect(model.reviewRows[0].trailingText == "1 slide")
    }

    /// While nothing is planned a row has no reading and nothing at its end.
    @Test func aRowNotPlannedHasNoReadingAndNothingAtItsEnd() async {
        let model = await harness.model(themeFile: harness.folder.appendingPathComponent("missing/Theme"))
        await model.read("Ин 3:16")
        #expect(model.reviewRows[0].reading == nil)
        #expect(model.reviewRows[0].trailingText == nil)
    }

    @Test func aVersePastTheChaptersEndNamesTheChaptersLastVerse() async {
        let model = await model("Ин 3:40")
        #expect(model.reviewRows[0].message == "No verse 40 in Иоанна 3: the chapter ends at verse 20")
    }

    /// An ambiguous book: each candidate numbered, named as the typed-in translation names it (by
    /// code where it lacks the book), with the text the entry gets when it is chosen.
    @Test func anAmbiguousBookOffersItsCandidates() async {
        let model = await model("1. Ин 3:16")
        let candidates = model.reviewRows[0].candidates
        #expect(candidates.map(\.number) == [1, 2])
        #expect(candidates.map(\.name) == ["Иоанна", "1JN"])
        #expect(candidates.map(\.text) == ["Иоанна 3:16", "1JN 3:16"])
        #expect(candidates.map(\.keySymbol) == ["1.square", "2.square"])
        #expect(candidates[0].label == "Read it as Иоанна")
        #expect(candidates[0].hint == "Press 1")
        #expect(candidates[0].help == "Read it as Иоанна (1)")
    }

    /// IN-5: a book the table doesn't know offers its suggestions as the same numbered candidates,
    /// under `No book called "…". Did you mean:`; none of them is read without being chosen.
    @Test func anUnknownBookOffersItsSuggestionsAsCandidates() async {
        let model = await model("Иоана 3:16")
        let row = model.reviewRows[0]
        #expect(row.message == "No book called \"Иоана\". Did you mean:")
        #expect(row.candidates.first?.name == "Иоанна")
        #expect(row.candidates.first?.text == "Иоанна 3:16")
        #expect(row.candidates.count == 2)
        #expect(row.candidates.first?.keySymbol == "1.square")
        #expect(row.status == .needsAttention)
        #expect(model.entries[0].text == "Иоана 3:16", "nothing is read as a suggested book unchosen")
    }

    /// With no near match the row shows the sentence alone.
    @Test func anUnknownBookWithoutSuggestionsShowsTheSentenceAlone() async {
        let model = await model("Нечто 1:1")
        #expect(model.reviewRows[0].candidates.isEmpty)
        #expect(model.reviewRows[0].message == "No book called \"Нечто\"")
    }

    /// A suggested book the translation lacks is named by its code, as an ambiguous one is: the
    /// made-up translations have only John and Proverbs.
    @Test func aSuggestedBookTheTranslationLacksIsNamedByItsCode() async {
        let model = await model("Иоана 3:16")
        let candidates = model.reviewRows[0].candidates
        #expect(candidates.map(\.name) == ["Иоанна", "JON"])
        #expect(candidates.map(\.text) == ["Иоанна 3:16", "JON 3:16"])
        #expect(candidates.map(\.number) == [1, 2])
    }

    /// Only 1 to 9 have a key: a tenth candidate is chosen by a click.
    @Test func aCandidateFromTheTenthOnHasNoKey() {
        let tenth = ReviewRow.Candidate(number: 10, name: "Иоанна", text: "Иоанна 3:16")
        #expect(tenth.keySymbol == nil)
        #expect(tenth.hint == nil)
        #expect(tenth.help == "Read it as Иоанна")
    }

    @Test func eachStatusSaysItselfToVoiceOver() {
        #expect(ReviewRow.Status.read.spokenLabel == "Was read")
        #expect(ReviewRow.Status.needsAttention.spokenLabel == "Needs attention")
        #expect(ReviewRow.Status.notPlanned.spokenLabel == nil)
    }

    @Test func aRowSaysWhetherItIsEdited() async {
        let model = await model("Ин 3:16; Ин 4:1")
        model.beginEditing(model.entries[1].id)
        #expect(model.reviewRows.map(\.isEditing) == [false, true])
    }

    // MARK: - Choosing a candidate

    @Test func choosingACandidateRewritesTheEntryWithThatBooksName() async {
        let model = await model("Ин 4:1\n1. Ин 3:16")
        let entry = model.entries[1]
        model.chooseCandidate(1, for: entry.id)
        await model.settled()
        #expect(model.entries[1].id == entry.id)
        #expect(model.entries[1].text == "Иоанна 3:16")
        #expect(model.reviewRows[1].status == .read)
        #expect(model.issues.isEmpty)

        model.undo()
        await model.settled()
        #expect(model.entries[1].text == "1. Ин 3:16")
        model.redo()
        #expect(model.entries[1].text == "Иоанна 3:16")
    }

    /// Choosing a suggestion rewrites the typed name only: the numbers, the ID, the color and the
    /// breaks stay, and it is one undo step.
    @Test func choosingASuggestionRewritesTheEntryAndKeepsItsOwn() async {
        let model = await model("Ин 4:1\nИоана 3:16-18")
        let entry = model.entries[1].id
        model.setColor(red, for: entry)
        // Real breaks: a decision on verse 17 and one on verse 18 (the entry is not planned
        // yet, so nothing but the entry itself holds them).
        let breaks: [VerseUnitID: BreakDecision] = [
            VerseUnitID(translationID: "", book: 0, chapter: 3, verse: 17): .newSlide,
            VerseUnitID(translationID: "", book: 0, chapter: 3, verse: 18): .joinPrevious,
        ]
        model.setOverrides(breaks, for: entry)
        #expect(model.entries[1].overrides == breaks)
        model.chooseCandidate(1, for: entry)
        await model.settled()
        #expect(model.entries[1].id == entry)
        #expect(model.entries[1].text == "Иоанна 3:16-18")
        #expect(model.entries[1].color == red)
        #expect(model.entries[1].overrides == breaks)
        #expect(model.reviewRows[1].status == .read)
        #expect(model.issues.isEmpty)

        model.undo()
        await model.settled()
        #expect(model.entries.map(\.text) == ["Ин 4:1", "Иоана 3:16-18"])
        #expect(model.entries[1].color == red)
        #expect(model.entries[1].overrides == breaks)
        #expect(model.reviewRows[1].status == .needsAttention)
    }

    @Test func aDigitChoosesASuggestionOnTheSelectedRow() async {
        let model = await model("Иоана 3:16")
        model.reviewFocus = .list
        model.selection = model.entries[0].id
        #expect(model.handleListKey(.digit(1)))
        #expect(model.entries[0].text == "Иоанна 3:16")
    }

    @Test func aNumberThatIsNoCandidateChoosesNothing() async {
        let model = await model("1. Ин 3:16\nИн 4:1")
        model.chooseCandidate(3, for: model.entries[0].id)
        model.chooseCandidate(0, for: model.entries[0].id)
        model.chooseCandidate(1, for: model.entries[1].id)
        #expect(model.entries.map(\.text) == ["1. Ин 3:16", "Ин 4:1"])
        #expect(!model.canUndo)
    }

    // MARK: - Editing in place (review focus 3)

    @Test func returnEditsTheTextInPlaceAndReturnAgainReadsIt() async {
        let model = await model("Ин 3:16\nНечто 1:1")
        let entry = model.entries[1].id
        model.beginEditing(entry)
        #expect(model.editingEntry == entry)
        #expect(model.editText == "Нечто 1:1")
        #expect(model.reviewFocus == .editing)
        #expect(model.selection == entry)

        model.editText = "Притчи 9:1"
        model.commitEditing()
        await model.settled()
        #expect(model.editingEntry == nil)
        #expect(model.reviewFocus == .list)
        #expect(model.entries.map(\.id)[1] == entry)
        #expect(model.entries[1].text == "Притчи 9:1")
        #expect(model.reviewRows[1].text == "Притчи 9:1")

        model.undo()
        #expect(model.entries[1].text == "Нечто 1:1")
        #expect(!model.canUndo)
    }

    @Test func escapeGivesTheEntryItsTextBack() async {
        let model = await model("Ин 3:16")
        model.beginEditing(model.entries[0].id)
        model.editText = "Притчи 9:1"
        model.cancelEditing()
        #expect(model.editingEntry == nil)
        #expect(model.reviewFocus == .list)
        #expect(model.entries[0].text == "Ин 3:16")
        #expect(!model.canUndo)
    }

    @Test func committingBlankTextKeepsTheEntry() async {
        let model = await model("Ин 3:16")
        model.beginEditing(model.entries[0].id)
        model.editText = "   "
        model.commitEditing()
        #expect(model.entries.map(\.text) == ["Ин 3:16"])
        #expect(model.editingEntry == nil)
        #expect(!model.canUndo)
    }

    /// Several references typed or pasted into the field: the first is the entry's, the others
    /// are added after it, as one undo step.
    @Test func editingIntoSeveralReferencesAddsTheRestAfterIt() async {
        let model = await model("Ин 3:16\nИн 4:1")
        let entry = model.entries[0].id
        model.beginEditing(entry)
        model.editText = "Притчи 9:1\nПритчи 9:2"
        model.commitEditing()
        #expect(model.entries.map(\.text) == ["Притчи 9:1", "Притчи 9:2", "Ин 4:1"])
        #expect(model.entries[0].id == entry)
        model.undo()
        #expect(model.entries.map(\.text) == ["Ин 3:16", "Ин 4:1"])
    }

    /// Breaks the new reference lacks are ignored by the planner, not dropped: undo brings them
    /// back into play, with the entry's ID and color.
    @Test func aFixKeepsTheEntrysIDColorAndBreaks() async {
        let model = await model("Ин 3:16-18")
        let entry = model.entries[0].id
        let units = model.groups[0].slides.flatMap(\.unitIDs)
        let breaks = Dictionary(uniqueKeysWithValues: units.dropFirst().map { ($0, BreakDecision.joinPrevious) })
        model.setOverrides(breaks, for: entry)
        model.setColor(red, for: entry)
        await model.settled()
        #expect(model.runs == [[[16, 17, 18]]])

        model.beginEditing(entry)
        model.editText = "Ин 4:1-2"
        model.commitEditing()
        await model.settled()
        #expect(model.entries[0].id == entry)
        #expect(model.entries[0].color == red)
        #expect(model.entries[0].overrides == breaks)
        #expect(model.runs == [[[1, 2]]])
        #expect(model.groups[0].color == red)

        model.undo()
        await model.settled()
        #expect(model.runs == [[[16, 17, 18]]])
    }

    @Test func editingAnotherEntryCommitsTheFirst() async {
        let model = await model("Ин 3:16\nИн 4:1")
        model.beginEditing(model.entries[0].id)
        model.editText = "Ин 3:17"
        model.beginEditing(model.entries[1].id)
        #expect(model.entries[0].text == "Ин 3:17")
        #expect(model.editingEntry == model.entries[1].id)
        #expect(model.editText == "Ин 4:1")
    }

    // MARK: - Adding from the field (review focus 5)

    @Test func theAddFieldAddsAfterTheSelectionAndKeepsTheFocus() async {
        let model = await model("Ин 3:16\nИн 4:1")
        model.focusAddField()
        #expect(model.reviewFocus == .addField)
        model.selection = model.entries[0].id
        model.addText = "Притчи 9:1"
        model.commitAdd()
        await model.settled()
        #expect(model.entries.map(\.text) == ["Ин 3:16", "Притчи 9:1", "Ин 4:1"])
        #expect(model.selection == model.entries[1].id)
        #expect(model.addText.isEmpty)
        #expect(model.reviewFocus == .addField)
        #expect(model.reviewRows[1].text == "Притчи 9:1")
    }

    @Test func severalPastedLinesAreAddedInOrderAsOneStep() async {
        let model = await model("Ин 3:16\nИн 4:1")
        model.selection = model.entries[0].id
        model.addText = "Притчи 9:1\nПритчи 9:2; Притчи 9:3"
        model.commitAdd()
        #expect(model.entries.map(\.text) == ["Ин 3:16", "Притчи 9:1", "Притчи 9:2", "Притчи 9:3", "Ин 4:1"])
        #expect(model.selection == model.entries[3].id)
        model.undo()
        #expect(model.entries.map(\.text) == ["Ин 3:16", "Ин 4:1"])
        #expect(!model.canUndo)
    }

    @Test func withoutASelectionTheFieldAddsAtTheEnd() async {
        let model = await model("Ин 3:16")
        model.addText = "Ин 4:1"
        model.commitAdd()
        #expect(model.entries.map(\.text) == ["Ин 3:16", "Ин 4:1"])
    }

    @Test func blankTextAddsNothing() async {
        let model = await model("Ин 3:16")
        model.addText = " \n "
        model.commitAdd()
        #expect(model.entries.count == 1)
        #expect(model.addText == " \n ")
        #expect(!model.canUndo)
    }

    @Test func escapeInAnEmptyAddFieldGoesBackToTheList() async {
        let model = await model("Ин 3:16")
        model.focusAddField()
        model.cancelAdd()
        #expect(model.reviewFocus == .list)
    }

    @Test func escapeInTheAddFieldClearsIt() async {
        let model = await model("Ин 3:16")
        model.focusAddField()
        model.addText = "Ин 4"
        model.cancelAdd()
        #expect(model.addText.isEmpty)
        #expect(model.entries.count == 1)
    }

    // MARK: - Removing (review focus 4)

    @Test func removingTheSelectedEntrySelectsTheNextOrThePrevious() async {
        let model = await model("Ин 3:16\nИн 4:1\nПритчи 9:1")
        let ids = model.entries.map(\.id)
        model.selection = ids[1]
        model.removeSelection()
        #expect(model.entries.map(\.id) == [ids[0], ids[2]])
        #expect(model.selection == ids[2])
        model.removeSelection()
        #expect(model.selection == ids[0])

        model.undo()
        model.undo()
        #expect(model.entries.map(\.id) == ids)
    }

    @Test func removingTheLastEntryLeavesTheFocusInTheAddField() async {
        let model = await model("Ин 3:16")
        model.reviewFocus = .list
        model.selection = model.entries[0].id
        model.removeSelection()
        #expect(model.entries.isEmpty)
        #expect(model.selection == nil)
        #expect(model.reviewFocus == .addField)
        #expect(model.reviewEmptyText != nil)
    }

    @Test func withoutASelectionNothingIsRemoved() async {
        let model = await model("Ин 3:16")
        #expect(!model.canRemoveSelection)
        model.removeSelection()
        #expect(model.entries.count == 1)
        model.selection = model.entries[0].id
        #expect(model.canRemoveSelection)
    }

    // MARK: - Keys (review focus 1 and 2)

    @Test func keysAreReadFromTheirCharacters() {
        #expect(ListKey("1") == .digit(1))
        #expect(ListKey("0") == .digit(0))
        // ⌫ is the list's delete command (Edit ▸ Delete), not a typed character.
        #expect(ListKey("\u{7F}") == nil)
        #expect(ListKey("\u{8}") == nil)
        #expect(ListKey("\r") == .return)
        #expect(ListKey("a") == .other)
        #expect(ListKey(" ") == .other)
        #expect(ListKey("\u{F700}") == nil, "an arrow is the list's own")
        #expect(ListKey("\t") == nil, "Tab moves the focus")
        #expect(ListKey("\u{1B}") == nil)
    }

    @Test func aDigitChoosesACandidateOnTheSelectedRow() async {
        let model = await model("1. Ин 3:16")
        model.reviewFocus = .list
        model.selection = model.entries[0].id
        #expect(model.handleListKey(.digit(1)))
        #expect(model.entries[0].text == "Иоанна 3:16")
    }

    /// The list never selects a row by typing: a digit that chooses nothing, or a letter, is
    /// taken and does nothing.
    @Test func aDigitWithoutItsCandidateDoesNothing() async {
        let model = await model("Ин 3:16\n1. Ин 3:16")
        model.reviewFocus = .list
        model.selection = model.entries[0].id
        #expect(model.handleListKey(.digit(1)))
        #expect(model.handleListKey(.other))
        model.selection = model.entries[1].id
        #expect(model.handleListKey(.digit(3)))
        #expect(model.handleListKey(.digit(0)))
        #expect(model.entries.map(\.text) == ["Ин 3:16", "1. Ин 3:16"])
        #expect(model.selection == model.entries[1].id)
        #expect(!model.canUndo)
    }

    @Test func inAFieldTheKeysTypeAndNeverActOnTheList() async {
        let model = await model("1. Ин 3:16\nИн 4:1")
        model.selection = model.entries[0].id
        for focus in [ReviewFocus.addField, .editing, nil] {
            model.reviewFocus = focus
            for key in [ListKey.digit(1), .delete, .return, .other] {
                #expect(!model.handleListKey(key), "\(String(describing: focus)), \(key)")
            }
        }
        #expect(model.entries.map(\.text) == ["1. Ин 3:16", "Ин 4:1"])
        #expect(model.editingEntry == nil)
    }

    @Test func deleteAndReturnActOnTheSelectedRowWhileTheListHasTheFocus() async {
        let model = await model("Ин 3:16\nИн 4:1")
        model.reviewFocus = .list
        model.selection = model.entries[0].id
        #expect(model.handleListKey(.return))
        #expect(model.editingEntry == model.entries[0].id)
        model.cancelEditing()
        #expect(model.handleListKey(.delete))
        #expect(model.entries.map(\.text) == ["Ин 4:1"])
    }

    @Test func theListOrTheAddFieldTakesTheFocusWhenTheWorkspaceAppears() async {
        let model = await model("Ин 3:16")
        model.reviewAppeared()
        #expect(model.reviewFocus == .list)
        model.remove(model.entries[0].id)
        model.reviewAppeared()
        #expect(model.reviewFocus == .addField)
    }

    // MARK: - Next Issue (review focus 4)

    /// `Ин 4:1`, `Нечто 1:1`, `Притчи 9:1-6` joined into two slides that overflow, `Ин 9:1`.
    private func modelWithIssues() async -> AppModel {
        let model = await model("Ин 4:1\nНечто 1:1\nПритчи 9:1-6\nИн 9:1")
        let units = model.groups[1].slides.flatMap(\.unitIDs)
        let joins = [units[1], units[2], units[4], units[5]].map { ($0, BreakDecision.joinPrevious) }
        model.setOverrides(Dictionary(uniqueKeysWithValues: joins), for: model.entries[2].id)
        await model.settled()
        return model
    }

    @Test func nextIssueWalksEntriesAndSlidesInListOrderAndWrapsAround() async {
        let model = await modelWithIssues()
        let entries = model.entries.map(\.id)
        #expect(model.preview.groups[1].slides.count == 2)
        #expect(model.canGoToNextIssue)

        model.nextIssue()
        #expect(model.selection == entries[1])
        model.nextIssue()
        #expect(model.selection == entries[2])
        #expect(model.preview.selectedSlide == PreviewSlide.ID(entry: entries[2], index: 0))
        #expect(model.preview.scrollTarget == .slide(PreviewSlide.ID(entry: entries[2], index: 0)))
        model.nextIssue()
        #expect(model.preview.selectedSlide == PreviewSlide.ID(entry: entries[2], index: 1))
        model.nextIssue()
        #expect(model.selection == entries[3])
        model.nextIssue()
        #expect(model.selection == entries[1])
    }

    @Test func nextIssueStartsAfterTheSelection() async {
        let model = await modelWithIssues()
        let entries = model.entries.map(\.id)
        model.selection = entries[2]
        // The entry's first slide is selected with it: the next issue is its second.
        model.nextIssue()
        #expect(model.preview.selectedSlide == PreviewSlide.ID(entry: entries[2], index: 1))
        model.selection = entries[3]
        model.nextIssue()
        #expect(model.selection == entries[1])
    }

    @Test func nextIssueDoesNothingWithoutAnIssue() async {
        let model = await model("Ин 3:16\nИн 4:1")
        model.selection = model.entries[1].id
        #expect(!model.canGoToNextIssue)
        model.nextIssue()
        #expect(model.selection == model.entries[1].id)
    }

    /// `Next Issue` and the Export sheet's links go one way: a slide is selected with its entry
    /// and scrolled to.
    @Test func nextIssueAndTheSheetsLinksRevealASlideAlike() async {
        let model = await modelWithIssues()
        let slide = PreviewSlide.ID(entry: model.entries[2].id, index: 1)
        model.reveal(.slide(entry: slide.entry, index: slide.index))
        #expect(model.selection == slide.entry)
        #expect(model.preview.selectedSlide == slide)
        #expect(model.preview.scrollTarget == .slide(slide))
        model.reveal(.entry(model.entries[1].id))
        #expect(model.selection == model.entries[1].id)
        #expect(model.preview.selectedSlide == nil)
    }

    /// Nothing changes the list behind the open Export sheet, which reads it: as `New List`,
    /// `Add Reference`, `Remove`, `Next Issue` and the list's keys are off.
    @Test func whileTheExportSheetIsOpenTheListStaysAsItIs() async {
        let model = await modelWithIssues()
        model.reviewFocus = .list
        model.selection = model.entries[0].id
        model.openExport()
        #expect(model.exportSheet != nil)
        #expect(!model.canAddReference)
        #expect(!model.canRemoveSelection)
        #expect(!model.canGoToNextIssue)

        model.focusAddField()
        #expect(model.reviewFocus == .list)
        model.removeSelection()
        model.nextIssue()
        for key in [ListKey.delete, .return, .digit(1)] {
            #expect(!model.handleListKey(key))
        }
        #expect(model.entries.count == 4)
        #expect(model.selection == model.entries[0].id)
        #expect(model.editingEntry == nil)

        model.closeExport()
        #expect(model.canAddReference && model.canRemoveSelection && model.canGoToNextIssue)
    }

    // MARK: - After the reviews

    /// Choosing a candidate of the row being edited ends the edit: the field's old text would
    /// otherwise be read back over the choice.
    @Test func choosingACandidateWhileItsRowIsEditedEndsTheEdit() async {
        let model = await model("1. Ин 3:16")
        let entry = model.entries[0].id
        model.beginEditing(entry)
        model.editText = "1. Ин 3:1"
        model.chooseCandidate(1, for: entry)
        #expect(model.editingEntry == nil)
        #expect(model.entries[0].text == "Иоанна 3:16")
        model.commitEditing()
        #expect(model.entries[0].text == "Иоанна 3:16")
        model.undo()
        #expect(model.entries[0].text == "1. Ин 3:16")
    }

    /// An edit in progress is read before the Export sheet reads the list, before `New List`
    /// asks, and before `Next Issue` moves on.
    @Test func anEditInProgressIsReadBeforeTheSheetNewListOrNextIssue() async {
        let model = await model("Ин 3:16\nНечто 1:1")
        model.beginEditing(model.entries[0].id)
        model.editText = "Ин 4:1"
        model.openExport()
        #expect(model.editingEntry == nil)
        #expect(model.entries[0].text == "Ин 4:1")
        model.closeExport()

        model.beginEditing(model.entries[0].id)
        model.editText = "Ин 4:2"
        model.requestNewList()
        #expect(model.entries[0].text == "Ин 4:2")
        model.cancelNewList()

        model.beginEditing(model.entries[0].id)
        model.editText = "Ин 4:3"
        model.nextIssue()
        #expect(model.entries[0].text == "Ин 4:3")
        #expect(model.editingEntry == nil)
    }

    /// The pane reports each part's focus; the model keeps `reviewFocus`. Leaving a row's field
    /// reads the edit but claims no focus: whatever took it (a slide, the inspector) keeps it.
    @Test func leavingTheRowsFieldReadsTheEditWithoutTakingTheFocus() async {
        let model = await model("Ин 3:16")
        model.beginEditing(model.entries[0].id)
        model.reviewFocusChanged(.editing, isFocused: true)
        model.editText = "Ин 4:1"
        model.reviewFocusChanged(.editing, isFocused: false)
        #expect(model.entries[0].text == "Ин 4:1")
        #expect(model.editingEntry == nil)
        #expect(model.reviewFocus == nil)
    }

    @Test func eachPartSaysWhenItTakesAndLosesTheFocus() async {
        let model = await model("Ин 3:16")
        model.reviewFocusChanged(.list, isFocused: true)
        #expect(model.reviewFocus == .list)
        model.reviewFocusChanged(.addField, isFocused: true)
        #expect(model.reviewFocus == .addField)
        // The list's loss, told after the field took the focus, changes nothing.
        model.reviewFocusChanged(.list, isFocused: false)
        #expect(model.reviewFocus == .addField)
        model.reviewFocusChanged(.addField, isFocused: false)
        #expect(model.reviewFocus == nil)
    }

    /// `Next Issue` gives the keys to where it went: the list for an entry (so a digit chooses at
    /// once), the preview for a slide.
    @Test func nextIssueGivesTheKeysToWhereItWent() async {
        let model = await model("Ин 4:1\n1. Ин 3:16")
        model.focusAddField()
        model.nextIssue()
        #expect(model.selection == model.entries[1].id)
        #expect(model.reviewFocus == .list)
        #expect(model.handleListKey(.digit(1)))
        #expect(model.entries[1].text == "Иоанна 3:16")

        let marked = await modelWithIssues()
        marked.focusAddField()
        let requests = marked.preview.focusRequestCount
        marked.selection = marked.entries[1].id
        marked.nextIssue()
        #expect(marked.preview.selectedSlide?.entry == marked.entries[2].id)
        #expect(marked.reviewFocus == nil)
        #expect(marked.preview.focusRequestCount == requests + 1)
    }

    /// Undoing an addition gives the selection back to the entry it was added after.
    @Test func undoingAnAdditionSelectsTheEntryBeforeIt() async {
        let model = await model("Ин 3:16\nИн 4:1")
        model.selection = model.entries[0].id
        model.addText = "Притчи 9:1\nПритчи 9:2"
        model.commitAdd()
        model.undo()
        #expect(model.selection == model.entries[0].id)
        model.redo()
        #expect(model.selection == model.entries[0].id)
    }

    /// `Next Issue` is offered for slides with marks alone, with no entry needing attention.
    @Test func nextIssueIsOfferedForMarkedSlidesAlone() async {
        let model = await model("Ин 3:16-18")
        let units = model.groups[0].slides.flatMap(\.unitIDs)
        model.setOverrides(Dictionary(uniqueKeysWithValues: units.dropFirst().map { ($0, BreakDecision.joinPrevious) }),
                           for: model.entries[0].id)
        await model.settled()
        #expect(model.issueText == "1 issue", "a joined slide that overflows is the one issue")
        #expect(model.canGoToNextIssue)
    }

    /// What VoiceOver says after each change of the list, counted so the same words are said again.
    @Test func eachChangeOfTheListIsAnnounced() async {
        let model = await model("Ин 3:16\n1. Ин 3:16")
        #expect(model.reviewAnnouncementCount == 0)
        model.addText = "Притчи 9:1"
        model.commitAdd()
        #expect(model.reviewAnnouncement == "Added Притчи 9:1")
        model.addText = "Притчи 9:2\nПритчи 9:3"
        model.commitAdd()
        #expect(model.reviewAnnouncement == "Added 2 entries")
        await model.settled()

        model.chooseCandidate(1, for: model.entries[1].id)
        #expect(model.reviewAnnouncement == "Changed to Иоанна 3:16")
        model.beginEditing(model.entries[0].id)
        model.editText = "Ин 4:1"
        model.commitEditing()
        #expect(model.reviewAnnouncement == "Changed to Ин 4:1")
        model.selection = model.entries[0].id
        model.removeSelection()
        #expect(model.reviewAnnouncement == "Removed Ин 4:1")
        #expect(model.reviewAnnouncementCount == 5)

        // An edit that changes nothing says nothing.
        model.beginEditing(model.entries[0].id)
        model.commitEditing()
        #expect(model.reviewAnnouncementCount == 5)
    }

    /// A row's mark shows its number only above 1: a bare `1` would read as part of the reference.
    @Test func aRowsMarkShowsItsNumberOnlyAboveOne() {
        var counts = MarkCounts()
        counts.add(.overflow)
        counts.add(.split)
        counts.add(.split)
        #expect(counts.shown.map(\.rowNumber) == [nil, "2"])
    }

    @Test func theAddItemIsOnInTheWorkspace() async {
        let model = await harness.model()
        #expect(!model.canAddReference)
        await model.read("Ин 3:16")
        #expect(model.canAddReference)
    }
}
