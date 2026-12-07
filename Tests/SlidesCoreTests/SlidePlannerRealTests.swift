import CoreGraphics
import Foundation
import SlidesCore
import TestSupport
import Testing

/// The planner with the real measurer: made-up words in the fixture theme's 90 pt verse box, and
/// ProPresenter's own `Break on New Verse`-off passages replanned (SPL-2). The oracle files hold
/// copyrighted text: these tests print counts and locations, never words.
@Suite("Slide planner, real fonts")
struct SlidePlannerRealTests {
    private static let numbering = Numbering(scheme: "rsc", corrections: [])

    /// The fixture theme's `bibleVerse` box, built here (this target has no format dependency).
    private static let bibleVerse = Box(
        id: "bibleVerse", name: "bibleVerse", frame: CGRect(x: 0, y: 0, width: 1826.44, height: 676.33),
        style: BoxStyle(fontName: "HelveticaNeue", fontSize: 90, defaultTabInterval: 84))

    /// A reference box nothing overflows, so only the verse box decides.
    private static let roomyReference = Box(
        id: "reference", name: "reference", frame: CGRect(x: 0, y: 0, width: 10_000, height: 10_000),
        style: BoxStyle(fontName: "HelveticaNeue", fontSize: 50, defaultTabInterval: 84))

    private static func boxes(verse: Box) -> [Slot: Box] {
        [Slot(role: .verse, language: .first): verse, Slot(role: .reference, language: .first): roomyReference]
    }

    /// A one-translation passage of one chapter (placeholder book and chapter): `verses[n]` at
    /// verse n, nil for none.
    private static func passage(_ verses: [Int: String]) throws -> Passage {
        let book = Book(code: "ECC")!
        let last = verses.keys.max() ?? 1
        let data = TranslationData(
            info: TranslationInfo(id: "t", name: "t", shortName: "t", language: "ru", numbering: numbering),
            books: [.init(code: book.code, name: "Book", chapters: [(0...last).map { verses[$0] }])])
        return try PassageBuilder.passage(
            for: .verses(book, 1, verses.keys.min() ?? 1, last), typedIn: data, from: [data])
    }

    /// Made-up words, not Bible text: about `length` characters.
    private static func madeUp(_ seed: Int, length: Int = 80) -> String {
        let words = ["lorem", "ipsum", "dolor", "sit", "amet", "consectetur", "adipiscing", "elit", "sed", "do",
                     "eiusmod", "tempor", "incididunt", "ut", "labore", "magna", "aliqua", "enim", "minim", "veniam"]
        var text = ""
        var index = seed * 7
        while text.count < length {
            text += (text.isEmpty ? "" : " ") + words[index % words.count]
            index += 3
        }
        return text
    }

    private static func verseText(_ slide: DeckSlide, _ box: Box) -> BoxText {
        slide.boxes[box.id]?.text ?? .empty
    }

    @Test func joinsRealTextUntilTheBoxIsFull() throws {
        let passage = try Self.passage(Dictionary(uniqueKeysWithValues: (1...12).map { ($0, Self.madeUp($0)) }))
        let measurer = TextKitMeasurer()
        let slides = try SlidePlanner.plan(passage, input: SlidePlanInput(), boxes: Self.boxes(verse: Self.bibleVerse),
                                           measurer: measurer)

        #expect(slides.flatMap(\.unitIDs) == passage.units.map(\.id))
        #expect(slides.contains { $0.unitIDs.count > 1 }, "nothing joined: the test would prove nothing")
        for (index, slide) in slides.enumerated() {
            let fit = try #require(slide.boxes[Self.bibleVerse.id]?.fit)
            #expect(fit.fits && fit.lines <= 6, "slide \(index + 1): \(fit.lines) lines")
            // A full box may be flagged tight, never overflowing.
            #expect(!slide.issues.contains { $0.kind == .overflow }, "slide \(index + 1)")
            guard index + 1 < slides.count else { continue }
            // The next slide's first verse, added to this one, would not fit.
            var withNext = Self.verseText(slide, Self.bibleVerse)
            withNext.segments.append(Self.verseText(slides[index + 1], Self.bibleVerse).segments[0])
            #expect(try !measurer.measure(withNext, in: Self.bibleVerse).fits, "slide \(index + 1)")
        }
    }

    /// E04-T02: runs only where the oracle folder exists; skips with this reason elsewhere.
    @Test(.enabled(if: OracleBoxes.folder != nil, "no oracle folder at ORACLE_DIR or local/oracle (E04-T02)"))
    func replannedOracleVersesAlwaysFit() throws {
        let folder = try #require(OracleBoxes.folder)
        let roundOne = try OracleBoxes.roundOneFile.map(OracleBoxes.load(file:)) ?? []
        // `Break on New Verse` off: ProPresenter fills the box and splits mid-verse, and labels
        // every slide with the whole passage. Single-language 90 pt boxes only.
        let sequences = OracleBoxes.sequences(try OracleBoxes.load(folder: folder) + roundOne, named: ["bibleVerse"])
            .filter { boxes in
                boxes.count > 1 && boxes.allSatisfy { $0.fontSize == 90 && $0.label == boxes[0].label }
                    && boxes.dropFirst().contains { $0.text.segments.first?.verseNumber == nil }
            }
        let measurer = TextKitMeasurer()

        var verseCount = 0, slideCount = 0, overflowingSingles = 0, multiVerseSlides = 0
        var problems: [String] = []
        for boxes in sequences {
            let location = "\(boxes[0].file) | \(boxes[0].group)"
            let verses = try #require(Self.wholeVerses(boxes), "\(location): text before the first verse number")
            let passage = try Self.passage(verses)
            let verseBox = boxes[0].box
            let slides = try SlidePlanner.plan(passage, input: SlidePlanInput(mode: .joinIfFits),
                                               boxes: Self.boxes(verse: verseBox), measurer: measurer)
            verseCount += passage.units.count
            slideCount += slides.count
            if slides.flatMap(\.unitIDs) != passage.units.map(\.id) {
                problems.append("\(location): units lost or duplicated")
            }
            for (index, slide) in slides.enumerated() {
                let fits = try #require(slide.boxes[verseBox.id]?.fit).fits
                if !fits, slide.unitIDs.count == 1 { overflowingSingles += 1 }
                if slide.unitIDs.count > 1 { multiVerseSlides += 1 }
                if !fits, slide.unitIDs.count > 1 {
                    problems.append("\(location) | slide \(index + 1): \(slide.unitIDs.count) verses don't fit")
                }
            }
        }

        let summary = "sequences \(sequences.count); verses \(verseCount); slides \(slideCount); "
            + "slides with more than one verse \(multiVerseSlides); single-verse slides that overflow \(overflowingSingles)"
        print("Replanned oracle: \(summary)")
        // Round 2 has three such passages (`Ecclesiastes 3:1-8`, `Psalms 119:100-120`, `Числа 7:12-14`).
        #expect(sequences.count >= 3, "\(summary)")
        #expect(multiVerseSlides > 0, "nothing joined: the test would prove nothing. \(summary)")
        #expect(problems.isEmpty, "\(summary)\n\(problems.joined(separator: "\n"))")
    }

    /// The whole verses of a sequence, by number: a slide's text before its first number belongs to
    /// the verse the slide before it ended with. Nil when the first slide starts without a number.
    private static func wholeVerses(_ boxes: [OracleBox]) -> [Int: String]? {
        var verses: [Int: String] = [:]
        var current: Int?
        for segment in boxes.flatMap(\.text.segments) {
            let text = segment.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if let number = segment.verseNumber {
                current = number
                verses[number] = text
            } else {
                guard let number = current else { return nil }
                verses[number] = [verses[number] ?? "", text].filter { !$0.isEmpty }.joined(separator: " ")
            }
        }
        return verses
    }
}
