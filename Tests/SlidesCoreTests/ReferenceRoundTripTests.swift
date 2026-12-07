import Testing
import SlidesCore

private func book(_ code: String) -> Book { Book(code: code)! }
private func at(_ code: String, _ chapter: Int, _ verse: Int) -> VerseLocation {
    VerseLocation(book: book(code), chapter: chapter, verse: verse)
}
private func run(_ code: String, _ chapter: Int, _ verses: ClosedRange<Int>) -> [VerseLocation] {
    verses.map { at(code, chapter, $0) }
}

/// A chapter of made-up texts, verses 1...last, with a title at verse 0 when `titled`.
private func chapter(_ number: Int, last: Int, titled: Bool = false) -> [String?] {
    [titled ? "title \(number)" : nil] + (1...last).map { "text \(number):\($0)" }
}

private let info = TranslationInfo(id: "typed", name: "typed", shortName: "typed", language: "ru",
                                   numbering: Numbering(scheme: "rsc", corrections: []))

/// A made-up translation, not Bible text, with the chapters the reference text's table uses:
/// Proverbs 1–9, John 1–4 (36 verses each), Matthew 1–7 (5 has 48, 6 has 34), Psalms 1–23
/// (22 and 23 titled, 6 verses each).
private let typedIn = TranslationData(info: info, books: [
    .init(code: "PRO", name: "Притчи", chapters: (1...9).map { chapter($0, last: 18) }),
    .init(code: "JHN", name: "Иоанна", chapters: (1...4).map { chapter($0, last: 36) }),
    .init(code: "MAT", name: "Матфея", chapters: (1...7).map { chapter($0, last: [5: 48, 6: 34][$0] ?? 20) }),
    .init(code: "PSA", name: "Псалом", chapters: (1...23).map { chapter($0, last: $0 >= 22 ? 6 : 10, titled: $0 >= 22) }),
])

/// The parser with the translation's own book names, as the command-line tool and the app read a list.
private let parser = ReferenceParser(names: BookNames.standard.adding(typedIn))

/// A passage of the typed-in translation with one unit per location, as the passage builder
/// would line it up.
private func passage(_ locations: [VerseLocation]) -> Passage {
    let book = locations[0].book
    return Passage(
        reference: .verses(book, locations[0].chapter, max(locations[0].verse, 1)), typedIn: info, translations: [info],
        bookNames: [typedIn.bookName(book)!], verseCounts: [typedIn.verseCounts(in: book)],
        units: locations.map { location in
            VerseUnit(id: VerseUnitID(translationID: info.id, location: location),
                      verses: [[VerseUnit.Verse(location: location, text: typedIn.text(at: location)!)]])
        })
}

/// The text read back as one reference and built again in the typed-in translation: its verses.
private func readBack(_ text: String) throws -> [VerseLocation]? {
    let entries = parser.parse(text)
    guard entries.count == 1, case .reference(let reference) = entries[0].outcome else { return nil }
    return try PassageBuilder.passage(for: reference, typedIn: typedIn, from: [typedIn]).units.map(\.id)
        .map { VerseLocation(book: Book(number: $0.book)!, chapter: $0.chapter, verse: $0.verse) }
}

/// One row of the reference text's table (docs/system/bible.md, §The reference text): the verses
/// of a run, the text the passage writes for them, and the verses that text reads back as.
private struct Row: CustomTestStringConvertible, Sendable {
    let run: String
    let verses: [VerseLocation]
    let text: String
    /// The numbered verses of `verses`, unless the row is one of the stated exceptions.
    let readsBackAs: [VerseLocation]

    init(_ run: String, _ verses: [VerseLocation], _ text: String, readsBackAs: [VerseLocation]? = nil) {
        self.run = run
        self.verses = verses
        self.text = text
        self.readsBackAs = readsBackAs ?? verses.filter { $0.verse != 0 }
    }

    var testDescription: String { "\(run): \(text)" }
}

/// The reference text of the translation a list is typed in reads back as the same numbered
/// verses (IN-3): a group's name pasted into a list gives the group's verses.
struct ReferenceRoundTripTests {
    private static let rows: [Row] = [
        Row("one verse", [at("PRO", 9, 1)], "Притчи 9:1"),
        Row("verses in a row", run("PRO", 9, 1...6), "Притчи 9:1-6"),
        Row("with a verse skipped", [at("JHN", 3, 16), at("JHN", 3, 18)], "Иоанна 3:16,18"),
        Row("a list", run("JHN", 3, 16...18) + [at("JHN", 3, 20)], "Иоанна 3:16-18,20"),
        Row("across a chapter end", [at("MAT", 5, 48)] + run("MAT", 6, 1...4), "Матфея 5:48-6:4"),
        // The exception's first half: a title inside a run across chapters reads back.
        Row("across a chapter end, through a title", [at("PSA", 22, 6), at("PSA", 23, 0), at("PSA", 23, 1)],
            "Псалом 22:6-23:1", readsBackAs: [at("PSA", 22, 6), at("PSA", 23, 0), at("PSA", 23, 1)]),
        Row("verses skipped at a chapter end", [at("JHN", 3, 16), at("JHN", 4, 1)], "Иоанна 3:16,4:1"),
        Row("verses skipped at a chapter end, a run", run("MAT", 5, 1...47) + [at("MAT", 6, 1)], "Матфея 5:1-47,6:1"),
        Row("a list across chapters",
            [at("MAT", 5, 3)] + run("MAT", 5, 5...48) + run("MAT", 6, 1...2) + [at("MAT", 6, 4)], "Матфея 5:3,5:5-6:2,6:4"),
        Row("a list across chapters, apart", [at("MAT", 5, 3), at("MAT", 7, 1), at("MAT", 7, 2), at("MAT", 7, 5)],
            "Матфея 5:3,7:1-2,5"),
        Row("a whole chapter", run("PSA", 1, 1...10), "Псалом 1:1-10"),
        // The exception's second half: a run that starts or ends at a title reads back without it.
        Row("a whole chapter with a title", run("PSA", 22, 0...6), "Псалом 22:1-6"),
        Row("a run that starts with a Psalm title", run("PSA", 22, 0...2), "Псалом 22:1-2"),
        Row("a run that ends at a Psalm title", run("PSA", 22, 5...6) + [at("PSA", 23, 0)], "Псалом 22:5-6"),
        // ... and a title alone reads back as its whole Psalm.
        Row("a Psalm title alone", [at("PSA", 22, 0)], "Псалом 22", readsBackAs: run("PSA", 22, 0...6)),
        Row("Psalm titles alone in several chapters", [at("PSA", 22, 0), at("PSA", 23, 0)], "Псалом 22",
            readsBackAs: run("PSA", 22, 0...6)),
    ]

    @Test(arguments: rows)
    private func readsBackAsTheSameVerses(row: Row) throws {
        let text = passage(row.verses).referenceText(translation: 0)
        #expect(text == row.text)
        #expect(try readBack(text) == row.readsBackAs)
    }

    /// The table's last row: no verse of the translation in the run gives an empty text, which
    /// is no entry at all.
    @Test func anEmptyTextIsNoEntry() {
        #expect(parser.parse("").isEmpty)
    }
}
