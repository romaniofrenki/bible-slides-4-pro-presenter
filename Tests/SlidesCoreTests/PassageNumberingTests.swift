import CoreGraphics
import Testing
import TestSupport
@testable import SlidesCore

private func book(_ code: String) -> Book { Book(code: code)! }
private func at(_ code: String, _ chapter: Int, _ verse: Int) -> VerseLocation {
    VerseLocation(book: book(code), chapter: chapter, verse: verse)
}
private func whole(_ code: String, _ chapter: Int) -> Reference {
    Reference(book: book(code), spans: [Reference.Span(start: .init(chapter: chapter, verse: nil),
                                                      end: .init(chapter: chapter, verse: nil))])
}

/// Made-up texts only: `"<tag> c:v"` for verses 1...last, the title at verse 0.
private func chapter(_ tag: String, _ number: Int, last: Int, title: String? = nil) -> [String?] {
    [title] + (1...last).map { "\(tag) \(number):\($0)" }
}

private func info(_ id: String, _ scheme: String, _ corrections: [Numbering.Correction] = []) -> TranslationInfo {
    TranslationInfo(id: id, name: id, shortName: id, language: "ru",
                    numbering: Numbering(scheme: scheme, corrections: corrections))
}

/// Made-up tables. Scheme `a` numbers Psalm 22 as the common 23; its John 3:16 is the common 16
/// and 17; its Proverbs 9:1 and 9:2 are both the common 9:1, and its 8:5 has no counterpart.
/// Scheme `c` numbers like the common numbering.
private let tables = [
    NumberingTable(scheme: "a", pairs: [
        .init(from: "PRO 8:5", to: []),
        .init(from: "PRO 9:1-2", to: ["PRO 9:1"]),
        .init(from: "PRO 9:3-10", to: ["PRO 9:2-9"]),
        .init(from: "PSA 22:0-6", to: ["PSA 23:0-6"]),
        .init(from: "JHN 3:16", to: ["JHN 3:16-17"]),
        .init(from: "JHN 3:17-20", to: ["JHN 3:18-21"]),
    ]),
    NumberingTable(scheme: "c", pairs: []),
]

/// In scheme `a`: Proverbs 8–9, Psalm 22 (titled), John 3 (20 verses).
private let one = TranslationData(info: info("one", "a"), books: [
    .init(code: "PRO", name: "Пр", chapters: (1...7).map { chapter("П", $0, last: 5) }
        + [chapter("П", 8, last: 6), chapter("П", 9, last: 10)]),
    .init(code: "PSA", name: "Пс", chapters: (1...21).map { chapter("Пс", $0, last: 5) }
        + [chapter("Пс", 22, last: 6, title: "Песнь.")]),
    .init(code: "JHN", name: "Ин", chapters: [chapter("И", 1, last: 5), chapter("И", 2, last: 5), chapter("И", 3, last: 20)]),
])

/// In scheme `c`: the same books, numbered like the common numbering.
private let two = TranslationData(info: info("two", "c"), books: [
    .init(code: "PRO", name: "Pr", chapters: (1...7).map { chapter("P", $0, last: 5) }
        + [chapter("P", 8, last: 6), chapter("P", 9, last: 9)]),
    .init(code: "PSA", name: "Ps", chapters: (1...22).map { chapter("Ps", $0, last: 5) }
        + [chapter("Ps", 23, last: 6, title: "Song.")]),
    .init(code: "JHN", name: "Jn", chapters: [chapter("J", 1, last: 5), chapter("J", 2, last: 5), chapter("J", 3, last: 21)]),
])

private func build(_ reference: Reference, typedIn: TranslationData = one,
                   from sources: [TranslationData] = [one, two]) throws(PassageError) -> Passage {
    try PassageBuilder.passage(for: reference, typedIn: typedIn, from: sources, tables: tables)
}

private func side(_ passage: Passage, _ index: Int) -> [[VerseLocation]] {
    passage.units.map { $0.verses[index].map(\.location) }
}

struct PassageNumberingTests {
    @Test func numberingsShiftedByAChapterLineUp() throws {
        let passage = try build(whole("PSA", 22))
        #expect(passage.typedIn == one.info)
        #expect(side(passage, 0) == (0...6).map { [at("PSA", 22, $0)] })
        #expect(side(passage, 1) == (0...6).map { [at("PSA", 23, $0)] })
        #expect(passage.units.map(\.id) == (0...6).map { VerseUnitID(translationID: "one", location: at("PSA", 22, $0)) })
        #expect(passage.units[1].verses[1][0].text == "Ps 23:1")
    }

    @Test func eachTranslationsReferenceTextHasItsOwnNumbers() throws {
        let passage = try build(.verses(book("PSA"), 22, 1, 2))
        #expect(passage.referenceText(translation: 0) == "Пс 22:1-2")
        #expect(passage.referenceText(translation: 1) == "Ps 23:1-2")
    }

    @Test func aVerseWithTwoTargetsHasBothOnThatSide() throws {
        let passage = try build(.verses(book("JHN"), 3, 15, 17))
        #expect(side(passage, 1) == [[at("JHN", 3, 15)], [at("JHN", 3, 16), at("JHN", 3, 17)], [at("JHN", 3, 18)]])
    }

    @Test func aTargetTwoVersesShareGoesWithTheFirst() throws {
        let passage = try build(.verses(book("PRO"), 9, 1, 3))
        #expect(side(passage, 0) == [[at("PRO", 9, 1)], [at("PRO", 9, 2)], [at("PRO", 9, 3)]])
        #expect(side(passage, 1) == [[at("PRO", 9, 1)], [], [at("PRO", 9, 2)]])

        let box = { (name: String) in
            Box(id: name, name: name, frame: CGRect(x: 0, y: 0, width: 100, height: 100),
                style: BoxStyle(fontName: "Fake", fontSize: 10))
        }
        let boxes: [Slot: Box] = [
            Slot(role: .verse, language: .first): box("v1"), Slot(role: .reference, language: .first): box("r1"),
            Slot(role: .verse, language: .second): box("v2"), Slot(role: .reference, language: .second): box("r2"),
        ]
        let slides = try SlidePlanner.plan(passage, input: SlidePlanInput(mode: .onePerVerse), boxes: boxes,
                                           measurer: FakeMeasurer(charactersPerLine: 100, linesPerBox: 10))
        #expect(slides.map(\.issues) == [[], [SlideIssue(kind: .noCounterpart, boxID: "v2")], []])
    }

    @Test func aVerseWithNoTargetAnywhereGivesNoUnit() throws {
        let passage = try build(.verses(book("PRO"), 8, 4, 6), from: [two])
        #expect(passage.units.map(\.id) == [4, 6].map { VerseUnitID(translationID: "one", location: at("PRO", 8, $0)) })
        #expect(side(passage, 0) == [[at("PRO", 8, 4)], [at("PRO", 8, 6)]])
    }

    @Test func aTypedInTranslationThatIsNotShown() throws {
        // Typed in `two`'s numbering, shown in `one` only.
        let passage = try build(whole("PSA", 23), typedIn: two, from: [one])
        #expect(passage.typedIn == two.info)
        #expect(passage.translations == [one.info])
        #expect(passage.units.map(\.id) == (0...6).map { VerseUnitID(translationID: "two", location: at("PSA", 23, $0)) })
        #expect(side(passage, 0) == (0...6).map { [at("PSA", 22, $0)] })
        #expect(passage.unitID(chapter: 23, verse: 2) == VerseUnitID(translationID: "two", location: at("PSA", 23, 2)))
        #expect(passage.unitID(chapter: nil, verse: 2) == VerseUnitID(translationID: "two", location: at("PSA", 23, 2)))
        #expect(passage.unitID(chapter: 22, verse: 2) == nil)
    }

    @Test func whetherNumbersDiffer() throws {
        #expect(try build(.verses(book("JHN"), 3, 1, 3)).numbersDiffer == false)
        #expect(try build(.verses(book("PSA"), 22, 1)).numbersDiffer == true)
        #expect(try build(.verses(book("JHN"), 3, 1), from: [one]).numbersDiffer == false)
        // Two targets where one is the typed-in verse's own number still differ.
        #expect(try build(.verses(book("JHN"), 3, 16)).numbersDiffer == true)
    }

    @Test func aNumberingWithoutATableIsATypedError() {
        let other = TranslationData(info: info("other", "zz"), books: two.books)
        #expect(throws: PassageError.noNumberingTable(translation: "other", scheme: "zz")) {
            try build(.verses(book("PRO"), 9, 1), from: [one, other])
        }
        let typedInWithout = TranslationData(info: info("other", "zz"), books: one.books)
        #expect(throws: PassageError.noNumberingTable(translation: "two", scheme: "zz")) {
            try build(.verses(book("PRO"), 9, 1), typedIn: typedInWithout, from: [two])
        }
    }

    @Test func aCorrectionThatCantBeReadIsATypedError() {
        let broken = TranslationData(info: info("broken", "c", [.init(from: "PRO 9", to: nil)]), books: two.books)
        #expect(throws: PassageError.badNumbering(translation: "broken", entry: "PRO 9")) {
            try build(.verses(book("PRO"), 9, 1), from: [one, broken])
        }
    }
}

/// With the bundled data: locations and names only, no text.
private let synodal = Result { try BundledTranslations.load("russyn") }
private let kjv = Result { try BundledTranslations.load("kjv") }

struct PassageNumberingBundledTests {
    private func build(_ reference: Reference) throws -> Passage {
        let (russyn, kjv) = (try synodal.get(), try kjv.get())
        return try PassageBuilder.passage(for: reference, typedIn: russyn, from: [russyn, kjv])
    }

    @Test func psalm22LinesUpWithTheKJVsPsalm23() throws {
        let passage = try build(whole("PSA", 22))
        #expect(passage.units.count == 7)
        #expect(side(passage, 0) == (0...6).map { [at("PSA", 22, $0)] })
        #expect(side(passage, 1) == (0...6).map { [at("PSA", 23, $0)] })
        #expect(passage.numbersDiffer)
        #expect(passage.referenceText(forUnits: 1..<3, translation: 0) == "Псалом 22:1-2")
        #expect(passage.referenceText(forUnits: 1..<3, translation: 1) == "Psalm 23:1-2")
    }

    @Test func psalm50sTitleIsTwoSynodalVerses() throws {
        // The KJV's title 51:0 holds the Synodal's 50:1 and 50:2: it goes with the first.
        let passage = try build(.verses(book("PSA"), 50, 1, 3))
        #expect(side(passage, 0) == [[at("PSA", 50, 1)], [at("PSA", 50, 2)], [at("PSA", 50, 3)]])
        #expect(side(passage, 1) == [[at("PSA", 51, 0)], [], [at("PSA", 51, 1)]])
    }

    @Test func john316DoesNotDiffer() throws {
        #expect(try build(.verses(book("JHN"), 3, 16)).numbersDiffer == false)
    }
}
