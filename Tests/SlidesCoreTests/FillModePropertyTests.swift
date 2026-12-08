import CoreGraphics
@testable import SlidesCore
import TestSupport
import Testing

// Made-up words only (runs of one letter), fixed seeds. The mode `fillSlides` (SPL-8) over
// made-up passages of Proverbs 9, in one and two languages, numbers on and off. Verse boxes hold
// 2 lines of 10 characters (the fake measurer), reference boxes anything.

private let numbering = Numbering(scheme: "rsc", corrections: [])

private func translation(_ id: String, name: String, language: String, _ verses: [String?]) -> TranslationData {
    TranslationData(
        info: TranslationInfo(id: id, name: id, shortName: id, language: language, numbering: numbering),
        books: [.init(code: "PRO", name: name, chapters: Array(repeating: [nil], count: 8) + [[nil] + verses])])
}

private func box(_ name: String) -> Box {
    Box(id: name, name: name, frame: CGRect(x: 0, y: 0, width: 100, height: 100),
        style: BoxStyle(fontName: "Fake", fontSize: 10))
}

private let boxes: [Slot: Box] = [
    Slot(role: .verse, language: .first): box("v1"), Slot(role: .reference, language: .first): box("r1"),
    Slot(role: .verse, language: .second): box("v2"), Slot(role: .reference, language: .second): box("r2"),
]

private let measurer = FakeMeasurer(charactersPerLine: 10, linesPerBox: 2, perBoxName: ["r1": (100, 1), "r2": (100, 1)])

/// A small deterministic generator (a linear congruential one), so a seed always gives the same passage.
private struct Seeded {
    var state: UInt64

    mutating func next(_ range: ClosedRange<Int>) -> Int {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return range.lowerBound + Int((state >> 33) % UInt64(range.count))
    }
}

/// A made-up verse: 1 to 14 words of 1 to 5 letters, now and then one of 22 (too wide for the box).
/// With `binding`, about one word in four is one of those short words of the language's list
/// that bind to the next word, a third of them with a comma after it.
private func verse(_ random: inout Seeded, binding: [String] = []) -> String {
    let letters = Array("abcdefghijklmnopqrstuvwxyz")
    return (0..<random.next(1...14)).map { _ in
        if !binding.isEmpty, random.next(1...4) == 1 {
            return binding[random.next(0...(binding.count - 1))] + (random.next(1...3) == 1 ? "," : "")
        }
        return String(repeating: letters[random.next(0...25)], count: random.next(1...30) == 1 ? 22 : random.next(1...5))
    }.joined(separator: " ")
}

/// A few words of each list (`VerseSplitter`'s), for the passages with binding words.
private let russianBinding = ["и", "в", "с", "на", "не", "что"], englishBinding = ["the", "of", "and", "to", "a", "with"]

/// Proverbs 9:1-n, n from 2 to 7; with `two`, a second language that now and then lacks a verse.
/// Language 1 is Russian (`ru`), language 2 English (`en`); with `binding`, their verses hold words
/// of their lists.
private func passage(seed: Int, two: Bool, binding: Bool = false) throws -> Passage {
    var random = Seeded(state: UInt64(seed + 1) &* 0x9E37_79B9)
    let count = random.next(2...7)
    let first = (0..<count).map { _ in verse(&random, binding: binding ? russianBinding : []) }
    let one = translation("one", name: "Пр", language: "ru", first)
    var sources = [one]
    if two {
        let second: [String?] = (0..<count).map { _ in
            random.next(1...6) == 1 ? nil : verse(&random, binding: binding ? englishBinding : [])
        }
        sources.append(translation("two", name: "Pr", language: "en", second))
    }
    return try PassageBuilder.passage(for: .verses(Book(code: "PRO")!, 9, 1, count), typedIn: one, from: sources)
}

/// Every passage the properties run over, with a name for the failure message.
private func cases() throws -> [(name: String, passage: Passage, input: SlidePlanInput)] {
    try (0..<40).flatMap { seed in
        try [false, true].flatMap { two in
            try [false, true].flatMap { binding in
                let passage = try passage(seed: seed, two: two, binding: binding)
                return [true, false].map { numbers in
                    ("seed \(seed), \(two ? 2 : 1) languages, \(binding ? "binding words, " : "")numbers \(numbers ? "on" : "off")",
                     passage, SlidePlanInput(mode: .fillSlides, showVerseNumbers: numbers))
                }
            }
        }
    }
}

private func words(_ text: String) -> [String] {
    text.split(separator: " ").map(String.init)
}

struct FillModePropertyTests {
    @Test func everyUnitsWordsAppearOnceAndInOrder() throws {
        for (name, passage, input) in try cases() {
            let slides = try SlidePlanner.plan(passage, input: input, boxes: boxes, measurer: measurer)
            #expect(unitsInOrder(slides) == passage.units.map(\.id), "\(name)")
            for (language, box) in ["v1", "v2"].prefix(passage.translations.count).enumerated() {
                let segments = slides.flatMap { $0.boxes[box]?.text.segments ?? [] }
                for unit in passage.units {
                    let planned = segments.filter { $0.unitID == unit.id }.flatMap { words($0.text) }
                    #expect(planned == unit.verses[language].flatMap { words($0.text) }, "\(name), \(unit.id.verse), \(box)")
                }
            }
        }
    }

    @Test func numbersStandOnlyWhereAVerseBegins() throws {
        for (name, passage, input) in try cases() {
            let slides = try SlidePlanner.plan(passage, input: input, boxes: boxes, measurer: measurer)
            for box in ["v1", "v2"].prefix(passage.translations.count) {
                let segments = slides.flatMap { $0.boxes[box]?.text.segments ?? [] }.filter { !$0.text.isEmpty }
                var seen: Set<VerseUnitID> = []
                for segment in segments {
                    let begins = segment.unitID.map { seen.insert($0).inserted } ?? false
                    #expect(segment.verseNumber == (input.showVerseNumbers && begins ? segment.unitID?.verse : nil), "\(name), \(box)")
                }
            }
        }
    }

    @Test func aBoxOverflowsOnlyWithAWordTooWideAlone() throws {
        for (name, passage, input) in try cases() {
            let slides = try SlidePlanner.plan(passage, input: input, boxes: boxes, measurer: measurer)
            for (index, slide) in slides.enumerated() {
                for issue in slide.issues where issue.kind == .overflow {
                    let drawn = slide.boxes[issue.boxID]?.text.segments.filter { !$0.text.isEmpty } ?? []
                    #expect(drawn.count == 1 && drawn.allSatisfy { words($0.text).count == 1 }, "\(name), slide \(index + 1)")
                }
            }
        }
    }

    @Test func everySlideButTheLastIsFilledUnlessThereIsAReason() throws {
        // Slide i is full when, in at least one language whose next slide begins with a word, that
        // word added to slide i's verse box (as the next slide writes it, with its number if any)
        // doesn't fit. A slide may stay unfilled for two reasons only, each checked from the same
        // inputs: the next slide begins a whole unit that `VerseSplitter.fill` doesn't cut after
        // this slide's text (a head or a rest would hold under 3 words), or the slide ends with a
        // head that is the largest share leaving every rest 3 words or more.
        for (name, passage, input) in try cases() {
            let slides = try SlidePlanner.plan(passage, input: input, boxes: boxes, measurer: measurer)
            let verseBoxes = ["v1", "v2"].prefix(passage.translations.count).map(box)
            for index in slides.indices.dropLast() {
                let next = slides[index + 1]
                let nextSegments = next.boxes.values.compactMap { $0.text.segments.first }
                if nextSegments.allSatisfy({ $0.part == nil || $0.part?.index == 1 }), next.unitIDs.first != slides[index].unitIDs.last {
                    let unit = try #require(passage.units.first { $0.id == next.unitIDs.first })
                    let cutsNothing = try FillExpectations.fillCutsNothing(
                        unit, after: slides[index], in: verseBoxes, languages: passage.translations.map(\.language),
                        numbers: input.showVerseNumbers, measurer: measurer)
                    #expect(cutsNothing, "\(name), slide \(index + 1) of \(slides.count): the next verse would be cut")
                    continue
                }
                if let last = slides[index].unitIDs.last, slides[index].boxes.values.contains(where: {
                    $0.text.segments.last.map { $0.unitID == last && $0.part?.index == 1 } ?? false
                }), let unit = passage.units.first(where: { $0.id == last }),
                   try FillExpectations.headIsTheLargestShare(
                       unit, on: slides[index], in: verseBoxes, languages: passage.translations.map(\.language),
                       numbers: input.showVerseNumbers, measurer: measurer) {
                    continue
                }
                let full = try ["v1", "v2"].prefix(passage.translations.count).contains { name in
                    guard let text = slides[index].boxes[name]?.text,
                          var next = slides[index + 1].boxes[name]?.text.segments.first, !next.text.isEmpty
                    else { return false }
                    next.text = words(next.text)[0]
                    return try !measurer.measure(BoxText(text.segments + [next]), in: box(name)).fits
                }
                #expect(full, "\(name), slide \(index + 1) of \(slides.count)")
            }
        }
    }

    @Test func everyHeadAndRestHoldsAtLeastThreeWords() throws {
        // A unit cut to fill a slide (its first part isn't its slide's first unit): in every
        // language with a verse, its head and its rest (all its later parts) hold 3 words or more.
        var heads = 0
        for (name, passage, input) in try cases() {
            let slides = try SlidePlanner.plan(passage, input: input, boxes: boxes, measurer: measurer)
            for unit in passage.units {
                guard let first = slides.firstIndex(where: { $0.unitIDs.contains(unit.id) }),
                      slides[first].unitIDs.first != unit.id,
                      slides[first].boxes.values.contains(where: { $0.text.segments.contains { $0.unitID == unit.id && $0.part != nil } })
                else { continue }
                heads += 1
                for box in ["v1", "v2"].prefix(passage.translations.count) {
                    let parts = slides.flatMap { $0.boxes[box]?.text.segments ?? [] }.filter { $0.unitID == unit.id }
                    let head = parts.filter { $0.part?.index == 1 }.flatMap { words($0.text) }.count
                    let rest = parts.filter { ($0.part?.index ?? 1) > 1 }.flatMap { words($0.text) }.count
                    guard head + rest > 0 else { continue }
                    #expect(head >= 3 && rest >= 3, "\(name), verse \(unit.id.verse), \(box): head \(head), rest \(rest)")
                }
            }
        }
        #expect(heads > 20, "only \(heads) heads: the property would prove little")
    }

    @Test func noHeadEndsOnABindingWord() throws {
        // A unit cut to fill a slide: in every language, its head's last word is not in that
        // language's list, or has punctuation after it.
        var heads = 0, bindingWordsCut = 0
        for (name, passage, input) in try cases() {
            let slides = try SlidePlanner.plan(passage, input: input, boxes: boxes, measurer: measurer)
            for unit in passage.units {
                guard let first = slides.firstIndex(where: { $0.unitIDs.contains(unit.id) }),
                      slides[first].unitIDs.first != unit.id else { continue }
                for (language, box) in ["v1", "v2"].prefix(passage.translations.count).enumerated() {
                    let parts = slides.flatMap { $0.boxes[box]?.text.segments ?? [] }.filter { $0.unitID == unit.id && $0.part != nil }
                    guard let head = parts.first(where: { $0.part?.index == 1 }), let last = words(head.text).last else { continue }
                    heads += 1
                    let code = passage.translations[language].language
                    #expect(!VerseSplitter.binds(last, language: code), "\(name), verse \(unit.id.verse), \(box)")
                    // The rest begins with a binding word: a cut the rule moved.
                    if let rest = parts.first(where: { $0.part?.index == 2 }), let word = words(rest.text).first,
                       VerseSplitter.binds(word, language: code) {
                        bindingWordsCut += 1
                    }
                }
            }
        }
        #expect(heads > 40 && bindingWordsCut > 5, "\(heads) heads, \(bindingWordsCut) rests begin with a binding word: the property would prove little")
    }

    @Test func labelsNameEveryUnitASlideHoldsAPartOf() throws {
        for (name, passage, input) in try cases() {
            let slides = try SlidePlanner.plan(passage, input: input, boxes: boxes, measurer: measurer)
            for slide in slides {
                let verses = slide.unitIDs.map(\.verse)
                let expected = verses.first == verses.last ? "Пр 9:\(verses[0])" : "Пр 9:\(verses[0])-\(verses[verses.count - 1])"
                #expect(slide.label == expected, "\(name)")
                #expect(slide.boxes["r1"]?.text == BoxText(plain: expected), "\(name)")
            }
        }
    }

    @Test func modeLastNamesThePassageOnTheLastSlideOnly() throws {
        for (name, passage, var input) in try cases() {
            input.referenceMode = .last
            let slides = try SlidePlanner.plan(passage, input: input, boxes: boxes, measurer: measurer)
            let whole = BoxText(plain: "Пр 9:1-\(passage.units.count)")
            #expect(slides.map { $0.boxes["r1"]?.text } == Array(repeating: .empty, count: slides.count - 1) + [whole], "\(name)")
        }
    }

    @Test func everyVerseBoxHoldingAPartIsMarkedSplit() throws {
        for (name, passage, input) in try cases() {
            let slides = try SlidePlanner.plan(passage, input: input, boxes: boxes, measurer: measurer)
            for slide in slides {
                for box in ["v1", "v2"].prefix(passage.translations.count) {
                    let holdsAPart = slide.boxes[box]?.text.segments.contains { $0.part != nil } ?? false
                    #expect(slide.issues.contains(SlideIssue(kind: .split, boxID: box)) == holdsAPart, "\(name), \(box)")
                }
            }
        }
    }
}
