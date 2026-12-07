import Foundation

/// One scheme's pairs to the common numbering the tables share. A verse it doesn't list has the
/// same number there. The bundled tables are `Resources/numbering/<scheme>.json` (CC BY-SA 4.0,
/// see the `NOTICE.md` next to them); they hold verse locations only, never verse counts.
public struct NumberingTable: Equatable, Sendable, Codable {
    public struct Pair: Equatable, Sendable, Codable {
        /// The scheme's verses, in the tables' notation: `PSA 22:0-6`, `3JN 1:15`.
        public var from: String
        /// The common numbering's verses, each `BOOK C:V` or `BOOK C:V-V`; several targets, also in
        /// another chapter. Empty: no counterpart.
        public var to: [String]

        public init(from: String, to: [String]) {
            self.from = from
            self.to = to
        }
    }

    public var scheme: String
    public var pairs: [Pair]

    public init(scheme: String, pairs: [Pair]) {
        self.scheme = scheme
        self.pairs = pairs
    }

    /// The bundled table of this scheme; nil for a scheme without one. Read once.
    public static func bundled(_ scheme: String) -> NumberingTable? { bundledTables[scheme] }

    private static let bundledTables: [String: NumberingTable] = {
        let urls = ResourceBundle.bundle?.urls(forResourcesWithExtension: "json", subdirectory: "Resources/numbering") ?? []
        let tables = urls.compactMap { url in
            (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(NumberingTable.self, from: $0) }
        }
        return Dictionary(tables.map { ($0.scheme, $0) }, uniquingKeysWith: { first, _ in first })
    }()
}

/// Verses of one chapter in the tables' notation: `BOOK C:V` or `BOOK C:V-V`, with one of the 66
/// books' codes. A range never crosses a chapter's end: that would need the chapter's length, and
/// lengths never come from a table.
struct VerseRange: Equatable {
    var book: Book
    var chapter: Int
    var verses: ClosedRange<Int>

    init(book: Book, chapter: Int, verses: ClosedRange<Int>) {
        self.book = book
        self.chapter = chapter
        self.verses = verses
    }

    init?(_ text: String) {
        let parts = text.split(separator: " ", omittingEmptySubsequences: false)
        guard parts.count == 2, let book = Book(code: String(parts[0])) else { return nil }
        let numbers = parts[1].split(separator: ":", omittingEmptySubsequences: false)
        guard numbers.count == 2, let chapter = Self.number(numbers[0]), chapter >= 1 else { return nil }
        let verses = numbers[1].split(separator: "-", omittingEmptySubsequences: false)
        guard (1...2).contains(verses.count), let first = Self.number(verses[0]),
              let last = verses.count == 2 ? Self.number(verses[1]) : first, first <= last else { return nil }
        self.init(book: book, chapter: chapter, verses: first...last)
    }

    /// A comma list of ranges (`REV 12:18,REV 13:1`); nil when any of them can't be read.
    static func list(_ text: String) -> [VerseRange]? {
        var ranges: [VerseRange] = []
        for part in text.split(separator: ",", omittingEmptySubsequences: false) {
            guard let range = VerseRange(part.trimmingCharacters(in: .whitespaces)) else { return nil }
            ranges.append(range)
        }
        return ranges
    }

    var locations: [VerseLocation] {
        verses.map { VerseLocation(book: book, chapter: chapter, verse: $0) }
    }

    /// ASCII digits only.
    private static func number(_ text: Substring) -> Int? {
        guard !text.isEmpty, text.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        return Int(text)
    }
}
