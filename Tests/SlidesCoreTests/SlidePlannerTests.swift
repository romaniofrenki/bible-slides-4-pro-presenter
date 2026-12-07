import CoreGraphics
import Foundation
import SlidesCore
import TestSupport
import Testing

// Made-up texts only: verse v of a test passage is a run of one letter, as long as the test asks.

private let proverbs = Book(code: "PRO")!
private let numbering = Numbering(scheme: "rsc", corrections: [])

/// A made-up translation of one chapter (Proverbs 9): `lengths[v - 1]` letters at verse v, nil for
/// none; `title` at verse 0.
private func translation(_ id: String, name: String, letter: Character, lengths: [Int?],
                         title: String? = nil) -> TranslationData {
    let verses = lengths.map { $0.map { String(repeating: letter, count: $0) } }
    return TranslationData(
        info: TranslationInfo(id: id, name: id, shortName: id, language: "ru", numbering: numbering),
        books: [.init(code: "PRO", name: name, chapters: Array(repeating: [nil], count: 8) + [[title] + verses])])
}

/// Proverbs 9 from verse `from` (or the title, `from: 0`) to the chapter's end, in language 1
/// (book `Пр`, letter x) and, when `second` is given, language 2 (book `Pr`, letter y). The
/// reference is typed in language 1, or in language 2 when `typedInSecond`.
private func passage(_ lengths: [Int?], second: [Int?]? = nil, from: Int = 1, title: String? = nil,
                     typedInSecond: Bool = false) throws -> Passage {
    let one = translation("one", name: "Пр", letter: "x", lengths: lengths, title: title)
    let sources = [one] + (second.map { [translation("two", name: "Pr", letter: "y", lengths: $0)] } ?? [])
    let reference = Reference(book: proverbs, spans: [Reference.Span(
        start: Reference.Point(chapter: 9, verse: from == 0 ? nil : from),
        end: Reference.Point(chapter: 9, verse: lengths.count))])
    return try PassageBuilder.passage(for: reference, typedIn: typedInSecond ? sources[1] : one, from: sources)
}

/// A passage of verses 1...n, each `length` letters long.
private func passage(count: Int, length: Int = 3) throws -> Passage {
    try passage(Array(repeating: length, count: count))
}

private func id(_ verse: Int) -> VerseUnitID {
    VerseUnitID(translationID: "one", book: proverbs.number, chapter: 9, verse: verse)
}

private func box(_ name: String) -> Box {
    Box(id: name, name: name, frame: CGRect(x: 0, y: 0, width: 100, height: 100),
        style: BoxStyle(fontName: "Fake", fontSize: 10))
}

private let verse1 = Slot(role: .verse, language: .first)
private let reference1 = Slot(role: .reference, language: .first)
private let verse2 = Slot(role: .verse, language: .second)
private let reference2 = Slot(role: .reference, language: .second)

/// Boxes `v1`, `r1`, `v2`, `r2`: the verse and reference box of each language.
private let boxes: [Slot: Box] = [verse1: box("v1"), reference1: box("r1"), verse2: box("v2"), reference2: box("r2")]

/// Verse boxes of 2 lines of 10 characters; reference boxes that hold anything, unless given.
private func measurer(referenceLimits: FakeMeasurer.Limits = (100, 1),
                      verseLimits: FakeMeasurer.Limits = (10, 2)) -> FakeMeasurer {
    FakeMeasurer(charactersPerLine: verseLimits.charactersPerLine, linesPerBox: verseLimits.linesPerBox,
                 perBoxName: ["r1": referenceLimits, "r2": referenceLimits])
}

/// Plans with the four boxes, and checks that the slides hold every unit once, in order.
private func plan(_ passage: Passage, _ input: SlidePlanInput = SlidePlanInput(),
                  measurer: any Measurer = measurer()) throws -> [DeckSlide] {
    let slides = try SlidePlanner.plan(passage, input: input, boxes: boxes, measurer: measurer)
    #expect(slides.flatMap(\.unitIDs) == passage.units.map(\.id), "units lost, repeated or out of order")
    return slides
}

private func id(_ verse: Int, in translation: String) -> VerseUnitID {
    VerseUnitID(translationID: translation, book: proverbs.number, chapter: 9, verse: verse)
}

/// Counts its measurements (fake limits: 2 lines of 10).
private final class CountingMeasurer: Measurer, @unchecked Sendable {
    private let lock = NSLock()
    private var calls = 0
    var count: Int { lock.withLock { calls } }

    func measure(_ text: BoxText, in box: Box) throws(StylerError) -> Fit {
        lock.withLock { calls += 1 }
        return try measurer().measure(text, in: box)
    }
}

/// The verse numbers on each slide.
private func runs(_ slides: [DeckSlide]) -> [[Int]] {
    slides.map { $0.unitIDs.map(\.verse) }
}

/// A fake that also calls a fitting box tight when its name is in `tightBoxes`.
private struct TightMeasurer: Measurer {
    var base: FakeMeasurer
    var tightBoxes: Set<String>

    func measure(_ text: BoxText, in box: Box) throws(StylerError) -> Fit {
        var fit = try base.measure(text, in: box)
        fit.tight = fit.fits && tightBoxes.contains(box.name)
        return fit
    }
}

struct SlidePlannerTests {
    // MARK: - Modes

    @Test func onePerVerseGivesOneSlidePerUnit() throws {
        let slides = try plan(passage(count: 3), SlidePlanInput(mode: .onePerVerse))
        #expect(runs(slides) == [[1], [2], [3]])
    }

    @Test func joinIfFitsFillsSlidesGreedily() throws {
        // 20 characters a box; a verse counts its letters plus 1 for its number, plus 1 space
        // between verses: 6+1+6+1+6 = 20 fits exactly, +1+9 doesn't; 9+1+4 = 14, +1+16 doesn't;
        // 16+1+5 doesn't.
        let slides = try plan(passage([5, 5, 5, 8, 3, 15, 4]))
        #expect(runs(slides) == [[1, 2, 3], [4, 5], [6], [7]])
        #expect(slides.allSatisfy { $0.issues.isEmpty })
    }

    @Test func tooLongVerseStaysAloneAndIsFlagged() throws {
        // Verse 2 (26 characters) overflows an empty box: it is alone, and verse 3 doesn't join it.
        // It is one word, so there is nothing to cut (SPL-5; a verse of several words is split:
        // SlidePlannerSplitTests).
        let slides = try plan(passage([3, 25, 3, 3]))
        #expect(runs(slides) == [[1], [2], [3, 4]])
        #expect(slides.map(\.issues) == [[], [SlideIssue(kind: .overflow, boxID: "v1")], []])
    }

    @Test func referenceBoxThatOverflowsAloneIsFlaggedButDoesNotStopJoins() throws {
        // `Пр 9:1` (6 characters) never fits a 3-character reference box.
        let slides = try plan(passage(count: 3), measurer: measurer(referenceLimits: (3, 1)))
        #expect(runs(slides) == [[1, 2, 3]])
        #expect(slides[0].issues == [SlideIssue(kind: .overflow, boxID: "r1")])
    }

    @Test func joinStopsWhenTheReferenceBoxWouldStartOverflowing() throws {
        // An 8-character reference box: `Пр 9:8-9` fits, `Пр 9:8-10` doesn't, `Пр 9:10` does.
        let slides = try plan(passage(Array(repeating: 3, count: 10), from: 8), measurer: measurer(referenceLimits: (8, 1)))
        #expect(runs(slides) == [[8, 9], [10]])
        #expect(slides.allSatisfy { $0.issues.isEmpty })
    }

    @Test func referenceModePassageIgnoresTheReferenceBoxForJoining() throws {
        // The passage's reference `Пр 9:8-10` overflows on every slide; it stops no join.
        let slides = try plan(passage(Array(repeating: 3, count: 10), from: 8), SlidePlanInput(referenceMode: .passage),
                              measurer: measurer(referenceLimits: (8, 1)))
        #expect(runs(slides) == [[8, 9, 10]])
        #expect(slides[0].issues == [SlideIssue(kind: .overflow, boxID: "r1")])
    }

    // MARK: - Overrides

    @Test func overrideNewSlideBreaks() throws {
        let slides = try plan(passage(count: 3), SlidePlanInput(overrides: [id(2): .newSlide]))
        #expect(runs(slides) == [[1], [2, 3]])
    }

    @Test func overrideJoinPreviousForcesAndFlagsOverflow() throws {
        // 11+1+11 = 23 doesn't fit: forced anyway, flagged; verse 3 doesn't join the overflow.
        let slides = try plan(passage([10, 10, 3]), SlidePlanInput(overrides: [id(2): .joinPrevious]))
        #expect(runs(slides) == [[1, 2], [3]])
        #expect(slides.map(\.issues) == [[SlideIssue(kind: .overflow, boxID: "v1")], []])
    }

    @Test func overrideJoinPreviousWorksInOnePerVerse() throws {
        let slides = try plan(passage(count: 3), SlidePlanInput(mode: .onePerVerse, overrides: [id(3): .joinPrevious]))
        #expect(runs(slides) == [[1], [2, 3]])
    }

    @Test func overrideAloneIsolatesTheUnit() throws {
        let slides = try plan(passage(count: 4), SlidePlanInput(overrides: [id(2): .alone]))
        #expect(runs(slides) == [[1], [2], [3, 4]])
    }

    @Test func aloneWinsOverJoinPreviousOnTheNextUnit() throws {
        let slides = try plan(passage(count: 3), SlidePlanInput(overrides: [id(2): .alone, id(3): .joinPrevious]))
        #expect(runs(slides) == [[1], [2], [3]])
    }

    @Test func staleOverrideIsIgnored() throws {
        let otherTranslation = VerseUnitID(translationID: "two", book: proverbs.number, chapter: 9, verse: 2)
        let slides = try plan(passage(count: 3), SlidePlanInput(overrides: [id(7): .alone, otherTranslation: .newSlide]))
        #expect(runs(slides) == [[1, 2, 3]])
    }

    @Test func anOverrideOnTheFirstUnitChangesNothing() throws {
        for decision in [BreakDecision.newSlide, .joinPrevious] {
            #expect(runs(try plan(passage(count: 2), SlidePlanInput(overrides: [id(1): decision]))) == [[1, 2]])
        }
    }

    // MARK: - Texts, references and labels

    @Test func segmentsCarryNumbersAndUnitIDs() throws {
        let slides = try plan(passage([2, 3]))
        #expect(slides[0].boxes["v1"]?.text == BoxText([
            .init(text: "xx", verseNumber: 1, unitID: id(1)),
            .init(text: "xxx", verseNumber: 2, unitID: id(2)),
        ]))
    }

    @Test func numbersOffGivesNoNumbers() throws {
        let slides = try plan(passage([2, 3]), SlidePlanInput(showVerseNumbers: false))
        #expect(slides[0].boxes["v1"]?.text == BoxText([
            .init(text: "xx", unitID: id(1)),
            .init(text: "xxx", unitID: id(2)),
        ]))
    }

    @Test func aTitleNeverHasANumber() throws {
        let slides = try plan(passage([2], from: 0, title: "Tt"))
        #expect(slides[0].boxes["v1"]?.text == BoxText([
            .init(text: "Tt", unitID: id(0)),
            .init(text: "xx", verseNumber: 1, unitID: id(1)),
        ]))
        #expect(slides[0].label == "Пр 9:1")
    }

    @Test func referenceTextsPerMode() throws {
        let bySlide = try plan(passage(count: 3), SlidePlanInput(overrides: [id(3): .newSlide]))
        #expect(bySlide.map { $0.boxes["r1"]?.text } == [BoxText(plain: "Пр 9:1-2"), BoxText(plain: "Пр 9:3")])
        let byPassage = try plan(passage(count: 3), SlidePlanInput(overrides: [id(3): .newSlide], referenceMode: .passage))
        #expect(byPassage.map { $0.boxes["r1"]?.text } == [BoxText(plain: "Пр 9:1-3"), BoxText(plain: "Пр 9:1-3")])
    }

    @Test func labelIsTheSlidesReferenceInLanguageOne() throws {
        let slides = try plan(passage([3, 3, 3], second: [3, 3, 3]),
                              SlidePlanInput(overrides: [id(3): .newSlide], referenceMode: .passage))
        #expect(slides.map(\.label) == ["Пр 9:1-2", "Пр 9:3"])
    }

    // MARK: - Fit and issues

    @Test func everyBoxHasItsFitAndIssuesNameTheirBox() throws {
        let fake = measurer(referenceLimits: (3, 1))
        let tight = TightMeasurer(base: fake, tightBoxes: ["v2"])
        let slides = try plan(passage([25], second: [3]), measurer: tight)
        #expect(slides.count == 1)
        for (slot, box) in boxes {
            let deckBox = try #require(slides[0].boxes[box.id], "\(slot)")
            #expect(deckBox.fit == (try tight.measure(deckBox.text, in: box)))
        }
        #expect(slides[0].issues == [
            SlideIssue(kind: .overflow, boxID: "v1"),
            SlideIssue(kind: .overflow, boxID: "r1"),
            SlideIssue(kind: .tight, boxID: "v2"),
            SlideIssue(kind: .overflow, boxID: "r2"),
        ])
    }

    @Test func twoTranslationsFillBothLanguagesAndBothCountForTheFit() throws {
        // Language 2's verses are longer: 9+1+9 = 19 fits, +1+9 doesn't; language 1 would take all three.
        let slides = try plan(passage([3, 3, 3], second: [8, 8, 8]))
        #expect(runs(slides) == [[1, 2], [3]])
        #expect(slides[0].boxes["v2"]?.text == BoxText([
            .init(text: "yyyyyyyy", verseNumber: 1, unitID: id(1)),
            .init(text: "yyyyyyyy", verseNumber: 2, unitID: id(2)),
        ]))
        #expect(slides.map { $0.boxes["r2"]?.text } == [BoxText(plain: "Pr 9:1-2"), BoxText(plain: "Pr 9:3")])
        #expect(slides.map { $0.boxes["r1"]?.text } == [BoxText(plain: "Пр 9:1-2"), BoxText(plain: "Пр 9:3")])
    }

    @Test func aReferenceBoxInLanguageTwoAlsoStopsJoins() throws {
        // `Pr 9:8-10` is too long for language 2's box only.
        let slides = try SlidePlanner.plan(
            passage(Array(repeating: 3, count: 10), second: Array(repeating: 3, count: 10), from: 8),
            input: SlidePlanInput(), boxes: boxes,
            measurer: FakeMeasurer(charactersPerLine: 100, linesPerBox: 1, perBoxName: ["r2": (8, 1)]))
        #expect(runs(slides) == [[8, 9], [10]])
    }

    @Test func unitWithoutACounterpartIsFlagged() throws {
        let passage = try passage([3, 3, 3], second: [3, nil, 3])
        let joined = try plan(passage)
        #expect(runs(joined) == [[1, 2, 3]])
        // The missing verse is an empty segment that carries only its unit's ID.
        #expect(joined[0].boxes["v2"]?.text == BoxText([
            .init(text: "yyy", verseNumber: 1, unitID: id(1)),
            .init(text: "", unitID: id(2)),
            .init(text: "yyy", verseNumber: 3, unitID: id(3)),
        ]))
        #expect(joined[0].issues == [SlideIssue(kind: .noCounterpart, boxID: "v2")])

        let single = try plan(passage, SlidePlanInput(mode: .onePerVerse))
        #expect(single.map(\.issues) == [[], [SlideIssue(kind: .noCounterpart, boxID: "v2")], []])
        #expect(single[1].boxes["v2"]?.text == BoxText([.init(text: "", unitID: id(2))]))
        #expect(single[1].boxes["v2"]?.text.isEmpty == true)
        #expect(single[1].boxes["r2"]?.text == .empty)
    }

    @Test func neighbouringOneLanguageUnitsKeepThePassageOrder() throws {
        // Verse 2 only in language 2, verse 3 only in language 1 (as mapped numberings will give).
        var passage = try passage([3, 3, 3], second: [3, 3, 3])
        passage.units[1] = VerseUnit(id: id(2, in: "two"), verses: [[], passage.units[1].verses[1]])
        passage.units[2].verses[1] = []
        let slides = try plan(passage)
        #expect(slides.count == 1)
        #expect(slides[0].unitIDs == [id(1), id(2, in: "two"), id(3)])
    }

    @Test func issuesFollowTheSlotOrderVerseBoxFirst() throws {
        // Language 2's verse box: tight and without a counterpart; its reference box overflows.
        let tight = TightMeasurer(base: measurer(referenceLimits: (3, 1)), tightBoxes: ["v2"])
        let slides = try plan(passage([3, 3], second: [3, nil]), measurer: tight)
        #expect(slides[0].issues == [
            SlideIssue(kind: .overflow, boxID: "r1"),
            SlideIssue(kind: .tight, boxID: "v2"),
            SlideIssue(kind: .noCounterpart, boxID: "v2"),
            SlideIssue(kind: .overflow, boxID: "r2"),
        ])
    }

    @Test func labelFallsBackToTheFirstLanguageWithAVerse() throws {
        // Typed in language 2's numbering: verse 2 exists only there.
        let slides = try plan(passage([3, nil, 3], second: [3, 3, 3], typedInSecond: true),
                              SlidePlanInput(mode: .onePerVerse))
        #expect(slides.map(\.label) == ["Пр 9:1", "Pr 9:2", "Пр 9:3"])
    }

    @Test func onlyTheFitDecisionBuildsACandidateSlide() throws {
        // One slide built and measured (2 boxes) per slide: no candidate when the mode or an
        // override decides; a forced join builds its slide once.
        let onePerVerse = CountingMeasurer()
        _ = try plan(passage(count: 3), SlidePlanInput(mode: .onePerVerse), measurer: onePerVerse)
        #expect(onePerVerse.count == 6)
        let forced = CountingMeasurer()
        _ = try plan(passage(count: 3), SlidePlanInput(mode: .onePerVerse, overrides: [id(2): .joinPrevious, id(3): .alone]),
                     measurer: forced)
        // Verse 1, verses 1-2 (the forced join, once) and verse 3: three slides, 6 measurements.
        #expect(forced.count == 6)
    }

    // MARK: - Errors and edges

    @Test func missingSlotIsATypedError() throws {
        let one = try passage(count: 2)
        #expect(throws: SlidePlannerError.noBox(reference1)) {
            try SlidePlanner.plan(one, input: SlidePlanInput(), boxes: [verse1: box("v1")], measurer: measurer())
        }
        let two = try passage([3, 3], second: [3, 3])
        #expect(throws: SlidePlannerError.noBox(verse2)) {
            try SlidePlanner.plan(two, input: SlidePlanInput(), boxes: [verse1: box("v1"), reference1: box("r1")],
                                  measurer: measurer())
        }
        // A one-language passage needs no language-2 boxes.
        #expect(try SlidePlanner.plan(one, input: SlidePlanInput(), boxes: [verse1: box("v1"), reference1: box("r1")],
                                      measurer: measurer()).count == 1)
    }

    @Test func aThirdTranslationHasNoSlots() throws {
        var three = try passage([3, 3], second: [3, 3])
        three.translations.append(three.translations[1])
        three.bookNames.append(three.bookNames[1])
        three.verseCounts.append(three.verseCounts[1])
        three.units = three.units.map { VerseUnit(id: $0.id, verses: $0.verses + [$0.verses[1]]) }
        #expect(throws: SlidePlannerError.tooManyTranslations(3)) { try plan(three) }
    }

    @Test func emptyPassageGivesNoSlides() throws {
        var empty = try passage(count: 2)
        empty.units = []
        #expect(try plan(empty).isEmpty)
    }

    @Test func planningTwiceGivesEqualSlides() throws {
        let passage = try passage([5, 5, 5, 8, 3, 15, 4], second: [4, 9, 2, 2, 7, 1, 6])
        #expect(try plan(passage) == (try plan(passage)))
    }
}
