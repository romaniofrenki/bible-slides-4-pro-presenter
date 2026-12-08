import CoreGraphics
import Foundation
import SlidesCore
import TestSupport
import Testing

// Made-up words only. The mode `fillSlides` (SPL-8): a unit that doesn't join the open slide whole
// gets a head on it, up to the last word that fits, and a rest planned as SPL-5 plans a unit on an
// empty slide. Verse boxes hold 2 lines of 10 characters (the fake measurer: a segment counts its
// letters and its number's digits, and one space joins words and segments), 20 in all.

private typealias Segment = BoxText.Segment
private typealias Part = BoxText.Segment.Part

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

/// Plans in `fillSlides` unless another mode is given, and checks that the slides hold every unit
/// in order: once, or a cut unit on consecutive slides that hold its parts (`unitsInOrder`).
private func plan(_ passage: Passage, mode: SplitMode = .fillSlides, overrides: [VerseUnitID: BreakDecision] = [:],
                  referenceMode: ReferenceMode = .slide, showVerseNumbers: Bool = true,
                  measurer: any Measurer = measurer()) throws -> [DeckSlide] {
    let input = SlidePlanInput(mode: mode, overrides: overrides, referenceMode: referenceMode,
                               showVerseNumbers: showVerseNumbers)
    let slides = try SlidePlanner.plan(passage, input: input, boxes: boxes, measurer: measurer)
    #expect(unitsInOrder(slides) == passage.units.map(\.id), "units lost, repeated or out of order")
    return slides
}

/// Each slide's verse box, as text per segment.
private func texts(_ slides: [DeckSlide], box: String = "v1") -> [[String]] {
    slides.map { $0.boxes[box]?.text.segments.map(\.text) ?? [] }
}

private func references(_ slides: [DeckSlide], box: String = "r1") -> [BoxText?] {
    slides.map { $0.boxes[box]?.text }
}

private let split1 = SlideIssue(kind: .split, boxID: "v1")
private let split2 = SlideIssue(kind: .split, boxID: "v2")
private let overflow1 = SlideIssue(kind: .overflow, boxID: "v1")


/// `count` words of one letter: `x x x`.
private func run(_ count: Int, _ letter: String) -> String {
    Array(repeating: letter, count: count).joined(separator: " ")
}

/// `¹a b c d e` 10, `²f g h i j k l m n` 18, `³o p q` 6. Verse 2's head is `f g h i` (19; with
/// `j`, 21), its rest `j k l m n` (9), and verse 3 joins the rest (16).
private let example = ["a b c d e", "f g h i j k l m n", "o p q"]

/// The design's first example (2-word head, before the minimum of 3): `¹aaa bbb` 8, `²ccc ddd eee fff` 16, `³hhh iii jjj` 12.
private let designExample = ["aaa bbb", "ccc ddd eee fff", "hhh iii jjj"]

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

struct FillModeTests {
    @Test func theModeIsTheFourthCase() throws {
        #expect(SplitMode(rawValue: "fillSlides") == .fillSlides)
        let encoded = try JSONEncoder().encode(SplitMode.fillSlides)
        #expect(String(decoding: encoded, as: UTF8.self) == #""fillSlides""#)
        #expect(SplitMode.fillSlides.sentence == "slides filled, verses run on")
    }

    // MARK: - The head and the rest, one language

    // The design's one-language example.
    @Test func aHeadFillsTheSlideAndItsRestOpensTheNext() throws {
        let passage = try passage(example)
        let ids = passage.units.map(\.id)
        let slides = try plan(passage)
        #expect(slides.map { $0.boxes["v1"]?.text } == [
            BoxText([Segment(text: "a b c d e", verseNumber: 1, unitID: ids[0]),
                     Segment(text: "f g h i", verseNumber: 2, unitID: ids[1], part: Part(index: 1, count: 2))]),
            BoxText([Segment(text: "j k l m n", unitID: ids[1], part: Part(index: 2, count: 2)),
                     Segment(text: "o p q", verseNumber: 3, unitID: ids[2])]),
        ])
        #expect(slides.map(\.label) == ["Пр 9:1-2", "Пр 9:2-3"])
        #expect(slides.map(\.unitIDs) == [[ids[0], ids[1]], [ids[1], ids[2]]])
        #expect(slides.map(\.issues) == [[split1], [split1]])
        #expect(slides.allSatisfy { $0.boxes["v1"]?.fit?.fits == true })
        // As many as fit: three slides.
        #expect(texts(try plan(passage, mode: .joinIfFits)) == [["a b c d e"], ["f g h i j k l m n"], ["o p q"]])
    }

    @Test func aHeadOfTwoWordsMeansNothingIsCut() throws {
        // Verse 2's head would be `ccc ddd` (2 words, under the minimum of 3): it starts the next
        // slide whole, as with as many as fit.
        let passage = try passage(designExample)
        let slides = try plan(passage)
        #expect(texts(slides) == [["aaa bbb"], ["ccc ddd eee fff"], ["hhh iii jjj"]])
        #expect(slides == (try plan(passage, mode: .joinIfFits)))
    }

    @Test func aUnitThatFitsWholeJoinsWhole() throws {
        // `¹aaa ²bbb ³ccc` 14: nothing to cut.
        let slides = try plan(passage(["aaa", "bbb", "ccc"]))
        #expect(texts(slides) == [["aaa", "bbb", "ccc"]])
        #expect(slides[0].issues.isEmpty)
    }

    @Test func noHeadWhenNotEvenTheFirstWordFits() throws {
        // `¹aaaaaaaa bbbbbbbb` 18; with `²c`, 21: verse 2 starts the next slide whole.
        let passage = try passage(["aaaaaaaa bbbbbbbb", "c d e f g h"])
        let slides = try plan(passage)
        #expect(texts(slides) == [["aaaaaaaa bbbbbbbb"], ["c d e f g h"]])
        #expect(slides == (try plan(passage, mode: .joinIfFits)))
    }

    @Test func noHeadWhenFewerThanThreeWordsFit() throws {
        // `¹aaaaaaa bbbbbbb` 16: `²c` (19) fits, `d` doesn't: a head of one word.
        let passage = try passage(["aaaaaaa bbbbbbb", "c d e f g h i"])
        #expect(texts(try plan(passage)) == [["aaaaaaa bbbbbbb"], ["c d e f g h i"]])
    }

    @Test func aRestUnderThreeWordsMovesTheCutEarlier() throws {
        // On slide 2, `³o p q r s` (20 with the rest) would leave `t u`: the head gives up `s`.
        let slides = try plan(passage(["a b c d e", "f g h i j k l m n", "o p q r s t u"]))
        #expect(texts(slides) == [["a b c d e", "f g h i"], ["j k l m n", "o p q r"], ["s t u"]])
    }

    @Test func noCutWhenTheRestCanOnlyReachThreeWordsByAHeadUnderThree() throws {
        // Verse 2 has 5 words: a head of 4 leaves 1, a head of 3 leaves 2.
        let passage = try passage(["a b c d e", "f g h i j"])
        #expect(texts(try plan(passage)) == [["a b c d e"], ["f g h i j"]])
    }

    @Test func aSlideCanBeginWithARestAndEndWithAHead() throws {
        // Slide 2: the rest `j k l m n` (9), then verse 3's head `³o p q r s` (20), its rest `t u v`.
        let passage = try passage(["a b c d e", "f g h i j k l m n", "o p q r s t u v"])
        let ids = passage.units.map(\.id)
        let slides = try plan(passage)
        #expect(texts(slides) == [["a b c d e", "f g h i"], ["j k l m n", "o p q r s"], ["t u v"]])
        #expect(slides[1].boxes["v1"]?.text == BoxText([
            Segment(text: "j k l m n", unitID: ids[1], part: Part(index: 2, count: 2)),
            Segment(text: "o p q r s", verseNumber: 3, unitID: ids[2], part: Part(index: 1, count: 2)),
        ]))
        #expect(slides[2].boxes["v1"]?.text == BoxText([Segment(text: "t u v", unitID: ids[2], part: Part(index: 2, count: 2))]))
        #expect(slides.map(\.label) == ["Пр 9:1-2", "Пр 9:2-3", "Пр 9:3"])
        #expect(slides.map(\.issues) == [[split1], [split1], [split1]])
    }

    @Test func aRestTooLongForAnEmptyBoxIsCutAsSPL5Cuts() throws {
        // Head 4 words (19); the rest of 14 words (27) is cut greedily: 10 (19) and 4, the last part
        // open: `³x y z` joins it (14). One unit, a head and two parts.
        let passage = try passage(["a b c d e", run(18, "f"), "x y z"])
        let ids = passage.units.map(\.id)
        let slides = try plan(passage)
        #expect(texts(slides) == [["a b c d e", run(4, "f")], [run(10, "f")], [run(4, "f"), "x y z"]])
        #expect(slides.map { $0.boxes["v1"]?.text.segments.compactMap(\.part) } == [
            [Part(index: 1, count: 3)], [Part(index: 2, count: 3)], [Part(index: 3, count: 3)],
        ])
        #expect(slides.map(\.unitIDs) == [[ids[0], ids[1]], [ids[1]], [ids[1], ids[2]]])
        #expect(slides.map(\.label) == ["Пр 9:1-2", "Пр 9:2", "Пр 9:2-3"])
        #expect(slides.map(\.issues) == [[split1], [split1], [split1]])
    }

    @Test func aWordTooWideInTheRestStaysWholeAndIsFlagged() throws {
        let wide = String(repeating: "w", count: 25)
        let slides = try plan(passage(["a b c d e", "f g h i \(wide) j k"]))
        #expect(texts(slides) == [["a b c d e", "f g h i"], [wide], ["j k"]])
        #expect(slides.map(\.issues) == [[split1], [overflow1, split1], [split1]])
    }

    @Test func aUnitTooLongForAnEmptyBoxOnAnEmptySlideIsCutAsInTheOtherModes() throws {
        // SPL-5 on an empty slide is the same in every mode, parts of one word or two included.
        let passage = try passage(["aaa bbb ccc ddd eee fff ggg"])
        #expect(try plan(passage) == plan(passage, mode: .joinIfFits))
        #expect(texts(try plan(passage)).last == ["fff ggg"])
    }

    @Test func withoutNumbersTheHeadHasNone() throws {
        // `a b c d e` 9; `f g h i j` (19 with the slide) fits, `k` doesn't.
        let passage = try passage(example)
        let slides = try plan(passage, showVerseNumbers: false)
        #expect(texts(slides) == [["a b c d e", "f g h i j"], ["k l m n", "o p q"]])
        #expect(slides.allSatisfy { $0.boxes["v1"]?.text.segments.allSatisfy { $0.verseNumber == nil } == true })
    }

    // MARK: - Two languages

    // The design's two-language example.
    @Test func language1Decides() throws {
        // Language 1's head is 4 of verse 2's 9 words; language 2 could take 5 of 9, so language 1
        // decides and language 2 takes 4: `¹aa ²bb cc dd ee` (16).
        let passage = try passage(example, second: ["aa", "bb cc dd ee ff gg hh ii jj", "kk"])
        let slides = try plan(passage)
        #expect(texts(slides) == [["a b c d e", "f g h i"], ["j k l m n", "o p q"]])
        #expect(texts(slides, box: "v2") == [["aa", "bb cc dd ee"], ["ff gg hh ii jj", "kk"]])
        #expect(slides.map { $0.boxes["v2"]?.text.segments.map(\.part) }
                == [[nil, Part(index: 1, count: 2)], [Part(index: 2, count: 2), nil]])
        #expect(slides.map(\.issues) == [[split1, split2], [split1, split2]])
        #expect(references(slides, box: "r2") == [BoxText(plain: "Pr 9:1-2"), BoxText(plain: "Pr 9:2-3")])
    }

    @Test func language2CanDecide() throws {
        let slides = try plan(passage(["aa", "bb cc dd ee ff gg hh ii jj", "kk"], second: example))
        #expect(texts(slides) == [["aa", "bb cc dd ee"], ["ff gg hh ii jj", "kk"]])
        #expect(texts(slides, box: "v2") == [["a b c d e", "f g h i"], ["j k l m n", "o p q"]])
    }

    @Test func aHeadOfTwoWordsInTwoLanguagesMeansNothingIsCut() throws {
        let passage = try passage(designExample, second: ["aa", "bb cc dd ee ff gg hh ii", "jj"])
        #expect(try plan(passage) == plan(passage, mode: .joinIfFits))
    }

    @Test func aShareUnderThreeWordsInTheOtherLanguageMeansNoHead() throws {
        // Language 1 decides with 4 of 9; 4/9 of language 2's 6 words is 2: verse 2 starts the next
        // slide whole in both.
        let slides = try plan(passage(example, second: ["aa", "bb cc dd ee ff gg", "hh ii jj"]))
        #expect(texts(slides) == [["a b c d e"], ["f g h i j k l m n"], ["o p q"]])
        #expect(texts(slides, box: "v2") == [["aa"], ["bb cc dd ee ff gg"], ["hh ii jj"]])
    }

    @Test func aRestUnderThreeWordsMovesTheCutEarlierByTheSameShare() throws {
        // Language 1 decides with 4 of 6, which leaves 2: it takes 3 of 6, and language 2 the same
        // half of its 11 words, rounded down: 5.
        let slides = try plan(passage(["a b c d e", "f g h i j k", "x y z"], second: ["a", run(11, "d"), "x y z"]))
        #expect(texts(slides) == [["a b c d e", "f g h"], ["i j k", "x y z"]])
        #expect(texts(slides, box: "v2") == [["a", run(5, "d")], [run(6, "d"), "x y z"]])
    }

    @Test func aLanguageWithoutTheVerseNeverDecidesAndHasEmptySegments() throws {
        let passage = try passage(example, second: ["aa", nil, "kk"])
        let ids = passage.units.map(\.id)
        let slides = try plan(passage)
        #expect(texts(slides) == [["a b c d e", "f g h i"], ["j k l m n", "o p q"]])
        #expect(slides.map { $0.boxes["v2"]?.text } == [
            BoxText([Segment(text: "aa", verseNumber: 1, unitID: ids[0]), Segment(text: "", unitID: ids[1])]),
            BoxText([Segment(text: "", unitID: ids[1]), Segment(text: "kk", verseNumber: 3, unitID: ids[2])]),
        ])
        let noCounterpart2 = SlideIssue(kind: .noCounterpart, boxID: "v2")
        #expect(slides.map(\.issues) == [[split1, noCounterpart2], [split1, noCounterpart2]])
    }

    @Test func aVerseOfFewerThanSixWordsInSomeLanguageIsNotCut() throws {
        // Language 2's verse 2 is one word: no head of 3 and rest of 3 there.
        let slides = try plan(passage(example, second: ["aa", "bb", "kk"]))
        #expect(texts(slides) == [["a b c d e"], ["f g h i j k l m n"], ["o p q"]])
    }

    @Test func aRestTooLongIsCutEvenlyInTheOtherLanguage() throws {
        // Language 1 decides (8 of 22) and its rest of 14 needs 2 parts; language 2 takes 4 of 12,
        // and its rest of 8 (15) is cut evenly into 4 and 4.
        let passage = try passage(["a", run(22, "b"), "c c c"], second: ["a", run(12, "d"), "e e e"])
        let slides = try plan(passage)
        #expect(texts(slides) == [["a", run(8, "b")], [run(10, "b")], [run(4, "b"), "c c c"]])
        #expect(texts(slides, box: "v2") == [["a", run(4, "d")], [run(4, "d")], [run(4, "d"), "e e e"]])
        #expect(slides.map { $0.boxes["v2"]?.text.segments.compactMap(\.part) } == [
            [Part(index: 1, count: 3)], [Part(index: 2, count: 3)], [Part(index: 3, count: 3)],
        ])
        #expect(slides.map(\.issues) == Array(repeating: [split1, split2], count: 3))
    }

    @Test func aRestThatCantBeCutEvenlyKeepsItsOwnCutsAndEndsEmpty() throws {
        // Language 1 decides (8 of 31); its rest of 23 needs 3 parts. Language 2 takes 3 of 12; its
        // rest `y x17 y y y y y y y` needs 2 own parts, and 3 even ones (3 words each) don't fit:
        // its own cuts, then an empty part, which verse 3 follows.
        let x17 = String(repeating: "x", count: 17)
        let passage = try passage(["a", run(31, "b"), "c c c"], second: ["a", "d d d y \(x17) \(run(7, "y"))", "e e e"])
        let slides = try plan(passage)
        #expect(texts(slides) == [["a", run(8, "b")], [run(10, "b")], [run(10, "b")], [run(3, "b"), "c c c"]])
        #expect(texts(slides, box: "v2") == [["a", "d d d"], ["y \(x17)"], [run(7, "y")], ["", "e e e"]])
        #expect(slides.map(\.issues) == Array(repeating: [split1, split2], count: 3) + [[split1]])
    }

    @Test func noHeadWhenSomeLanguageWithTheVerseCantFitItsFirstWord() throws {
        // Language 2's slide is full (`¹aaaaaaaa bbbbbbbb` 18; with `²cc` 22): no head in either.
        let passage = try passage(example, second: ["aaaaaaaa bbbbbbbb", "cc dd ee ff gg hh", "ii jj kk"])
        let slides = try plan(passage)
        #expect(texts(slides) == [["a b c d e"], ["f g h i j k l m n"], ["o p q"]])
        #expect(texts(slides, box: "v2") == [["aaaaaaaa bbbbbbbb"], ["cc dd ee ff gg hh"], ["ii jj kk"]])
    }

    // MARK: - References

    @Test func theReferenceNamesEveryUnitTheSlideHoldsAPartOf() throws {
        let passage = try passage(example)
        #expect(references(try plan(passage)) == [BoxText(plain: "Пр 9:1-2"), BoxText(plain: "Пр 9:2-3")])
        #expect(references(try plan(passage, referenceMode: .passage)) == Array(repeating: BoxText(plain: "Пр 9:1-3"), count: 2))
        #expect(references(try plan(passage, referenceMode: .last)) == [.empty, BoxText(plain: "Пр 9:1-3")])
        #expect(references(try plan(passage, referenceMode: .none)) == [.empty, .empty])
    }

    @Test func inModeLastAHeadOfTheLastUnitIsNotTheLastSlide() throws {
        let slides = try plan(passage(["a b c d e", "f g h i j k l m n"]), referenceMode: .last)
        #expect(texts(slides) == [["a b c d e", "f g h i"], ["j k l m n"]])
        #expect(references(slides) == [.empty, BoxText(plain: "Пр 9:1-2")])
    }

    @Test func noHeadWhenTheReferenceBoxWouldStopFittingInModeSlide() throws {
        // The reference box holds 6 characters: `Пр 9:1` fits, `Пр 9:1-2` doesn't.
        let passage = try passage(example)
        let tight = measurer(reference: (6, 1))
        let slides = try plan(passage, measurer: tight)
        #expect(texts(slides) == [["a b c d e"], ["f g h i j k l m n"], ["o p q"]])
        // In mode `passage` the reference doesn't depend on the slide's units: the head is there.
        let byPassage = try plan(passage, referenceMode: .passage, measurer: tight)
        #expect(texts(byPassage) == [["a b c d e", "f g h i"], ["j k l m n", "o p q"]])
    }

    // MARK: - Breaks by hand

    /// Verse 2 (`²f g h i j k l m` 16) would be filled: head `f g h i`, rest `j k l m`.
    private let fillable = ["a b c d e", "f g h i j k l m", "o"]

    @Test func newSlideOnAUnitThatWouldBeFilledStartsTheNextSlideWhole() throws {
        // The slide before isn't filled with its head; `³o` joins verse 2 (19).
        let passage = try passage(fillable)
        #expect(texts(try plan(passage)) == [["a b c d e", "f g h i"], ["j k l m", "o"]])
        let slides = try plan(passage, overrides: [passage.units[1].id: .newSlide])
        #expect(texts(slides) == [["a b c d e"], ["f g h i j k l m", "o"]])
        #expect(slides.allSatisfy { $0.issues.isEmpty })
    }

    @Test func aloneOnAUnitLeavesItsSlideUnfilled() throws {
        let passage = try passage(fillable)
        let slides = try plan(passage, overrides: [passage.units[1].id: .alone])
        #expect(texts(slides) == [["a b c d e"], ["f g h i j k l m"], ["o"]])
        // On the first unit: nothing fills its slide, the next unit starts fresh.
        let first = try plan(passage, overrides: [passage.units[0].id: .alone])
        #expect(texts(first) == [["a b c d e"], ["f g h i j k l m", "o"]])
    }

    @Test func aloneOnAUnitTooLongForItsOwnSlideStillCutsIt() throws {
        // `²ccc ddd eee fff ggg` 20, `hhh iii` 7; nothing joins its last part.
        let passage = try passage(["aaa", "ccc ddd eee fff ggg hhh iii", "jj"])
        let slides = try plan(passage, overrides: [passage.units[1].id: .alone])
        #expect(texts(slides) == [["aaa"], ["ccc ddd eee fff ggg"], ["hhh iii"], ["jj"]])
    }

    @Test func joinPreviousOnAUnitThatOverflowsWholeJoinsItAndFlagsIt() throws {
        // 29 on slide 1; verse 3 has no room for a head there.
        let passage = try passage(example)
        let slides = try plan(passage, overrides: [passage.units[1].id: .joinPrevious])
        #expect(texts(slides) == [["a b c d e", "f g h i j k l m n"], ["o p q"]])
        #expect(slides.map(\.issues) == [[overflow1], []])
    }

    @Test func joinPreviousOnAUnitTooLongForItsOwnSlideChangesNothing() throws {
        // The mode plans it: its head on the slide.
        let passage = try passage(["a b c d e", run(18, "f"), "x y z"])
        let slides = try plan(passage, overrides: [passage.units[1].id: .joinPrevious])
        #expect(slides == (try plan(passage)))
        #expect(texts(slides)[0] == ["a b c d e", run(4, "f")])
    }

    @Test func overridesOnTheUnitAfterAHead() throws {
        // Without overrides: `a b c d e f g h i` | `j k l m n o p q r s` | `t u v`.
        let passage = try passage(["a b c d e", "f g h i j k l m n", "o p q r s t u v"])
        let third = passage.units[2].id
        #expect(texts(try plan(passage, overrides: [third: .newSlide]))
                == [["a b c d e", "f g h i"], ["j k l m n"], ["o p q r s t u v"]])
        #expect(texts(try plan(passage, overrides: [third: .alone]))
                == [["a b c d e", "f g h i"], ["j k l m n"], ["o p q r s t u v"]])
        // Joined whole to the rest's slide (26), flagged.
        let joined = try plan(passage, overrides: [third: .joinPrevious])
        #expect(texts(joined) == [["a b c d e", "f g h i"], ["j k l m n", "o p q r s t u v"]])
        #expect(joined.map(\.issues) == [[split1], [overflow1, split1]])
    }

    @Test func aDecisionChangesSomethingOnlyWhereTheFillWouldHaveCut() throws {
        // The app dims a decision whose entry, planned without it, holds the same units per slide.
        let filled = try passage(example)
        let cut = filled.units[1].id
        let byHand = try plan(filled, overrides: [cut: .newSlide]), byMode = try plan(filled)
        #expect(byHand.map(\.unitIDs) != byMode.map(\.unitIDs))
        let unfilled = try passage(["aaaaaaaa bbbbbbbb", "cc dd"])
        let idle = try plan(unfilled, overrides: [unfilled.units[1].id: .newSlide])
        #expect(idle == (try plan(unfilled)))
    }

    // MARK: - Measurements

    @Test func theOtherModesMakeNoExtraMeasurement() throws {
        // One slide built and measured (2 boxes) per slide and per candidate, as before the mode.
        func measurements(_ mode: SplitMode) throws -> Int {
            let counting = CountingMeasurer()
            _ = try plan(passage(["aaa", "bbb", "ccc"]), mode: mode, measurer: counting)
            return counting.count
        }
        #expect(try measurements(.joinIfFits) == 6)
        #expect(try measurements(.onePerVerse) == 6)
        #expect(try measurements(.fillSlides) == 6)
    }
}
