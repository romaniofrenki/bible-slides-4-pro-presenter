import CoreGraphics
import Foundation
import SlidesCore
import TestSupport
import Testing

// Made-up words only. The mode `joinOneLiners` (SPL-3): a unit joins the slide before it only when
// it is one line alone in every language that has it, every unit on that slide is too, and the
// slide still fits. Verse boxes hold 2 lines of 10 characters (the fake measurer: a verse counts
// its letters plus its number's digits, and one space between verses).

private let proverbs = Book(code: "PRO")!
private let numbering = Numbering(scheme: "rsc", corrections: [])

/// A run of `count` x's: a made-up verse of that many letters.
private func x(_ count: Int) -> String { String(repeating: "x", count: count) }

/// A made-up translation of Proverbs 9 (book `name`): `verses[v - 1]` at verse v, nil for none;
/// `title` at verse 0.
private func translation(_ id: String, name: String, _ verses: [String?], title: String? = nil) -> TranslationData {
    TranslationData(
        info: TranslationInfo(id: id, name: id, shortName: id, language: "ru", numbering: numbering),
        books: [.init(code: "PRO", name: name, chapters: Array(repeating: [nil], count: 8) + [[title] + verses])])
}

/// Proverbs 9 from verse `from` (the title with `from: 0`) to the end, in language 1 (`Пр`) and,
/// with `second`, language 2 (`Pr`), same numbering.
private func passage(_ first: [String?], second: [String?]? = nil, from: Int = 1, title: String? = nil) throws -> Passage {
    let one = translation("one", name: "Пр", first, title: title)
    let sources = [one] + (second.map { [translation("two", name: "Pr", $0)] } ?? [])
    let reference = Reference(book: proverbs, spans: [Reference.Span(
        start: Reference.Point(chapter: 9, verse: from == 0 ? nil : from),
        end: Reference.Point(chapter: 9, verse: first.count))])
    return try PassageBuilder.passage(for: reference, typedIn: one, from: sources)
}

/// Verses of the given letter counts, in language 1.
private func passage(lengths: [Int]) throws -> Passage {
    try passage(lengths.map(x))
}

private func id(_ verse: Int) -> VerseUnitID {
    VerseUnitID(translationID: "one", book: proverbs.number, chapter: 9, verse: verse)
}

private func box(_ name: String) -> Box {
    Box(id: name, name: name, frame: CGRect(x: 0, y: 0, width: 100, height: 100),
        style: BoxStyle(fontName: "Fake", fontSize: 10))
}

private let boxes: [Slot: Box] = [
    Slot(role: .verse, language: .first): box("v1"), Slot(role: .reference, language: .first): box("r1"),
    Slot(role: .verse, language: .second): box("v2"), Slot(role: .reference, language: .second): box("r2"),
]

/// Verse boxes of 2 lines of 10 characters; reference boxes that hold anything, unless given.
private func measurer(reference: FakeMeasurer.Limits = (100, 1)) -> FakeMeasurer {
    FakeMeasurer(charactersPerLine: 10, linesPerBox: 2, perBoxName: ["r1": reference, "r2": reference])
}

/// Plans in `joinOneLiners` unless another mode is given, and checks that the slides hold every
/// unit in order (a cut unit repeats on its part slides).
private func plan(_ passage: Passage, mode: SplitMode = .joinOneLiners, overrides: [VerseUnitID: BreakDecision] = [:],
                  referenceMode: ReferenceMode = .slide, showVerseNumbers: Bool = true,
                  measurer: any Measurer = measurer()) throws -> [DeckSlide] {
    let input = SlidePlanInput(mode: mode, overrides: overrides, referenceMode: referenceMode,
                               showVerseNumbers: showVerseNumbers)
    let slides = try SlidePlanner.plan(passage, input: input, boxes: boxes, measurer: measurer)
    #expect(unitsInOrder(slides) == passage.units.map(\.id), "units lost, repeated or out of order")
    return slides
}

/// The verse numbers on each slide.
private func runs(_ slides: [DeckSlide]) -> [[Int]] {
    slides.map { $0.unitIDs.map(\.verse) }
}

/// Counts its measurements (verse boxes of 2 lines of 10 characters).
private final class CountingMeasurer: Measurer, @unchecked Sendable {
    private let lock = NSLock()
    private var calls = 0
    var count: Int { lock.withLock { calls } }

    func measure(_ text: BoxText, in box: Box) throws(StylerError) -> Fit {
        lock.withLock { calls += 1 }
        return try measurer().measure(text, in: box)
    }
}

/// The measurements a plan makes.
private func measurements(_ passage: Passage, mode: SplitMode) throws -> Int {
    let counting = CountingMeasurer()
    _ = try plan(passage, mode: mode, measurer: counting)
    return counting.count
}

struct OneLineModeTests {
    @Test func theModeIsTheThirdCase() throws {
        #expect(SplitMode(rawValue: "joinOneLiners") == .joinOneLiners)
        let encoded = try JSONEncoder().encode(SplitMode.joinOneLiners)
        #expect(String(decoding: encoded, as: UTF8.self) == #""joinOneLiners""#)
    }

    @Test func eachModeSaysItselfInAFewWords() {
        #expect(SplitMode.allCases.map(\.sentence)
                == ["one verse per slide", "as many verses as fit", "one-line verses together",
                    "slides filled, verses run on"])
    }

    // MARK: - The rule

    @Test func oneLineUnitsJoinWhileTheSlideFits() throws {
        // Each verse is 5 (one line). 5+1+5+1+5 = 17 fits; with verse 4, 23 doesn't: verse 4 fails
        // only the fit, so it starts a slide that verse 5 joins.
        let slides = try plan(passage(lengths: [4, 4, 4, 4, 4]))
        #expect(runs(slides) == [[1, 2, 3], [4, 5]])
        #expect(slides.allSatisfy { $0.issues.isEmpty })
    }

    @Test func aLongerVerseStandsAloneFromBothSides() throws {
        // Verse 2 is 13: two lines. Nothing joins it, and it joins nothing.
        let passage = try passage(lengths: [4, 12, 4, 4])
        #expect(runs(try plan(passage)) == [[1], [2], [3, 4]])
        // `joinIfFits` would put it with verse 1 (5+1+13 = 19 fits).
        #expect(runs(try plan(passage, mode: .joinIfFits)) == [[1, 2], [3, 4]])
    }

    @Test func thePlanningDocsExample() throws {
        // docs/system/planning.md, "One-line verses".
        let passage = try passage(["aaaa", "bbbb", "cccc dddd ee", "ffff", "gggg", "hhhh", "iiii"])
        #expect(runs(try plan(passage)) == [[1, 2], [3], [4, 5, 6], [7]])
        #expect(runs(try plan(passage, mode: .joinIfFits)) == [[1, 2], [3, 4], [5, 6, 7]])
    }

    @Test func aLastVerseThatIsLongerStandsAlone() throws {
        #expect(runs(try plan(passage(lengths: [4, 4, 12]))) == [[1, 2], [3]])
    }

    // MARK: - Languages

    @Test func oneLineInLanguageOneButTwoInLanguageTwoIsNotAOneLineUnit() throws {
        let passage = try passage([x(4), x(4), x(4)], second: [x(4), x(12), x(4)])
        #expect(runs(try plan(passage)) == [[1], [2], [3]])
        // `joinIfFits` joins verse 2 (language 2: 5+1+13 = 19 fits).
        #expect(runs(try plan(passage, mode: .joinIfFits)) == [[1, 2], [3]])
    }

    @Test func aLanguageWithoutTheVerseDoesNotCountAgainstIt() throws {
        // Language 2 has no verse 2, and no verse 1 in the second passage.
        let slides = try plan(passage([x(4), x(4), x(4)], second: [x(4), nil, x(4)]))
        #expect(runs(slides) == [[1, 2, 3]])
        #expect(slides[0].issues == [SlideIssue(kind: .noCounterpart, boxID: "v2")])
        #expect(runs(try plan(passage([x(4), x(4)], second: [nil, x(4)]))) == [[1, 2]])
    }

    // MARK: - Measured as the slide shows it

    @Test func verseNumbersCountWhenTheyAreOn() throws {
        // A 10-letter verse is one line without its number and two with it.
        let passage = try passage(lengths: [10, 3, 3])
        #expect(runs(try plan(passage)) == [[1], [2, 3]])
        #expect(runs(try plan(passage, showVerseNumbers: false)) == [[1, 2, 3]])
    }

    @Test func aPsalmsTitleIsMeasuredWithoutANumber() throws {
        // A 10-letter title: one line, since a title has no number; with one it would be two.
        let slides = try plan(passage([x(3)], from: 0, title: x(10)))
        #expect(runs(slides) == [[0, 1]])
    }

    @Test func aUnitOfTwoVersesOnOneSideIsMeasuredTogether() throws {
        // Unit 1 holds verses 1 and 2 in language 1 (as a mapped numbering can give).
        func merged(_ lengths: [Int]) throws -> Passage {
            var passage = try passage(lengths: lengths)
            passage.units[0].verses[0] += passage.units[1].verses[0]
            passage.units.remove(at: 1)
            return passage
        }
        // 5 and 5, each one line, are 11 together: two lines, so verse 3 doesn't join.
        #expect(runs(try plan(merged([4, 4, 4, 4]))) == [[1], [3, 4]])
        // 3 and 3 are 7 together: one line, so verses 3 and 4 join (7+1+5+1+5 = 19).
        #expect(runs(try plan(merged([2, 2, 4, 4]))) == [[1, 3, 4]])
    }

    // MARK: - Overrides and cut verses

    @Test func joinPreviousJoinsALongerVerseWhateverTheLinesSay() throws {
        // Verse 2 is forced onto verse 1's slide; verse 3 then doesn't join a slide with a longer verse.
        let slides = try plan(passage(lengths: [4, 12, 4]), overrides: [id(2): .joinPrevious])
        #expect(runs(slides) == [[1, 2], [3]])
    }

    @Test func joinPreviousStillOverflowsAndIsFlagged() throws {
        let slides = try plan(passage(lengths: [4, 12, 4]), overrides: [id(2): .joinPrevious, id(3): .joinPrevious])
        #expect(runs(slides) == [[1, 2, 3]])
        #expect(slides[0].issues == [SlideIssue(kind: .overflow, boxID: "v1")])
    }

    @Test func newSlideAndAloneBreakAsInTheOtherModes() throws {
        let passage = try passage(lengths: [4, 4, 4, 4])
        #expect(runs(try plan(passage, overrides: [id(3): .newSlide])) == [[1, 2], [3, 4]])
        #expect(runs(try plan(passage, overrides: [id(2): .alone])) == [[1], [2], [3, 4]])
    }

    @Test func nothingJoinsTheLastPartOfACutVerse() throws {
        // Verse 1 (30 with its number) is cut: `1aaaa bbbb cccc dddd` (20), `eeee ffff` (9).
        let passage = try passage(["aaaa bbbb cccc dddd eeee ffff", "gg", "hh"])
        let slides = try plan(passage)
        #expect(runs(slides) == [[1], [1], [2, 3]])
        #expect(slides[1].issues == [SlideIssue(kind: .split, boxID: "v1")])
        // `joinIfFits` joins verses 2 and 3 to the last part.
        #expect(runs(try plan(passage, mode: .joinIfFits)) == [[1], [1, 2, 3]])
    }

    @Test func joinPreviousJoinsTheLastPartOfACutVerse() throws {
        // A forced join on top of the mode; verse 3 then doesn't join a slide that holds a part.
        let slides = try plan(passage(["aaaa bbbb cccc dddd eeee ffff", "gg", "hh"]), overrides: [id(2): .joinPrevious])
        #expect(runs(slides) == [[1], [1, 2], [3]])
    }

    // MARK: - Reference modes

    @Test func theReferenceBoxStillStopsAJoinInModeSlide() throws {
        // An 8-character reference box: `Пр 9:8-9` fits, `Пр 9:8-10` doesn't.
        let passage = try passage(Array(repeating: x(3), count: 10), from: 8)
        #expect(runs(try plan(passage, measurer: measurer(reference: (8, 1)))) == [[8, 9], [10]])
        #expect(runs(try plan(passage, referenceMode: .passage, measurer: measurer(reference: (8, 1)))) == [[8, 9, 10]])
    }

    @Test func modeLastPutsTheReferenceOnTheLastSlide() throws {
        let slides = try plan(passage(lengths: [4, 12, 4]), referenceMode: .last)
        #expect(slides.map { $0.boxes["r1"]?.text } == [.empty, .empty, BoxText(plain: "Пр 9:1-3")])
    }

    // MARK: - The measurements

    @Test func theOtherModesMakeNoExtraMeasurement() throws {
        // One slide built and measured (2 boxes) per slide and per candidate: verse 1, verses
        // 1-2, verses 1-3.
        #expect(try measurements(passage(lengths: [3, 3, 3]), mode: .joinIfFits) == 6)
        #expect(try measurements(passage(lengths: [3, 3, 3]), mode: .onePerVerse) == 6)
    }

    @Test func thisModeMeasuresEachUnitAloneOncePerLanguage() throws {
        // Same slides as `joinIfFits`, plus one measurement per unit.
        let short = try passage(lengths: [3, 3, 3])
        #expect(try measurements(short, mode: .joinOneLiners) == measurements(short, mode: .joinIfFits) + 3)
        // No longer verse makes a candidate: the same slides as `onePerVerse`, plus one per unit.
        let long = try passage(lengths: [12, 12, 12])
        #expect(try measurements(long, mode: .joinOneLiners) == measurements(long, mode: .onePerVerse) + 3)
        // Per language that has a verse for the unit: 3 in language 1, 2 in language 2.
        let two = try passage([x(3), x(3), x(3)], second: [x(3), nil, x(3)])
        #expect(try measurements(two, mode: .joinOneLiners) == measurements(two, mode: .joinIfFits) + 5)
    }
}
