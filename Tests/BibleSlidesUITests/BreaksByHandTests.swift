@testable import BibleSlidesUI
import Foundation
import SlidesCore
import Testing

/// Breaks by hand in the preview (SPL-4, PRV-3), through the model and without any view: the
/// decisions on an entry's verse units, the verse cursor of the slide shown large, its keys and
/// menu items, the pins, the join handles and the marks. Made-up texts only.
@MainActor
struct BreaksByHandTests {
    let harness: Harness

    init() throws {
        harness = try Harness()
    }

    /// `Ин 1:1-6` with the fake measurer (two lines of ten): three verses a slide, `1-3` and `4-6`.
    private func model(_ list: String = "Ин 1:1-6") async -> AppModel {
        let model = await harness.model()
        await model.read(list)
        return model
    }

    /// A model over a translation whose John 1:2 is too long for the fake measurer's box: it is
    /// cut into 2 parts. `Ин 1:1-4` plans `1`, `2` (part 1), `2-4` (part 2, then 3 and 4).
    private func cutModel(_ list: String = "Ин 1:1-4", mode: SplitMode? = nil) async -> AppModel {
        let words = TranslationData(
            info: TranslationInfo(id: "one", name: "one", shortName: "one", language: "ru",
                                  numbering: Numbering(scheme: "rsc", corrections: [])),
            books: [.init(code: "JHN", name: "Иоанна",
                          chapters: [[nil, "aa", "bbb ccc ddd eee fff ggg hhh iii", "jj", "kk"]])])
        try! harness.importTranslation(words)
        let model = await harness.model()
        if let mode { model.setMode(mode) }
        await model.read(list)
        return model
    }

    /// A model in the fill mode (SPL-8) over made-up words of one letter. The fake measurer's verse
    /// box holds 20 characters, a verse's number counting its digits. `Ин 1:1-3` plans verse 1
    /// (12) with the head `g h i` of verse 2 (19); the rest `j k l m n o` (11) with the head
    /// `p q r s` of verse 3 (20); and the rest `t u v`: `[[1, 2], [2, 3], [3]]`.
    private func fillModel(_ list: String = "Ин 1:1-3") async -> AppModel {
        let words = TranslationData(
            info: TranslationInfo(id: "one", name: "one", shortName: "one", language: "ru",
                                  numbering: Numbering(scheme: "rsc", corrections: [])),
            books: [.init(code: "JHN", name: "Иоанна",
                          chapters: [[nil, "a b c d e f", "g h i j k l m n o", "p q r s t u v"]])])
        try! harness.importTranslation(words)
        let model = await harness.model()
        model.setMode(.fillSlides)
        await model.read(list)
        return model
    }

    private func unit(_ model: AppModel, _ verse: Int, entry: Int = 0) -> VerseUnitID {
        guard case .planned(let passage) = model.output?.results[model.entries[entry].id] else {
            Issue.record("entry \(entry) isn't planned")
            return VerseUnitID(translationID: "", book: 0, chapter: 0, verse: verse)
        }
        return passage.unitID(chapter: nil, verse: verse)!
    }

    private func slide(_ model: AppModel, _ group: Int, _ index: Int) -> PreviewSlide.ID {
        model.preview.groups[group].slides[index].id
    }

    /// The slide shown large with the preview holding the keys, as a click and Space leave it.
    private func showLarge(_ model: AppModel, _ group: Int = 0, _ index: Int = 0) {
        model.preview.focusChanged(true)
        model.preview.showLarge(slide(model, group, index))
    }

    private func set(_ model: AppModel, _ decision: BreakDecision?, verse: Int, entry: Int = 0) async {
        model.setDecision(decision, unit: unit(model, verse, entry: entry), entry: model.entries[entry].id)
        await model.settled()
    }

    // MARK: - Decisions on an entry (Review focus 1)

    @Test func aNewDecisionReplacesTheOldOneAndClearingGivesTheRuleBack() async {
        let model = await model()
        #expect(model.runs == [[[1, 2, 3], [4, 5, 6]]])

        await set(model, .newSlide, verse: 2)
        #expect(model.entries[0].overrides == [unit(model, 2): .newSlide])
        #expect(model.runs == [[[1], [2, 3, 4], [5, 6]]])

        await set(model, .alone, verse: 2)
        #expect(model.entries[0].overrides == [unit(model, 2): .alone])
        #expect(model.runs == [[[1], [2], [3, 4, 5], [6]]])

        await set(model, nil, verse: 2)
        #expect(model.entries[0].overrides.isEmpty)
        #expect(model.runs == [[[1, 2, 3], [4, 5, 6]]])
    }

    @Test func eachDecisionIsOneUndoStep() async {
        let model = await model()
        await set(model, .newSlide, verse: 2)
        await set(model, .alone, verse: 2)
        await set(model, nil, verse: 2)

        model.undo()
        #expect(model.entries[0].overrides == [unit(model, 2): .alone])
        model.undo()
        #expect(model.entries[0].overrides == [unit(model, 2): .newSlide])
        model.undo()
        #expect(model.entries[0].overrides.isEmpty)
        #expect(!model.canUndo)
        model.redo()
        await model.settled()
        #expect(model.runs == [[[1], [2, 3, 4], [5, 6]]])
    }

    @Test func theSameDecisionAgainIsNoStep() async {
        let model = await model()
        await set(model, .newSlide, verse: 2)
        await set(model, .newSlide, verse: 2)
        model.undo()
        #expect(!model.canUndo)
    }

    @Test func clearBreaksRemovesAllOfAnEntrysDecisionsInOneStep() async {
        let model = await model("Ин 1:1-6\nИн 2:1-6")
        await set(model, .newSlide, verse: 2)
        await set(model, .alone, verse: 5)
        await set(model, .newSlide, verse: 3, entry: 1)
        #expect(model.canClearBreaks(entry: model.entries[0].id))

        model.clearBreaks(entry: model.entries[0].id)
        await model.settled()
        #expect(model.entries[0].overrides.isEmpty)
        #expect(model.entries[1].overrides.count == 1)
        #expect(!model.canClearBreaks(entry: model.entries[0].id))
        #expect(model.runs[0] == [[1, 2, 3], [4, 5, 6]])

        model.undo()
        #expect(model.entries[0].overrides.count == 2)
    }

    @Test func decisionsStayThroughAFixAndOnesTheNewTextLacksAreKeptButIgnored() async {
        let model = await model()
        await set(model, .newSlide, verse: 5)
        #expect(model.decisionCount(for: model.entries[0].id) == 1)
        let id = model.entries[0].id

        // A fix that keeps verse 5: the decision stays and still acts.
        model.fix(id, text: "Ин 1:1-5")
        await model.settled()
        #expect(model.runs == [[[1, 2, 3], [4], [5]]])
        #expect(model.decisionCount(for: id) == 1)

        // A fix without verse 5: kept in the entry, ignored by the plan, not counted.
        model.fix(id, text: "Ин 1:1-3")
        await model.settled()
        #expect(model.entries[0].overrides.count == 1)
        #expect(model.decisionCount(for: id) == 0)
        #expect(model.runs == [[[1, 2, 3]]])

        // Undo brings the text back, and the decision is in play again.
        model.undo()
        await model.settled()
        #expect(model.decisionCount(for: id) == 1)
        #expect(model.runs == [[[1, 2, 3], [4], [5]]])
    }

    @Test func aForcedJoinThatDoesNotFitIsMadeAndFlagged() async {
        let model = await model()
        await set(model, .joinPrevious, verse: 4)
        #expect(model.runs == [[[1, 2, 3, 4], [5, 6]]])
        #expect(model.output?.deck.groups[0].slides[0].issues.contains { $0.kind == .overflow } == true)
    }

    @Test func nothingIsDecidedWhileASheetIsOpen() async {
        let model = await model()
        model.openExport()
        await set(model, .newSlide, verse: 2)
        #expect(model.entries[0].overrides.isEmpty)
        model.closeExport()

        await set(model, .newSlide, verse: 2)
        model.openExport()
        #expect(!model.canClearBreaks(entry: model.entries[0].id))
        model.clearBreaks(entry: model.entries[0].id)
        #expect(model.entries[0].overrides.count == 1)
    }

    // MARK: - Join (Review focus 2)

    @Test func joinIsAllowedOnlyOnASlidesFirstVerseAfterTheGroupsFirstSlide() async {
        let model = await model()
        let first = slide(model, 0, 0), second = slide(model, 0, 1)
        #expect(!model.canJoin(unit(model, 1), on: first), "the group's first verse")
        #expect(!model.canJoin(unit(model, 2), on: first), "not its slide's first")
        #expect(model.canJoin(unit(model, 4), on: second))
        #expect(!model.canJoin(unit(model, 5), on: second))
    }

    @Test func theJoinHandleSitsBeforeASlideThatCanJoinBack() async {
        let model = await model()
        #expect(model.preview.groups[0].slides.map(\.joinUnit) == [nil, unit(model, 4)])
    }

    @Test func aCutVerseHasNoJoinBetweenItsPartsAndSaysWhy() async {
        let model = await cutModel()
        #expect(model.runs == [[[1], [2], [2, 3, 4]]])
        let slides = model.preview.groups[0].slides
        // A handle before part 1 (it can join verse 1's slide), none before part 2.
        #expect(slides.map(\.joinUnit) == [nil, unit(model, 2), nil])
        #expect(model.canJoin(unit(model, 2), on: slides[1].id))
        #expect(!model.canJoin(unit(model, 2), on: slides[2].id))

        // Shown large, the part's slide says the box cut it; a whole verse's slide doesn't.
        showLarge(model, 0, 2)
        #expect(model.cutByBoxNote == "A long verse is cut into parts by the box, not by hand")
        #expect(!model.canJoin, "the cursor is on part 2")
        // Between the part and verse 3: a mark; between the parts (two slides): none.
        #expect(model.breakMarks(for: slides[2].id).map(\.unit) == [unit(model, 3), unit(model, 4)])
        showLarge(model, 0, 0)
        #expect(model.cutByBoxNote == nil)
    }

    // MARK: - The fill mode (SPL-8)

    @Test func aSlideThatBeginsWithARestCannotJoinTheSlideBefore() async {
        let model = await fillModel()
        #expect(model.runs == [[[1, 2], [2, 3], [3]]])
        let slides = model.preview.groups[0].slides
        // The handle and the key: none before a rest, in the middle or at the end.
        #expect(slides.map(\.joinUnit) == [nil, nil, nil])
        #expect(!model.canJoin(unit(model, 2), on: slides[1].id))
        #expect(!model.canJoin(unit(model, 3), on: slides[2].id))
        showLarge(model, 0, 1)
        #expect(!model.canJoin, "the cursor is on the rest")
    }

    @Test func aSlideHoldingARestAndAHeadKeepsTheMarkBetweenTheVerses() async {
        let model = await fillModel()
        // Verse 2's rest, then verse 3's head: a new slide can start at verse 3, not at the rest.
        #expect(model.breakMarks(for: slide(model, 0, 1)).map(\.unit) == [unit(model, 3)])
        #expect(model.breakMarks(for: slide(model, 0, 0)).map(\.unit) == [unit(model, 2)])
        showLarge(model, 0, 1)
        model.preview.moveVerseCursor(by: 1)
        #expect(model.preview.verseCursor == unit(model, 3))
        model.breakHere()
        await model.settled()
        #expect(model.entries[0].overrides == [unit(model, 3): .newSlide])
        #expect(model.runs == [[[1, 2], [2], [3]]])
    }

    @Test func theLargeSlidesNoteSaysTheModeFillsTheSlides() async {
        let model = await fillModel()
        showLarge(model, 0, 1)
        #expect(model.cutByBoxNote == "Verses 2 and 3 are cut to fill the slides", "verse 2's rest, verse 3's head")
        showLarge(model, 0, 0)
        #expect(model.cutByBoxNote == "Verse 2 is cut to fill the slides", "its head")
        showLarge(model, 0, 1)

        // The entry's own mode decides, not the list's: the built note where it isn't fill.
        model.setMode(.joinIfFits, for: model.entries[0].id)
        await model.settled()
        #expect(model.cutByBoxNote == nil, "as many as fit cuts nothing here")
        model.setMode(.fillSlides)
        model.setMode(.onePerVerse, for: model.entries[0].id)
        await model.settled()
        #expect(model.cutByBoxNote == nil)
        model.setMode(nil, for: model.entries[0].id)
        await model.settled()
        #expect(model.cutByBoxNote == "Verses 2 and 3 are cut to fill the slides")
    }

    /// The note says why the verse was cut, wherever the cut was made: a head on a slide that
    /// holds other text, and its rest, are cut to fill; a verse too long for an empty box is cut by
    /// the box, in the fill mode as in the others.
    @Test func theNoteFollowsWhereTheCutWasMadeInEachMode() async {
        let model = await cutModel()
        model.setMode(.fillSlides, for: model.entries[0].id)
        await model.settled()
        showLarge(model, 0, 1)
        #expect(model.cutByBoxNote == "Verse 2 is cut to fill the slides")
        model.setMode(.joinIfFits, for: model.entries[0].id)
        await model.settled()
        showLarge(model, 0, 1)
        #expect(model.cutByBoxNote == "A long verse is cut into parts by the box, not by hand")
    }

    @Test func aVerseTooLongForAnEmptyBoxIsCutByTheBoxEvenInTheFillMode() async {
        // The long verse begins the list: no text before it on its slide, so no head is cut to fill.
        let model = await cutModel("Ин 1:2", mode: .fillSlides)
        #expect(model.preview.groups[0].slides.count >= 2)
        showLarge(model, 0, 0)
        #expect(model.cutByBoxNote == "A long verse is cut into parts by the box, not by hand")
        showLarge(model, 0, 1)
        #expect(model.cutByBoxNote == "A long verse is cut into parts by the box, not by hand")
    }

    @Test func aHeadAndItsRestAreCutToFillTheSlides() async {
        let model = await cutModel(mode: .fillSlides)
        showLarge(model, 0, 0)
        #expect(model.cutByBoxNote == "Verse 2 is cut to fill the slides", "the head, after verse 1")
        showLarge(model, 0, 1)
        #expect(model.cutByBoxNote == "Verse 2 is cut to fill the slides", "its rest")
    }

    @Test func aNewSlideIsIdleOnlyWhereTheVerseStartedASlideAnyway() async {
        let model = await fillModel()
        // New slide on verse 3, which the fill cut: the slides change, so it isn't idle.
        await set(model, .newSlide, verse: 3)
        #expect(model.runs == [[[1, 2], [2], [3]]])
        #expect(model.pins(for: slide(model, 0, 2)).map(\.changesNothing) == [false])

        // New slide on verse 1, which begins a slide anyway: idle.
        await set(model, .newSlide, verse: 1)
        let pins = model.preview.groups[0].slides.flatMap { model.pins(for: $0.id) }
        #expect(pins.map(\.unit) == [unit(model, 1), unit(model, 3)])
        #expect(pins.map(\.changesNothing) == [true, false])
    }

    @Test func joinOnACutVersesFirstPartActsOnTheWholeVerse() async {
        let model = await cutModel()
        showLarge(model, 0, 1)
        #expect(model.preview.verseCursor == unit(model, 2))
        #expect(model.canJoin)
        model.joinPrevious()
        await model.settled()
        #expect(model.entries[0].overrides == [unit(model, 2): .joinPrevious])
        // The planner cuts the verse rather than join it: the decision changes nothing, so its pin is dimmed.
        #expect(model.runs == [[[1], [2], [2, 3, 4]]])
        #expect(model.pins(for: slide(model, 0, 1)).map(\.changesNothing) == [true])
    }

    // MARK: - Pins (Review focus 3)

    @Test func aPinIsDimmedExactlyWhenItsDecisionChangesNothing() async {
        let model = await model()
        // Verse 4 starts slide 2 anyway; verse 2 doesn't start one.
        await set(model, .newSlide, verse: 4)
        #expect(model.pins(for: slide(model, 0, 1)).map(\.unit) == [unit(model, 4)])
        #expect(model.pins(for: slide(model, 0, 1)).map(\.changesNothing) == [true])

        await set(model, .newSlide, verse: 2)
        #expect(model.runs == [[[1], [2, 3], [4, 5, 6]]])
        // Without its decision verse 4 would now join verse 2's slide: both decisions count.
        #expect(model.pins(for: slide(model, 0, 1)).map(\.unit) == [unit(model, 2)])
        #expect(model.pins(for: slide(model, 0, 2)).map(\.unit) == [unit(model, 4)])
        #expect(model.pins(for: slide(model, 0, 1)).map(\.changesNothing) == [false])
        #expect(model.pins(for: slide(model, 0, 2)).map(\.changesNothing) == [false])
        #expect(model.pins(for: slide(model, 0, 0)).isEmpty)
    }

    @Test func aJoinThatJoinsAnywayAndAloneOnALoneVerseChangeNothing() async {
        let model = await model()
        await set(model, .joinPrevious, verse: 3)
        await set(model, .alone, verse: 6, entry: 0)
        #expect(model.runs == [[[1, 2, 3], [4, 5], [6]]])
        let pins = model.preview.groups[0].slides.flatMap { model.pins(for: $0.id) }
        #expect(pins.map(\.unit) == [unit(model, 3), unit(model, 6)])
        #expect(pins.map(\.changesNothing) == [true, false])
        #expect(pins.map(\.decision) == [.joinPrevious, .alone])
    }

    @Test func pinsAreCountedOnTheSlideAndTheEntry() async {
        let model = await model("Ин 1:1-6\nИн 2:1-3")
        await set(model, .newSlide, verse: 2)
        await set(model, .alone, verse: 5)
        #expect(model.decisionCount(for: model.entries[0].id) == 2)
        #expect(model.decisionCount(for: model.entries[1].id) == 0)
        #expect(model.preview.groups[0].slides.map { model.pins(for: $0.id).count } == [0, 1, 1, 0])
        #expect(model.pins(for: slide(model, 0, 1)).first?.label == "Verse 2: new slide")
        await set(model, .newSlide, verse: 1)
        #expect(model.pins(for: slide(model, 0, 0)).first?.label == "Verse 1: new slide, changes nothing")
    }

    // MARK: - The dimmed pins come after the deck

    @Test func aReplanPublishesTheDeckBeforeTheIdleDecisions() async {
        let probe = IdleProbe()
        let model = await harness.model(measurer: probe)
        await model.read("Ин 1:1-6")
        probe.holds = true
        model.setDecision(.newSlide, unit: unit(model, 4), entry: model.entries[0].id)
        // The deck is there while the entry planned without the decision still waits.
        await waitUntil { !model.isPlanning }
        #expect(model.runs == [[[1, 2, 3], [4, 5, 6]]])
        #expect(model.pins(for: slide(model, 0, 1)).map(\.changesNothing) == [false])
        probe.release()
        await model.settled()
        #expect(model.pins(for: slide(model, 0, 1)).map(\.changesNothing) == [true])
    }

    @Test func anEditToAnotherEntryDoesNotPlanThisEntrysIdleDecisionsAgain() async {
        let probe = IdleProbe()
        let model = await harness.model(measurer: probe)
        await model.read("Ин 1:1-6\nИн 2:1-3")
        await set(model, .newSlide, verse: 4)
        let planned = probe.count
        #expect(planned >= 1, "the entry was planned without its decision")

        model.fix(model.entries[1].id, text: "Ин 2:1-4")
        await model.settled()
        #expect(probe.count == planned)
        #expect(model.pins(for: slide(model, 0, 1)).map(\.changesNothing) == [true])

        // A change of this entry plans it again.
        await set(model, .alone, verse: 6)
        #expect(probe.count > planned)
    }

    // MARK: - The cursor (Review focus 5)

    @Test func theCursorStartsOnTheLargeSlidesFirstVerse() async {
        let model = await model()
        #expect(model.preview.verseCursor == nil)
        showLarge(model, 0, 1)
        #expect(model.preview.verseCursor == unit(model, 4))
    }

    @Test func upAndDownWalkTheVersesAndCrossSlidesAndGroups() async {
        let model = await model("Ин 1:1-6\nИн 2:1-2")
        showLarge(model)
        var walked: [Int] = []
        for _ in 0..<9 {
            model.preview.moveVerseCursor(by: 1)
            walked.append(model.preview.verseCursor?.verse ?? 0)
        }
        // On from verse 1 to the next group's last verse, and no further.
        #expect(walked == [2, 3, 4, 5, 6, 1, 2, 2, 2])
        #expect(model.preview.largeSlide?.id == slide(model, 1, 0))
        #expect(model.selection == model.entries[1].id)

        model.preview.moveVerseCursor(by: -1)
        model.preview.moveVerseCursor(by: -1)
        #expect(model.preview.verseCursor == unit(model, 6))
        #expect(model.preview.largeSlide?.id == slide(model, 0, 1))
        #expect(model.selection == model.entries[0].id)
    }

    @Test func theCursorWalksThePartsOfACutVerse() async {
        let model = await cutModel()
        showLarge(model)
        model.preview.moveVerseCursor(by: 1)
        #expect(model.preview.largeSlide?.id == slide(model, 0, 1))
        model.preview.moveVerseCursor(by: 1)
        #expect(model.preview.largeSlide?.id == slide(model, 0, 2))
        #expect(model.preview.verseCursor == unit(model, 2))
        model.preview.moveVerseCursor(by: 1)
        #expect(model.preview.verseCursor == unit(model, 3))
    }

    @Test func afterADecisionTheCursorStaysOnItsVerseOnAnotherSlide() async {
        let model = await model()
        showLarge(model)
        model.preview.moveVerseCursor(by: 1)
        model.preview.moveVerseCursor(by: 1)
        #expect(model.preview.verseCursor == unit(model, 3))

        model.breakHere()
        await model.settled()
        #expect(model.runs == [[[1, 2], [3, 4, 5], [6]]])
        #expect(model.preview.largeSlide?.id == slide(model, 0, 1))
        #expect(model.preview.verseCursor == unit(model, 3))

        model.joinPrevious()
        await model.settled()
        #expect(model.runs == [[[1, 2, 3], [4, 5, 6]]])
        #expect(model.preview.largeSlide?.id == slide(model, 0, 0))
        #expect(model.preview.verseCursor == unit(model, 3))
    }

    @Test func aClickOnAVersePutsTheCursorThere() async {
        let model = await model()
        showLarge(model)
        model.preview.setVerseCursor(unit(model, 3))
        #expect(model.preview.verseCursor == unit(model, 3))
        // A verse that isn't on the slide doesn't move it.
        model.preview.setVerseCursor(unit(model, 5))
        #expect(model.preview.verseCursor == unit(model, 3))
        // Another slide starts on its first verse again.
        model.preview.selectNextSlide()
        #expect(model.preview.verseCursor == unit(model, 4))
    }

    // MARK: - Actions on the cursor, keys and menu

    @Test func theFourActionsActOnTheCursorsVerse() async {
        let model = await model()
        showLarge(model, 0, 1)
        model.preview.moveVerseCursor(by: 1)
        model.alone()
        await model.settled()
        #expect(model.entries[0].overrides == [unit(model, 5): .alone])
        #expect(model.preview.verseCursor == unit(model, 5))
        model.automatic()
        await model.settled()
        #expect(model.entries[0].overrides.isEmpty)
        model.breakHere()
        await model.settled()
        #expect(model.entries[0].overrides == [unit(model, 5): .newSlide])
    }

    @Test func joinIsOffUnlessTheCursorIsOnItsSlidesFirstVerse() async {
        let model = await model()
        showLarge(model, 0, 1)
        #expect(model.canJoin)
        model.preview.moveVerseCursor(by: 1)
        #expect(!model.canJoin)
        model.joinPrevious()
        await model.settled()
        #expect(model.entries[0].overrides.isEmpty)
        #expect(model.handleSlideKey(.join), "the key is the view's, and does nothing")
        #expect(model.entries[0].overrides.isEmpty)
    }

    @Test func theKeysActOnlyWhileTheLargeViewHasTheFocus() async {
        let model = await model()
        // The grid: no key is the large view's.
        model.preview.focusChanged(true)
        #expect(!model.canSetBreaks)
        #expect(!model.handleSlideKey(.newSlide))
        #expect(!model.handleSlideKey(.down))

        showLarge(model)
        #expect(model.canSetBreaks)
        #expect(model.handleSlideKey(.down))
        #expect(model.handleSlideKey(.down))
        #expect(model.preview.verseCursor == unit(model, 3))
        #expect(model.handleSlideKey(.alone))
        await model.settled()
        #expect(model.entries[0].overrides == [unit(model, 3): .alone])
        #expect(model.handleSlideKey(.up))
        #expect(model.handleSlideKey(.newSlide))
        #expect(model.handleSlideKey(.automatic))
        await model.settled()
        #expect(model.entries[0].overrides == [unit(model, 3): .alone])

        // The focus elsewhere (a field, the list): the keys type there.
        model.preview.focusChanged(false)
        #expect(!model.canSetBreaks)
        #expect(!model.handleSlideKey(.alone))
        #expect(!model.handleSlideKey(.down))
    }

    @Test func theActionsAreOffWhileASheetIsOpen() async {
        let model = await model()
        showLarge(model, 0, 1)
        model.openExport()
        #expect(!model.canSetBreaks)
        #expect(!model.canJoin)
        #expect(!model.handleSlideKey(.newSlide))
        model.breakHere()
        model.joinPrevious()
        #expect(model.entries[0].overrides.isEmpty)
    }

    @Test func theActionsAreOffWhileTheThemeSheetIsOpen() async {
        let model = await model()
        showLarge(model, 0, 1)
        model.openThemeSheet()
        #expect(model.themeSheet != nil)
        #expect(!model.canSetBreaks)
        #expect(BreakChoice.allCases.allSatisfy { !model.canChoose($0) }, "the Slide menu's items")
        #expect(!model.handleSlideKey(.newSlide))
        #expect(!model.handleSlideKey(.down))
        model.choose(.alone)
        #expect(model.entries[0].overrides.isEmpty)
        model.closeThemeSheet()
        await model.settled()
        #expect(model.canSetBreaks)
    }

    @Test func theKeysAreOffWhileARowIsEditedOrTheBuilderIsOpen() async {
        let model = await model()
        showLarge(model)
        #expect(model.canSetBreaks)

        model.beginEditing(model.entries[0].id)
        #expect(!model.canSetBreaks)
        #expect(!model.handleSlideKey(.newSlide))
        model.cancelEditing()

        // Text in the add field keeps the builder open, wherever the focus is.
        model.addText = "Ин 2"
        #expect(model.builder != nil)
        model.preview.focusChanged(true)
        #expect(!model.canSetBreaks)
        #expect(!model.handleSlideKey(.alone))
        model.addText = ""
        model.reviewFocus = nil
        #expect(model.builder == nil)
        #expect(model.canSetBreaks)
    }

    @Test func aKeyWithCommandOptionOrControlIsNotTheLargeViews() async {
        let model = await model()
        showLarge(model)
        for modifiers: KeyModifiers in [.command, .option, .control, [.command, .option]] {
            for key: SlideKey in [.up, .down, .automatic, .newSlide] {
                #expect(!model.handleSlideKey(key, modifiers: modifiers), "\(key) with \(modifiers.rawValue)")
            }
        }
        #expect(model.preview.verseCursor == unit(model, 1))
        #expect(model.entries[0].overrides.isEmpty)
        // Shift is no command: ⇧↓ moves, and `B` is the key in either case.
        #expect(model.handleSlideKey(.down, modifiers: .shift))
        #expect(model.preview.verseCursor == unit(model, 2))
    }

    @Test func theKeysLineIsSaidInWords() {
        #expect(BreakChoice.spokenKeysLine == "Keys: B new slide, J join, A alone, Delete automatic")
    }

    @Test func theChoicesNameTheirKeysAndShortcuts() {
        #expect(BreakChoice.allCases.map(\.decision) == [.newSlide, .joinPrevious, .alone, nil])
        #expect(BreakChoice.allCases.map(\.key) == ["B", "J", "A", "⌫"])
        #expect(BreakChoice.keysLine == "B new slide · J join · A alone · ⌫ automatic")
        #expect(Set(BreakChoice.allCases.map(\.title)).count == 4)
    }

    @Test func aTypedLetterIsItsKeyAlsoWhereItSitsOnARussianKeyboard() {
        #expect(["b", "B", "и", "И"].map { SlideKey(character: $0) } == Array(repeating: .newSlide, count: 4))
        #expect(["j", "J", "о", "О"].map { SlideKey(character: $0) } == Array(repeating: .join, count: 4))
        #expect(["a", "A", "ф", "Ф"].map { SlideKey(character: $0) } == Array(repeating: .alone, count: 4))
        #expect(["x", "1", " ", "й"].map { SlideKey(character: $0) } == [nil, nil, nil, nil])
    }

    @Test func clearBreaksInTheEntryMenuActsOnTheSelectedEntry() async {
        let model = await model("Ин 1:1-6\nИн 2:1-6")
        await set(model, .newSlide, verse: 2)
        #expect(!model.canClearBreaksOfSelection, "nothing selected")
        model.selection = model.entries[1].id
        #expect(!model.canClearBreaksOfSelection, "no decisions")
        model.selection = model.entries[0].id
        #expect(model.canClearBreaksOfSelection)
        model.clearBreaksOfSelection()
        #expect(model.entries[0].overrides.isEmpty)
    }

    @Test func theDecisionsAreCountedInWords() {
        #expect(AppModel.breaksText(0) == nil)
        #expect(AppModel.breaksText(1) == "1 break set by hand")
        #expect(AppModel.breaksText(3) == "3 breaks set by hand")
    }

    @Test func aVerseIsNamedByItsNumber() async {
        let model = await model()
        #expect(model.verseLabel(unit(model, 2)) == "Verse 2")
        #expect(model.markLabel(unit(model, 2)) == "Start a new slide at verse 2")
    }

    // MARK: - Marks

    @Test func theMarksOfASlideStartItsVersesAfterTheFirst() async {
        let model = await model()
        #expect(model.breakMarks(for: slide(model, 0, 0)).map(\.unit) == [unit(model, 2), unit(model, 3)])
        let verses = model.preview.verses(of: slide(model, 0, 0))
        #expect(verses?.verses.map(\.unit) == [1, 2, 3].map { unit(model, $0) })
    }

    @Test func aClickOnAMarkStartsANewSlideThere() async {
        let model = await model()
        let mark = model.breakMarks(for: slide(model, 0, 1)).last!
        model.setDecision(.newSlide, unit: mark.unit, entry: model.entries[0].id)
        await model.settled()
        #expect(model.runs == [[[1, 2, 3], [4, 5], [6]]])
    }
}

/// The fake measurer, watching for a verse box that holds `И 1:3` and `И 1:4` together: with a
/// new slide forced at verse 4 only the entry planned without that decision measures it. It
/// counts those, and while `holds` is set, holds them until `release()`.
private final class IdleProbe: Measurer, @unchecked Sendable {
    private let lock = NSLock()
    private let gate = Gate()
    private var seen = 0
    private var holding = false

    var holds: Bool {
        get { lock.withLock { holding } }
        set { lock.withLock { holding = newValue } }
    }

    var count: Int { lock.withLock { seen } }

    func release() {
        gate.open()
    }

    func measure(_ text: BoxText, in box: Box) throws(StylerError) -> Fit {
        let texts = text.segments.map(\.text)
        if texts.contains("И 1:3") && texts.contains("И 1:4") {
            let hold = lock.withLock { () -> Bool in
                seen += 1
                return holding
            }
            if hold { gate.pass() }
        }
        return try fakeMeasurer.measure(text, in: box)
    }
}
