import CoreGraphics
import Foundation
import SlidesCore
import TestSupport
import Testing

// Made-up words only. Reference modes `last` and `none` (OUT-9). The fake measurer's height is
// its line count, so the boxes' frames are in lines; the y axis grows downwards, as on
// ProPresenter's canvas: "up" is a smaller y.

private let numbering = Numbering(scheme: "rsc", corrections: [])

/// A made-up translation of Proverbs 9 (book `name`): `verses[v - 1]` at verse v, nil for none.
private func translation(_ id: String, name: String, _ verses: [String?]) -> TranslationData {
    TranslationData(
        info: TranslationInfo(id: id, name: id, shortName: id, language: "ru", numbering: numbering),
        books: [.init(code: "PRO", name: name, chapters: Array(repeating: [nil], count: 8) + [[nil] + verses])])
}

/// Proverbs 9:1-n in language 1 (`Пр`) and, with `second`, language 2 (`Pr`), same numbering.
private func passage(_ first: [String?], second: [String?]? = nil) throws -> Passage {
    let one = translation("one", name: "Пр", first)
    let sources = [one] + (second.map { [translation("two", name: "Pr", $0)] } ?? [])
    return try PassageBuilder.passage(for: .verses(Book(code: "PRO")!, 9, 1, first.count), typedIn: one, from: sources)
}

private func box(_ name: String, _ frame: CGRect) -> Box {
    Box(id: name, name: name, frame: frame, style: BoxStyle(fontName: "Fake", fontSize: 10))
}

/// Each language's verse box, `lines` lines high, and its reference box right below it.
private func boxes(lines: Double) -> [Slot: Box] {
    [Slot(role: .verse, language: .first): box("v1", CGRect(x: 5, y: 1, width: 100, height: lines)),
     Slot(role: .reference, language: .first): box("r1", CGRect(x: 5, y: 1 + lines, width: 100, height: 1)),
     Slot(role: .verse, language: .second): box("v2", CGRect(x: 5, y: 20, width: 100, height: lines)),
     Slot(role: .reference, language: .second): box("r2", CGRect(x: 5, y: 20 + lines, width: 100, height: 1))]
}

/// Verse boxes of `lines` lines of 10 characters; reference boxes of `reference` (anything, by default).
private func plan(_ passage: Passage, _ mode: ReferenceMode, split: SplitMode = .joinIfFits,
                  overrides: [VerseUnitID: BreakDecision] = [:], lines: Int = 1,
                  reference: FakeMeasurer.Limits = (100, 1)) throws -> [DeckSlide] {
    let measurer = FakeMeasurer(charactersPerLine: 10, linesPerBox: lines, perBoxName: ["r1": reference, "r2": reference])
    let input = SlidePlanInput(mode: split, overrides: overrides, referenceMode: mode)
    let slides = try SlidePlanner.plan(passage, input: input,
                                       boxes: boxes(lines: Double(lines)), measurer: measurer)
    #expect(unitsInOrder(slides) == passage.units.map(\.id), "units lost, repeated or out of order")
    return slides
}

/// Each slide's text in box `id`.
private func references(_ slides: [DeckSlide], _ id: String = "r1") -> [BoxText?] {
    slides.map { $0.boxes[id]?.text }
}

private func frames(_ slides: [DeckSlide], _ id: String = "r1") -> [CGRect?] {
    slides.map { $0.boxes[id]?.frame }
}

/// The verse numbers on each slide.
private func runs(_ slides: [DeckSlide]) -> [[Int]] {
    slides.map { $0.unitIDs.map(\.verse) }
}

/// `1aaa bbb` 8, `ccc ddd` 7, `eee` 3: three parts in a verse box of 10 characters.
private let long = "aaa bbb ccc ddd eee"

private let modes: [ReferenceMode] = [.last, .none]

struct ReferenceModeTests {
    // MARK: - The values

    @Test func rawValuesAreLastAndNone() throws {
        #expect(ReferenceMode(rawValue: "last") == .last)
        #expect(ReferenceMode(rawValue: "none") == ReferenceMode.none)
        let encoded = try JSONEncoder().encode([ReferenceMode.last, ReferenceMode.none])
        #expect(String(decoding: encoded, as: UTF8.self) == #"["last","none"]"#)
        #expect(try JSONDecoder().decode([ReferenceMode].self, from: encoded) == [.last, ReferenceMode.none])
    }

    // MARK: - last

    @Test func lastPutsTheWholePassagesReferenceOnTheLastSlideOnly() throws {
        let slides = try plan(passage(["aa", "bb", "cc"]), .last, split: .onePerVerse)
        #expect(references(slides) == [.empty, .empty, BoxText(plain: "Пр 9:1-3")])
    }

    @Test func lastOnACutLastUnitGoesOnItsLastPartOnly() throws {
        let slides = try plan(passage(["aa", long]), .last)
        #expect(runs(slides) == [[1], [2], [2], [2]])
        #expect(references(slides) == [.empty, .empty, .empty, BoxText(plain: "Пр 9:1-2")])
    }

    @Test func lastAfterACutUnitIsTheSlideTheNextVerseJoins() throws {
        // `eee 2ff` (7) is the cut unit's last part with verse 2 joined.
        let slides = try plan(passage([long, "ff"]), .last)
        #expect(runs(slides) == [[1], [1], [1, 2]])
        #expect(references(slides) == [.empty, .empty, BoxText(plain: "Пр 9:1-2")])
    }

    @Test func lastWithTheLastVerseAloneIsOnItsSlideOnly() throws {
        let passage = try passage(["aa", "bb", "cc"])
        let slides = try plan(passage, .last, overrides: [passage.units[2].id: .alone])
        #expect(runs(slides) == [[1, 2], [3]])
        #expect(references(slides) == [.empty, BoxText(plain: "Пр 9:1-3")])
    }

    @Test func lastWithJoinPreviousOntoACutLastVerseIsOnItsLastPartOnly() throws {
        // A forced join of a unit that would be cut alone cuts it instead: its parts start a slide.
        let passage = try passage(["aa", long])
        let slides = try plan(passage, .last, overrides: [passage.units[1].id: .joinPrevious])
        #expect(runs(slides) == [[1], [2], [2], [2]])
        #expect(references(slides) == [.empty, .empty, .empty, BoxText(plain: "Пр 9:1-2")])
    }

    @Test func lastShowsEachLanguagesOwnReferenceAlsoWithoutAVerseOnTheLastSlide() throws {
        // Language 2 has only verse 2, so its whole reference is `Pr 9:2`; the last slide holds
        // none of its verses.
        let slides = try plan(passage(["aa", "bb", "cc"], second: [nil, "dd", nil]), .last, split: .onePerVerse)
        #expect(references(slides, "r1") == [.empty, .empty, BoxText(plain: "Пр 9:1-3")])
        #expect(references(slides, "r2") == [.empty, .empty, BoxText(plain: "Pr 9:2")])
        #expect(slides[2].boxes["v2"]?.fit?.lines == 0)
        // Its box stays where the layout puts it: an empty verse box moves nothing (OUT-18).
        #expect(frames(slides, "r2") == [nil, nil, nil])
    }

    @Test func lastLeavesALanguageWithoutAnyVerseEmpty() throws {
        let slides = try plan(passage(["aa", "bb"], second: [nil, nil]), .last, split: .onePerVerse)
        #expect(references(slides, "r2") == [.empty, .empty])
        #expect(references(slides, "r1") == [.empty, BoxText(plain: "Пр 9:1-2")])
    }

    @Test func lastsReferenceFollowsTheTextAndTheEmptyOnesStay() throws {
        // Verse boxes of 6 lines: one line leaves five empty, so the last slide's reference
        // rises by five; the empty ones on the slides before stay.
        let slides = try plan(passage(["aa", "bb"]), .last, split: .onePerVerse, lines: 6)
        #expect(frames(slides) == [nil, CGRect(x: 5, y: 2, width: 100, height: 1)])
    }

    @Test func lastNeverStopsAJoinAndFlagsTheLastSlideOnly() throws {
        // Every reference text overflows a 3-character box. `1aaa 2bbb` fits 10, `3ccc` doesn't.
        let passage = try passage(["aaa", "bbb", "ccc", "ddd"])
        let slides = try plan(passage, .last, reference: (3, 1))
        #expect(runs(slides) == [[1, 2], [3, 4]])
        #expect(slides.map(\.issues) == [[], [SlideIssue(kind: .overflow, boxID: "r1")]])
        // As mode `passage`, whose reference never depends on the slide's verses either.
        #expect(runs(slides) == runs(try plan(passage, .passage, reference: (3, 1))))
    }

    @Test func lastsReferenceDoesNotStopTheLastVerseJoining() throws {
        // `Пр 9:1-2` overflows its box only on the slide that takes verse 2.
        let slides = try plan(passage(["aa", "bb"]), .last, reference: (3, 1))
        #expect(runs(slides) == [[1, 2]])
        #expect(slides.map(\.issues) == [[SlideIssue(kind: .overflow, boxID: "r1")]])
    }

    @Test func aOneSlidePassageInLastShowsItsReference() throws {
        let slides = try plan(passage(["aa"], second: ["bb"]), .last)
        #expect(references(slides, "r1") == [BoxText(plain: "Пр 9:1")])
        #expect(references(slides, "r2") == [BoxText(plain: "Pr 9:1")])
    }

    // MARK: - none

    @Test func noneLeavesEveryReferenceBoxEmpty() throws {
        let slides = try plan(passage(["aa", "bb", long], second: ["cc", nil, "dd"]), ReferenceMode.none, split: .onePerVerse)
        #expect(slides.count == 5)
        #expect(references(slides, "r1").allSatisfy { $0 == .empty })
        #expect(references(slides, "r2").allSatisfy { $0 == .empty })
    }

    @Test func noneFlagsNoReferenceBoxAndStopsNoJoin() throws {
        // A reference box of 1 character: any reference text would overflow it.
        let passage = try passage(["aaa", "bbb", "ccc", "ddd"], second: ["a", "b", "c", "d"])
        let slides = try plan(passage, ReferenceMode.none, reference: (1, 1))
        #expect(runs(slides) == [[1, 2], [3, 4]])
        #expect(slides.allSatisfy { $0.issues.isEmpty })
    }

    @Test func noneMovesNoReferenceBox() throws {
        // One line in a six-line verse box would move a reference with text by five.
        let slides = try plan(passage(["aa", "bb"], second: ["cc", "dd"]), ReferenceMode.none, split: .onePerVerse, lines: 6)
        #expect(frames(slides, "r1") == [nil, nil])
        #expect(frames(slides, "r2") == [nil, nil])
    }

    // MARK: - Both

    @Test(arguments: modes)
    func labelsAreTheSlidesOwnReference(_ mode: ReferenceMode) throws {
        let passage = try passage(["aa", "bb", long], second: ["cc", "dd", "ee"])
        let slides = try plan(passage, mode, split: .onePerVerse)
        #expect(slides.map(\.label) == (try plan(passage, .slide, split: .onePerVerse)).map(\.label))
        #expect(slides.map(\.label) == ["Пр 9:1", "Пр 9:2", "Пр 9:3", "Пр 9:3", "Пр 9:3"])
    }

    @Test(arguments: modes)
    func anEmptyPassageGivesNoSlides(_ mode: ReferenceMode) throws {
        var empty = try passage(["aa", "bb"])
        empty.units = []
        #expect(try plan(empty, mode).isEmpty)
    }
}
