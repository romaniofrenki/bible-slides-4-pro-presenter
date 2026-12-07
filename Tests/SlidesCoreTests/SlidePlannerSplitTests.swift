import CoreGraphics
import SlidesCore
import TestSupport
import Testing

// Made-up words only. Verse boxes hold 10 characters (one line of 10): a segment counts its
// letters and its number's digits, and one space joins words and segments. Reference boxes hold
// anything.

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

private let measurer = FakeMeasurer(charactersPerLine: 10, linesPerBox: 1, perBoxName: ["r1": (100, 1), "r2": (100, 1)])

/// Plans with the four boxes, and checks that the slides hold every unit in order: once, or a
/// split unit once on each of its consecutive part slides.
private func plan(_ passage: Passage, _ input: SlidePlanInput = SlidePlanInput()) throws -> [DeckSlide] {
    let slides = try SlidePlanner.plan(passage, input: input, boxes: boxes, measurer: measurer)
    var ids = slides.flatMap(\.unitIDs)
    ids = ids.enumerated().filter { $0.offset == 0 || ids[$0.offset - 1] != $0.element }.map(\.element)
    #expect(ids == passage.units.map(\.id), "units lost, repeated apart or out of order")
    return slides
}

/// Each slide's verse box in language 1, as words per segment.
private func texts(_ slides: [DeckSlide], box: String = "v1") -> [[String]] {
    slides.map { $0.boxes[box]?.text.segments.map(\.text) ?? [] }
}

private func issues(_ slides: [DeckSlide]) -> [[SlideIssue]] {
    slides.map(\.issues)
}

private let split1 = SlideIssue(kind: .split, boxID: "v1")
private let split2 = SlideIssue(kind: .split, boxID: "v2")
private let overflow1 = SlideIssue(kind: .overflow, boxID: "v1")

/// `1aaa bbb` 8, `ccc ddd` 7, `eee` 3: three parts.
private let long = "aaa bbb ccc ddd eee"
/// `1aa` 3, `bbbbbbbb` 8, `cc` 2, `dddddddd e` 10: four parts with room on the first and third.
private let roomy = "aa bbbbbbbb cc dddddddd e"

struct SlidePlannerSplitTests {
    @Test func longVerseBecomesPartsOnTheirOwnSlides() throws {
        let passage = try passage([long])
        let slides = try plan(passage)
        let id = passage.units[0].id
        #expect(slides.map { $0.boxes["v1"]?.text } == [
            BoxText([Segment(text: "aaa bbb", verseNumber: 1, unitID: id, part: Part(index: 1, count: 3))]),
            BoxText([Segment(text: "ccc ddd", unitID: id, part: Part(index: 2, count: 3))]),
            BoxText([Segment(text: "eee", unitID: id, part: Part(index: 3, count: 3))]),
        ])
        #expect(slides.allSatisfy { $0.boxes["v1"]?.fit?.fits == true })
    }

    @Test func partsCarryLabelReferenceAndSplitIssue() throws {
        let slides = try plan(passage([long]))
        #expect(slides.map(\.label) == ["Пр 9:1", "Пр 9:1", "Пр 9:1"])
        #expect(slides.map { $0.boxes["r1"]?.text } == Array(repeating: BoxText(plain: "Пр 9:1"), count: 3))
        #expect(issues(slides) == [[split1], [split1], [split1]])

        let byPassage = try plan(passage([long, "ff"]), SlidePlanInput(referenceMode: .passage))
        #expect(byPassage.map(\.label) == ["Пр 9:1", "Пр 9:1", "Пр 9:1-2"])
        #expect(byPassage.map { $0.boxes["r1"]?.text } == Array(repeating: BoxText(plain: "Пр 9:1-2"), count: 3))
    }

    @Test func nothingJoinsAFirstOrMiddlePart() throws {
        // `2f` would fit beside part 1 (3) or part 3 (2), not beside part 4 (10).
        let slides = try plan(passage([roomy, "f"]))
        #expect(texts(slides) == [["aa"], ["bbbbbbbb"], ["cc"], ["dddddddd e"], ["f"]])
    }

    @Test func nextVerseJoinsTheLastPartWhenItFits() throws {
        // `eee 2ff`: 7.
        let passage = try passage([long, "ff"])
        let slides = try plan(passage)
        #expect(texts(slides) == [["aaa bbb"], ["ccc ddd"], ["eee", "ff"]])
        #expect(slides[2].boxes["v1"]?.text == BoxText([
            Segment(text: "eee", unitID: passage.units[0].id, part: Part(index: 3, count: 3)),
            Segment(text: "ff", verseNumber: 2, unitID: passage.units[1].id),
        ]))
        #expect(slides[2].label == "Пр 9:1-2")
        #expect(issues(slides) == [[split1], [split1], [split1]])
    }

    @Test func nextVerseStartsANewSlideWhenItDoesNot() throws {
        // `eee 2ffffff`: 11.
        let slides = try plan(passage([long, "ffffff"]))
        #expect(texts(slides) == [["aaa bbb"], ["ccc ddd"], ["eee"], ["ffffff"]])
        #expect(issues(slides) == [[split1], [split1], [split1], []])
    }

    @Test func previousVerseIsNotJoinedByPartOne() throws {
        // `1f 2aa` (6) would fit.
        let slides = try plan(passage(["f", roomy]))
        #expect(texts(slides) == [["f"], ["aa"], ["bbbbbbbb"], ["cc"], ["dddddddd e"]])
    }

    @Test func joinPreviousOnASplitVerseHasNoEffect() throws {
        let passage = try passage(["f", roomy])
        let slides = try plan(passage, SlidePlanInput(overrides: [passage.units[1].id: .joinPrevious]))
        #expect(slides == (try plan(passage)))
        // In one per verse too.
        let onePerVerse = try plan(passage, SlidePlanInput(mode: .onePerVerse, overrides: [passage.units[1].id: .joinPrevious]))
        #expect(texts(onePerVerse) == [["f"], ["aa"], ["bbbbbbbb"], ["cc"], ["dddddddd e"]])
    }

    @Test func aloneOnASplitVerseBreaksAfterItsLastPart() throws {
        let passage = try passage([long, "ff"])
        let slides = try plan(passage, SlidePlanInput(overrides: [passage.units[0].id: .alone]))
        #expect(texts(slides) == [["aaa bbb"], ["ccc ddd"], ["eee"], ["ff"]])
    }

    @Test func newSlideOnASplitVerseChangesNothing() throws {
        let passage = try passage(["f", long])
        let slides = try plan(passage, SlidePlanInput(overrides: [passage.units[1].id: .newSlide]))
        #expect(slides == (try plan(passage)))
    }

    @Test func joinPreviousOnTheNextUnitJoinsTheLastPart() throws {
        // `eee 2ffffff` (11) doesn't fit: joined anyway and flagged.
        let passage = try passage([long, "ffffff"])
        let slides = try plan(passage, SlidePlanInput(overrides: [passage.units[1].id: .joinPrevious]))
        #expect(texts(slides) == [["aaa bbb"], ["ccc ddd"], ["eee", "ffffff"]])
        #expect(issues(slides) == [[split1], [split1], [overflow1, split1]])
    }

    @Test func onePerVerseModeSplitsToo() throws {
        let slides = try plan(passage([long, "ff"]), SlidePlanInput(mode: .onePerVerse))
        #expect(texts(slides) == [["aaa bbb"], ["ccc ddd"], ["eee"], ["ff"]])
    }

    @Test func twoLanguagesSplitTogether() throws {
        // Language 2 (`1ff gg hh ii`) fits in 2 parts, and is cut evenly into 3.
        let slides = try plan(passage([long], second: ["ff gg hh ii"]))
        #expect(texts(slides) == [["aaa bbb"], ["ccc ddd"], ["eee"]])
        #expect(texts(slides, box: "v2") == [["ff gg"], ["hh"], ["ii"]])
        #expect(slides.map { $0.boxes["v2"]?.text.segments.map(\.part) }
                == [[Part(index: 1, count: 3)], [Part(index: 2, count: 3)], [Part(index: 3, count: 3)]])
        #expect(issues(slides) == Array(repeating: [split1, split2], count: 3))
        #expect(slides.map { $0.boxes["r2"]?.text } == Array(repeating: BoxText(plain: "Pr 9:1"), count: 3))
    }

    @Test func aLanguageWithoutTheVerseHasEmptyPartsAndNoCounterpart() throws {
        let passage = try passage([long], second: [nil])
        let slides = try plan(passage)
        #expect(slides.map { $0.boxes["v2"]?.text } == Array(repeating: BoxText([Segment(text: "", unitID: passage.units[0].id)]), count: 3))
        #expect(issues(slides) == Array(repeating: [split1, SlideIssue(kind: .noCounterpart, boxID: "v2")], count: 3))
        #expect(slides.map { $0.boxes["r2"]?.text } == Array(repeating: .empty, count: 3))
    }

    @Test func aWordTooWideOnAPartIsFlaggedOverflow() throws {
        let wide = String(repeating: "b", count: 14)
        let slides = try plan(passage(["aa \(wide) cc"]))
        #expect(texts(slides) == [["aa"], [wide], ["cc"]])
        #expect(issues(slides) == [[split1], [overflow1, split1], [split1]])
    }

    @Test func unitIDsStayInPassageOrder() throws {
        // A split unit is on each of its part slides, once on each; `eee 3ff` (7) shares the last.
        let passage = try passage(["f", long, "ff"])
        let slides = try plan(passage)
        let ids = passage.units.map(\.id)
        #expect(slides.map(\.unitIDs) == [[ids[0]], [ids[1]], [ids[1]], [ids[1], ids[2]]])
        #expect(slides.flatMap(\.unitIDs) == [ids[0], ids[1], ids[1], ids[1], ids[2]])
    }

    @Test func splitVerseAsTheLastUnit() throws {
        let slides = try plan(passage(["ff", long]))
        #expect(texts(slides) == [["ff"], ["aaa bbb"], ["ccc ddd"], ["eee"]])
        #expect(issues(slides) == [[], [split1], [split1], [split1]])
    }

    @Test func everyPartFits() throws {
        // Made-up passages of short and long verses, one and two languages, every mode: a verse
        // box on a part slide overflows only when its part is a single word.
        let letters = Array("abcdefghijklmnopqrstuvwxyz")
        func text(seed: Int, count: Int) -> String {
            (0..<count).map { String(repeating: letters[($0 + seed) % 26], count: 1 + ($0 * 5 + seed) % 12) }
                .joined(separator: " ")
        }
        for seed in 0..<10 {
            let passage = try passage((0..<4).map { text(seed: seed + $0, count: 1 + ($0 * 3 + seed) % 7) },
                                      second: (0..<4).map { text(seed: seed * 2 + $0, count: 1 + ($0 + seed) % 5) })
            for mode in SplitMode.allCases {
                let slides = try plan(passage, SlidePlanInput(mode: mode))
                for (index, slide) in slides.enumerated() {
                    for name in ["v1", "v2"] {
                        let text = try #require(slide.boxes[name]?.text)
                        let part = text.segments.filter { $0.part != nil }
                        guard !part.isEmpty, slide.issues.contains(SlideIssue(kind: .overflow, boxID: name)) else { continue }
                        let words = part.flatMap { $0.text.split(separator: " ") }
                        #expect(words.count == 1 && text.segments.count == 1, "seed \(seed), \(mode), slide \(index + 1), \(name)")
                    }
                }
            }
        }
    }
}
