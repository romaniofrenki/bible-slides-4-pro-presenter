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

    /// The two-language layout's verse boxes (`bibleVerse_main`, `bibleVerse_de`: HelveticaNeue
    /// 75, margins 0), built here.
    private static func doubleVerse(_ name: String) -> Box {
        Box(id: name, name: name, frame: CGRect(x: 0, y: 0, width: 1862.4, height: 457.56),
            style: BoxStyle(fontName: "HelveticaNeue", fontSize: 75, defaultTabInterval: 84))
    }

    /// The longest verse of a translation by characters: its location and text.
    private static func longestVerse(_ data: TranslationData) -> (location: String, book: Book, chapter: Int, verse: Int, text: String) {
        var longest = (location: "", book: Book(code: "GEN")!, chapter: 0, verse: 0, text: "")
        for book in data.books {
            for (chapter, verses) in zip(1..., book.chapters) {
                for (verse, text) in verses.enumerated() {
                    guard let text, text.count > longest.text.count else { continue }
                    longest = ("\(book.code) \(chapter):\(verse)", Book(code: book.code)!, chapter, verse, text)
                }
            }
        }
        return longest
    }

    /// A verse box's words over all slides, in order.
    private static func words(_ slides: [DeckSlide], _ box: Box) -> [Substring] {
        slides.flatMap { Self.verseText($0, box).segments.flatMap { $0.text.split(whereSeparator: \.isWhitespace) } }
    }

    /// The longest verse of the bundled Synodal and of the KJV, each alone in the two-language
    /// layout's verse box and then both together: split into parts that fit. Prints locations,
    /// lengths and counts, never words.
    @Test func theLongestVersesSplitIntoPartsThatFit() throws {
        let measurer = TextKitMeasurer()
        let main = Self.doubleVerse("bibleVerse_main"), second = Self.doubleVerse("bibleVerse_de")
        var texts: [String] = []
        for id in ["russyn", "kjv"] {
            let data = try BundledTranslations.load(id)
            let longest = Self.longestVerse(data)
            texts.append(longest.text)
            let passage = try PassageBuilder.passage(
                for: .verses(longest.book, longest.chapter, longest.verse, longest.verse), typedIn: data, from: [data])
            let slides = try SlidePlanner.plan(passage, input: SlidePlanInput(), boxes: Self.boxes(verse: main),
                                               measurer: measurer)
            print("Longest verse of \(id): \(longest.location), \(longest.text.count) characters, \(slides.count) parts")
            #expect(slides.count > 1, "\(id) \(longest.location): not split")
            for (index, slide) in slides.enumerated() {
                #expect(slide.boxes[main.id]?.fit?.fits == true, "\(id) \(longest.location), part \(index + 1)")
                #expect(slide.issues.contains(SlideIssue(kind: .split, boxID: main.id)))
            }
            // A Bool, so a failure prints no verse text.
            let wordsKept = Self.words(slides, main) == longest.text.split(whereSeparator: \.isWhitespace)
            #expect(wordsKept, "\(id): words lost, repeated or reordered")
        }

        // Both in one unit, in a passage built here (placeholder book, same numbering).
        let sources = texts.enumerated().map { index, text in
            TranslationData(
                info: TranslationInfo(id: "t\(index)", name: "t", shortName: "t", language: "ru", numbering: Self.numbering),
                books: [.init(code: "ECC", name: "Book", chapters: [[nil, text]])])
        }
        let passage = try PassageBuilder.passage(for: .verses(Book(code: "ECC")!, 1, 1, 1), typedIn: sources[0], from: sources)
        var boxes = Self.boxes(verse: main)
        boxes[Slot(role: .verse, language: .second)] = second
        boxes[Slot(role: .reference, language: .second)] = Box(
            id: "reference_de", name: "reference_de", frame: Self.roomyReference.frame, style: Self.roomyReference.style)
        let slides = try SlidePlanner.plan(passage, input: SlidePlanInput(), boxes: boxes, measurer: measurer)
        let parts = [main, second].map { box in slides.filter { !Self.verseText($0, box).isEmpty }.count }
        print("Both longest verses together: \(slides.count) slides; parts with text \(parts)")
        #expect(slides.count > 1)
        for (index, slide) in slides.enumerated() {
            for box in [main, second] where !Self.verseText(slide, box).isEmpty {
                #expect(slide.boxes[box.id]?.fit?.fits == true, "slide \(index + 1), \(box.name)")
            }
        }
        for (box, text) in zip([main, second], texts) {
            let wordsKept = Self.words(slides, box) == text.split(whereSeparator: \.isWhitespace)
            #expect(wordsKept, "\(box.name): words lost, repeated or reordered")
        }
    }

    /// SPL-3 with the bundled translations, in the 90 pt box alone and in the two-language
    /// layout's boxes with the Synodal over the KJV: five verses, short, short, longer, short,
    /// short, plan as two short ones together, the longer one alone, two short ones together.
    /// The passage is the first in book order (Synodal numbering) that measures so. Prints
    /// locations and counts, never words.
    @Test func oneLineVersesJoinAndALongerOneStandsAlone() throws {
        let measurer = TextKitMeasurer()
        let synodal = try BundledTranslations.load("russyn"), kjv = try BundledTranslations.load("kjv")
        var twoLanguages = Self.boxes(verse: Self.doubleVerse("bibleVerse_main"))
        twoLanguages[Slot(role: .verse, language: .second)] = Self.doubleVerse("bibleVerse_de")
        twoLanguages[Slot(role: .reference, language: .second)] = Box(
            id: "reference_de", name: "reference_de", frame: Self.roomyReference.frame, style: Self.roomyReference.style)
        let cases = [("one language", [synodal], Self.boxes(verse: Self.bibleVerse)),
                     ("two languages", [synodal, kjv], twoLanguages)]
        for (name, sources, boxes) in cases {
            let found = try Self.shortShortLongShortShort(sources, boxes: boxes, measurer: measurer)
            let (location, passage) = try #require(found, "\(name): no such five verses")
            let slides = try SlidePlanner.plan(passage, input: SlidePlanInput(mode: .joinOneLiners), boxes: boxes,
                                               measurer: measurer)
            print("One-line verses, \(name): \(location), slides of \(slides.map(\.unitIDs.count)) units")
            #expect(slides.map(\.unitIDs.count) == [2, 1, 2], "\(name): \(location)")
            #expect(slides.count == 3 && slides[1].unitIDs == [passage.units[2].id], "\(name): the longer verse not alone")
            #expect(!slides.contains { $0.issues.contains { $0.kind == .overflow } }, "\(name): \(location)")
        }
    }

    /// SPL-8 with the bundled translations: a sample of passages in the fill mode, in the 90 pt box
    /// with the Synodal alone and in the two-language layout's boxes with the Synodal over the KJV.
    /// Some unit is cut to fill a slide; every cut unit's head and rest hold at least
    /// `fewestWordsInAFillPart` (3) words in every language; no box overflows; every slide but the
    /// last is filled (its next word wouldn't fit in some language), unless the next slide begins a
    /// whole verse or the cut was moved earlier to keep the rest's words; every language's words
    /// are kept. Prints locations and counts (each cut unit's words per part), never words.
    @Test func fillModeFillsEverySlideWithRealText() throws {
        let measurer = TextKitMeasurer()
        let synodal = try BundledTranslations.load("russyn"), kjv = try BundledTranslations.load("kjv")
        let main = Self.doubleVerse("bibleVerse_main"), second = Self.doubleVerse("bibleVerse_de")
        var twoLanguages = Self.boxes(verse: main)
        twoLanguages[Slot(role: .verse, language: .second)] = second
        twoLanguages[Slot(role: .reference, language: .second)] = Box(
            id: "reference_de", name: "reference_de", frame: Self.roomyReference.frame, style: Self.roomyReference.style)
        let cases = [("one language", [synodal], [Self.bibleVerse], Self.boxes(verse: Self.bibleVerse)),
                     ("two languages", [synodal, kjv], [main, second], twoLanguages)]
        let sample: [(String, Int, Int, Int)] = [("JHN", 1, 1, 14), ("ROM", 8, 28, 39), ("MAT", 5, 1, 16),
                                                 ("PSA", 102, 1, 22), ("1CO", 13, 1, 13), ("ISA", 53, 1, 12)]
        var heads = 0
        for (name, sources, verseBoxes, boxes) in cases {
            for (code, chapter, first, last) in sample {
                let at = "\(name), \(code) \(chapter):\(first)-\(last)"
                let passage = try PassageBuilder.passage(for: .verses(Book(code: code)!, chapter, first, last),
                                                         typedIn: synodal, from: sources)
                let slides = try SlidePlanner.plan(passage, input: SlidePlanInput(mode: .fillSlides), boxes: boxes,
                                                   measurer: measurer)
                #expect(unitsInOrder(slides) == passage.units.map(\.id), "\(at): units lost, repeated or out of order")
                /// A unit's words per part in each language, from its slides.
                func parts(_ unit: VerseUnit) -> [[Int]] {
                    verseBoxes.map { box in
                        slides.compactMap { slide in
                            Self.verseText(slide, box).segments.first { $0.unitID == unit.id && $0.part != nil }
                        }.map { $0.text.split(whereSeparator: \.isWhitespace).count }
                    }
                }
                for unit in passage.units {
                    // Cut to fill a slide: its first slide holds an earlier unit.
                    guard let firstSlide = slides.first(where: { $0.unitIDs.contains(unit.id) }),
                          firstSlide.unitIDs.first != unit.id, parts(unit).contains(where: { !$0.isEmpty }) else { continue }
                    heads += 1
                    let words = parts(unit)
                    print("Fill mode, \(at): cut \(code) \(chapter):\(unit.id.verse), words per part \(words)")
                    for language in words where !language.isEmpty {
                        #expect(language[0] >= 3 && language.dropFirst().reduce(0, +) >= 3,
                                "\(at), verse \(unit.id.verse): \(language)")
                    }
                }
                for (index, slide) in slides.enumerated() {
                    #expect(!slide.issues.contains { $0.kind == .overflow }, "\(at), slide \(index + 1)")
                    guard index + 1 < slides.count else { continue }
                    let full = try verseBoxes.contains { box in
                        guard var next = Self.verseText(slides[index + 1], box).segments.first, !next.text.isEmpty else { return false }
                        next.text = String(next.text.split(whereSeparator: \.isWhitespace)[0])
                        return try !measurer.measure(BoxText(Self.verseText(slide, box).segments + [next]), in: box).fits
                    }
                    if full { continue }
                    // Not full: only for a reason that holds, checked from the planner's own inputs.
                    // Either the next slide begins a whole unit that `VerseSplitter.fill` doesn't cut
                    // after this slide's text (a head or a rest would hold under 3 words)...
                    let nextBeginsAVerse = verseBoxes.allSatisfy { box in
                        (Self.verseText(slides[index + 1], box).segments.first?.part?.index ?? 1) == 1
                    } && slides[index + 1].unitIDs.first != slide.unitIDs.last
                    if nextBeginsAVerse, let id = slides[index + 1].unitIDs.first, let next = passage.units.first(where: { $0.id == id }) {
                        let cutsNothing = try FillExpectations.fillCutsNothing(
                            next, after: slide, in: verseBoxes, numbers: true, measurer: measurer)
                        #expect(cutsNothing, "\(at), slide \(index + 1): the next verse would be cut")
                        continue
                    }
                    // ...or the slide ends with a head that is the largest share leaving every rest 3 words or more.
                    let endsWithAHead = verseBoxes.contains { box in
                        Self.verseText(slide, box).segments.last.map { $0.unitID == slide.unitIDs.last && $0.part?.index == 1 } ?? false
                    }
                    let largest = try slide.unitIDs.last.flatMap { id in passage.units.first { $0.id == id } }.map { unit in
                        try FillExpectations.headIsTheLargestShare(unit, on: slide, in: verseBoxes, numbers: true, measurer: measurer)
                    } ?? false
                    #expect(endsWithAHead && largest, "\(at), slide \(index + 1): the next word would fit")
                }
                for (language, box) in verseBoxes.enumerated() {
                    // A Bool, so a failure prints no verse text.
                    let wordsKept = Self.words(slides, box)
                        == passage.units.flatMap { $0.verses[language].flatMap { $0.text.split(whereSeparator: \.isWhitespace) } }
                    #expect(wordsKept, "\(at), \(box.name): words lost, repeated or reordered")
                }
            }
        }
        #expect(heads > 10, "only \(heads) units cut to fill a slide: the test would prove little")
    }

    /// SPL-8's cost (review of E09-T04): the fill mode measures about one head per word, so it costs
    /// several times as much as joining. A long chapter (Psalm 118 in the Synodal, 176 verses) in two languages,
    /// planned with the real measurer. The best of five runs of each mode, taken in turn so one
    /// busy moment slows both: load slows a run, never speeds one up, so a minimum is the work
    /// itself. Prints the times, never words.
    @Test func fillingALongChapterInTwoLanguagesStaysQuick() throws {
        let measurer = TextKitMeasurer()
        let synodal = try BundledTranslations.load("russyn"), kjv = try BundledTranslations.load("kjv")
        var boxes = Self.boxes(verse: Self.doubleVerse("bibleVerse_main"))
        boxes[Slot(role: .verse, language: .second)] = Self.doubleVerse("bibleVerse_de")
        boxes[Slot(role: .reference, language: .second)] = Box(
            id: "reference_de", name: "reference_de", frame: Self.roomyReference.frame, style: Self.roomyReference.style)
        let passage = try PassageBuilder.passage(for: .verses(Book(code: "PSA")!, 118, 1, 176), typedIn: synodal,
                                                 from: [synodal, kjv])
        let clock = ContinuousClock()
        var joining = Duration.seconds(1_000), filling = Duration.seconds(1_000)
        var slides: [DeckSlide] = []
        for _ in 1...5 {
            joining = min(joining, try clock.measure {
                _ = try SlidePlanner.plan(passage, input: SlidePlanInput(mode: .joinIfFits), boxes: boxes, measurer: measurer)
            })
            filling = min(filling, try clock.measure {
                slides = try SlidePlanner.plan(passage, input: SlidePlanInput(mode: .fillSlides), boxes: boxes, measurer: measurer)
            })
        }
        print("Fill mode, PSA 118 in two languages: \(slides.count) slides, joining took \(joining), filling \(filling)")
        #expect(unitsInOrder(slides) == passage.units.map(\.id))
        // Measured in a debug build: 53 slides, joining about 0.09 s, filling about 0.28 s (3 times
        // as long). The bounds leave room for a busy machine: 10 times the joining, and 3 s in all.
        #expect(filling < joining * 10, "filling took \(filling), joining \(joining)")
        #expect(filling < .seconds(3), "filling took \(filling)")
    }

    /// The first five consecutive verses of `sources[0]` in book order whose units are one line
    /// alone in every language (each having a verse), but the middle one, which is 2 to 4 lines in
    /// some language and fits alone. Its location (`GEN 1:1-5`) and passage.
    private static func shortShortLongShortShort(_ sources: [TranslationData], boxes: [Slot: Box],
                                                 measurer: TextKitMeasurer) throws -> (String, Passage)? {
        let verseBoxes = sources.indices.compactMap { boxes[Slot(role: .verse, language: Slot.Language(rawValue: $0 + 1)!)] }
        /// Each language's fit of the unit alone, its numbers on as on the slide.
        func fits(_ unit: VerseUnit) throws -> [Fit] {
            try zip(unit.verses, verseBoxes).map { verses, box in
                try measurer.measure(BoxText(verses.map {
                    BoxText.Segment(text: $0.text, verseNumber: $0.location.verse == 0 ? nil : $0.location.verse,
                                    unitID: unit.id)
                }), in: box)
            }
        }
        for book in sources[0].books {
            guard let code = Book(code: book.code) else { continue }
            for (chapter, verses) in zip(1..., book.chapters) where verses.count > 5 {
                let lengths = verses.map { $0?.count ?? 0 }
                for first in 1...(verses.count - 5) {
                    // A cheap filter before measuring: short, short, longer, short, short.
                    let window = Array(lengths[first..<(first + 5)])
                    guard [0, 1, 3, 4].allSatisfy({ (1...45).contains(window[$0]) }), (70...200).contains(window[2]),
                          let passage = try? PassageBuilder.passage(
                              for: .verses(code, chapter, first, first + 4), typedIn: sources[0], from: sources),
                          passage.units.count == 5,
                          passage.units.allSatisfy({ $0.verses.allSatisfy { !$0.isEmpty } })
                    else { continue }
                    let units = try passage.units.map(fits)
                    let short = [0, 1, 3, 4].allSatisfy { units[$0].allSatisfy { $0.lines == 1 } }
                    let long = units[2].allSatisfy(\.fits) && (2...4).contains(units[2].map(\.lines).max() ?? 0)
                    if short && long { return ("\(book.code) \(chapter):\(first)-\(first + 4)", passage) }
                }
            }
        }
        return nil
    }

    /// E04-T02: runs only where the oracle folder exists; skips with this reason elsewhere.
    @Test(.enabled(if: OracleFiles.folder != nil, "no oracle folder at ORACLE_DIR or local/oracle (E04-T02)"))
    func replannedOracleVersesAlwaysFit() throws {
        let folder = try #require(OracleFiles.folder)
        let roundOne = try OracleFiles.roundOneFile.map(FitOracle.load(file:)) ?? []
        // `Break on New Verse` off: ProPresenter fills the box and splits mid-verse, and labels
        // every slide with the whole passage. Single-language 90 pt boxes only.
        let sequences = FitOracle.sequences(try FitOracle.load(folder: folder) + roundOne, named: ["bibleVerse"])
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
            if unitsInOrder(slides) != passage.units.map(\.id) {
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
