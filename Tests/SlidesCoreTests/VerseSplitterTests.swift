import CoreGraphics
@testable import SlidesCore
import TestSupport
import Testing

// Made-up words only. The fake verse box holds 10 characters (one line of 10); a segment counts
// its letters and its number's digits, and one space joins words and segments.

private typealias Segment = BoxText.Segment
private typealias Part = BoxText.Segment.Part

private let numbering = Numbering(scheme: "rsc", corrections: [])

/// A made-up translation of Proverbs 9: `verses[v - 1]` at verse v, nil for none.
private func translation(_ id: String, _ verses: [String?]) -> TranslationData {
    TranslationData(
        info: TranslationInfo(id: id, name: id, shortName: id, language: "ru", numbering: numbering),
        books: [.init(code: "PRO", name: id, chapters: Array(repeating: [nil], count: 8) + [[nil] + verses])])
}

/// The units of Proverbs 9:1-n, in one language or, with `second`, two (same numbering).
private func units(_ first: [String?], second: [String?]? = nil) throws -> [VerseUnit] {
    let one = translation("one", first)
    let sources = [one] + (second.map { [translation("two", $0)] } ?? [])
    return try PassageBuilder.passage(for: .verses(Book(code: "PRO")!, 9, 1, first.count), typedIn: one, from: sources).units
}

private func box(_ name: String) -> Box {
    Box(id: name, name: name, frame: CGRect(x: 0, y: 0, width: 100, height: 100),
        style: BoxStyle(fontName: "Fake", fontSize: 10))
}

private let tenCharacters = FakeMeasurer(charactersPerLine: 10, linesPerBox: 1)

/// The parts of `unit` in boxes `v1` (and `v2`), as `[language][part]`.
private func split(_ unit: VerseUnit, languages: Int = 1, numbers: Bool = true,
                   measurer: any Measurer = tenCharacters) throws -> [[BoxText]]? {
    try VerseSplitter.parts(of: unit, verseBoxes: ["v1", "v2"].prefix(languages).map(box),
                            showVerseNumbers: numbers, measurer: measurer)
}

/// A part's words, in order.
private func words(_ text: BoxText) -> [String] {
    text.segments.flatMap { $0.text.split(separator: " ").map(String.init) }
}

/// An ID-only empty part: it draws nothing and carries the unit.
private func empty(_ unit: VerseUnit) -> BoxText {
    BoxText([Segment(text: "", unitID: unit.id)])
}

@Suite("Verse splitter")
struct VerseSplitterTests {
    @Test func fittingUnitIsNotSplit() throws {
        // `1aa bb`: 6 characters.
        let unit = try units(["aa bb"])[0]
        #expect(try split(unit) == nil)
        // A unit that fits in both languages.
        let both = try units(["aa bb"], second: ["cc dd ee"])[0]
        #expect(try split(both, languages: 2) == nil)
    }

    @Test func cutsAtTheLastWordThatFits() throws {
        // `1aaa bbb` is 8, with ` ccc` 12; `ccc ddd` 7, with ` eee` 11.
        let unit = try units(["aaa bbb ccc ddd eee"])[0]
        let parts = try #require(try split(unit))
        #expect(parts == [[
            BoxText([Segment(text: "aaa bbb", verseNumber: 1, unitID: unit.id, part: Part(index: 1, count: 3))]),
            BoxText([Segment(text: "ccc ddd", unitID: unit.id, part: Part(index: 2, count: 3))]),
            BoxText([Segment(text: "eee", unitID: unit.id, part: Part(index: 3, count: 3))]),
        ]])
        for part in parts[0] {
            #expect(try tenCharacters.measure(part, in: box("v1")).fits)
        }
    }

    @Test func numberOnlyWhereTheVerseBegins() throws {
        let unit = try units(["aaa bbb ccc ddd eee"])[0]
        let parts = try #require(try split(unit))
        #expect(parts[0].map { $0.segments.map(\.verseNumber) } == [[1], [nil], [nil]])
    }

    @Test func secondVerseOfAUnitShowsItsNumberWhereItBegins() throws {
        // A unit that holds verses 1 and 2 in its language (as a mapped numbering can give).
        let two = try units(["aaa bbb ccc", "ddd eee"])
        var unit = two[0]
        unit.verses[0] += two[1].verses[0]
        // `1aaa bbb` 8; `ccc 2ddd` 8, with ` eee` 12; `eee`.
        let parts = try #require(try split(unit))
        #expect(parts == [[
            BoxText([Segment(text: "aaa bbb", verseNumber: 1, unitID: unit.id, part: Part(index: 1, count: 3))]),
            BoxText([Segment(text: "ccc", unitID: unit.id, part: Part(index: 2, count: 3)),
                     Segment(text: "ddd", verseNumber: 2, unitID: unit.id, part: Part(index: 2, count: 3))]),
            BoxText([Segment(text: "eee", unitID: unit.id, part: Part(index: 3, count: 3))]),
        ]])
    }

    @Test func aWordWiderThanTheBoxStaysWhole() throws {
        // A 14-letter word: alone on its part, which overflows; no empty part before it.
        let wide = String(repeating: "b", count: 14)
        let unit = try units(["aa \(wide) cc"])[0]
        let parts = try #require(try split(unit))
        #expect(parts[0].map(words) == [["aa"], [wide], ["cc"]])
        #expect(try parts[0].map { try tenCharacters.measure($0, in: box("v1")).fits } == [true, false, true])
    }

    @Test func aSingleWordTooWideIsNotSplit() throws {
        // Nothing to cut: the planner keeps it whole and flags it `overflow`.
        let unit = try units([String(repeating: "b", count: 14)])[0]
        #expect(try split(unit) == nil)
    }

    @Test func twoLanguagesGetTheSameNumberOfParts() throws {
        // Language 1 needs 3 parts, language 2 (`1ff gg hh` 9, with ` ii` 12) needs 2.
        let unit = try units(["aaa bbb ccc ddd eee"], second: ["ff gg hh ii"])[0]
        let parts = try #require(try split(unit, languages: 2))
        #expect(parts.map(\.count) == [3, 3])
        #expect(parts[1].map { $0.segments.map(\.part) }
                == [[Part(index: 1, count: 3)], [Part(index: 2, count: 3)], [Part(index: 3, count: 3)]])
    }

    @Test func shorterLanguageIsCutEvenly() throws {
        // Language 2's 4 words in 3 parts: 2, 1, 1 (not its own cut, 3 and 1).
        let unit = try units(["aaa bbb ccc ddd eee"], second: ["ff gg hh ii"])[0]
        let parts = try #require(try split(unit, languages: 2))
        #expect(parts[1].map(words) == [["ff", "gg"], ["hh"], ["ii"]])
        #expect(parts[1].map { $0.segments.map(\.verseNumber) } == [[1], [nil], [nil]])
    }

    @Test func unevenFallbackKeepsGreedyCutsAndEmptyTail() throws {
        // Language 2's own cut: `1a b ccccc` 10, `ddddd e` 7. Its even cut into 3 (2, 2, 1 words)
        // would put `ccccc ddddd` (11) on one part, which doesn't fit: it keeps its own cuts and
        // its last part is empty.
        let unit = try units(["aaa bbb ccc ddd eee"], second: ["a b ccccc ddddd e"])[0]
        let parts = try #require(try split(unit, languages: 2))
        #expect(parts[1] == [
            BoxText([Segment(text: "a b ccccc", verseNumber: 1, unitID: unit.id, part: Part(index: 1, count: 3))]),
            BoxText([Segment(text: "ddddd e", unitID: unit.id, part: Part(index: 2, count: 3))]),
            empty(unit),
        ])
    }

    @Test func languageWithoutAVerseGetsEmptyParts() throws {
        let unit = try units(["aaa bbb ccc ddd eee"], second: [nil])[0]
        let parts = try #require(try split(unit, languages: 2))
        #expect(parts[1] == [empty(unit), empty(unit), empty(unit)])
    }

    @Test func numbersOffGivesNoNumbers() throws {
        // Without the number `aaa bbb` (7) still can't take ` ccc`.
        let unit = try units(["aaa bbb ccc ddd eee"])[0]
        let parts = try #require(try split(unit, numbers: false))
        #expect(parts[0].map(words) == [["aaa", "bbb"], ["ccc", "ddd"], ["eee"]])
        #expect(parts[0].allSatisfy { $0.segments.allSatisfy { $0.verseNumber == nil } })
    }

    @Test func wordsArePreservedInOrder() throws {
        // Made-up units of words 1 to 9 letters long, in boxes of several sizes, one and two
        // languages: every language's parts hold the unit's words, in order, each once, and
        // every part of more than one word fits.
        let letters = Array("abcdefghijklmnopqrstuvwxyz")
        func text(seed: Int, count: Int) -> String {
            (0..<count).map { String(repeating: letters[($0 + seed) % 26], count: 1 + ($0 * 7 + seed * 3) % 9) }
                .joined(separator: " ")
        }
        for seed in 0..<12 {
            let passage = try units([text(seed: seed, count: 6 + seed), text(seed: seed + 5, count: 4)],
                                 second: [text(seed: seed + 9, count: 3 + seed * 2), nil])
            for limits in [(10, 1), (12, 2), (25, 1)] {
                let measurer = FakeMeasurer(charactersPerLine: limits.0, linesPerBox: limits.1)
                for languages in [1, 2] {
                    for unit in passage {
                        guard let parts = try split(unit, languages: languages, measurer: measurer) else { continue }
                        for (language, languageParts) in parts.enumerated() {
                            let expected = unit.verses[language].flatMap { $0.text.split(separator: " ").map(String.init) }
                            #expect(languageParts.flatMap(words) == expected, "seed \(seed), \(limits)")
                            #expect(languageParts.count == parts[0].count)
                            for part in languageParts where words(part).count > 1 {
                                #expect(try measurer.measure(part, in: box("v1")).fits, "seed \(seed), \(limits)")
                            }
                        }
                    }
                }
            }
        }
    }
}
