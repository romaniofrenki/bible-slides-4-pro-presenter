import OnlineSources
import SlidesCore

/// A made-up Bible for the online tests, in code: three books of invented words, a Psalm with a
/// title, a missing verse, a chapter of 30 verses and a book whose abbreviation has a dot; and the
/// made-up listing it is on, over two pages. Each provider's test fixture serves it in its own
/// service's shape; `ProviderContract` checks the library reads it back. No real Bible text.
public enum OnlineFixtureBible {
    /// One made-up book.
    public struct BookText: Sendable {
        public var book: Book
        /// The name the app shows: what a provider's index gives for the book.
        public var name: String
        /// The book's long title, as a service may give it beside the abbreviation.
        public var title: String
        /// The book's abbreviation as a service writes it; `1 Sal.` has a dot (and its `name` is
        /// its `title`).
        public var abbreviation: String
        /// `chapters[c - 1]`: chapter c's verses by number, verse 0 its title; a missing verse has
        /// no entry.
        public var chapters: [[Int: String]]

        /// Each chapter's last verse number, chapter 1 first.
        public var verseCounts: [Int] { chapters.map { $0.keys.max() ?? 0 } }
    }

    /// The made-up Bible's ID in its service.
    public static let id = "7"

    /// The made-up Bible's listing.
    public static let listing = OnlineListing(
        id: id, name: "Made-up Version", abbreviation: "MUV", language: "en",
        attribution: "© Made-up Society. Invented words only."
    )

    /// Every translation listed, over two pages; the made-up Bible is on the first, and only it is served.
    public static let pages: [[OnlineListing]] = [
        [listing, OnlineListing(id: "8", name: "Second Made-up", abbreviation: "SMU", language: "en", attribution: nil)],
        [OnlineListing(id: "9", name: "Third Made-up", abbreviation: "TMU", language: "en", attribution: "© Nobody")],
    ]

    /// Psalm 1's title, verse 0.
    public static let psalmTitle = VerseLocation(book: Book(code: "PSA")!, chapter: 1, verse: 0)
    /// The verse `Primo Saluvan` 1 lacks (verse 3 of 4).
    public static let missingVerse = VerseLocation(book: Book(code: "1SA")!, chapter: 1, verse: 3)
    /// Psalm 2, of 30 verses.
    public static let longChapter = (book: Book(code: "PSA")!, chapter: 2)

    public static let books: [BookText] = [
        BookText(book: Book(code: "GEN")!, name: "Orvane", title: "Liber Orvane", abbreviation: "Orvane",
                 chapters: [verses(1, 1...5), verses(1, 1...3, chapter: 2)]),
        BookText(book: Book(code: "1SA")!, name: "Primo Saluvan", title: "Primo Saluvan", abbreviation: "1 Sal.",
                 chapters: [verses(9, [1, 2, 4])]),
        BookText(book: Book(code: "PSA")!, name: "Tehvel", title: "Liber Tehvel", abbreviation: "Tehvel",
                 chapters: [verses(19, 1...4).merging([0: "Tehvel ana Doren, kelo mibe."]) { $1 },
                            verses(19, 1...30, chapter: 2)]),
    ]

    /// The made-up text at `location`; nil for a missing verse, a chapter's absent title, or
    /// anything outside the made-up Bible.
    public static func text(at location: VerseLocation) -> String? {
        guard let book = books.first(where: { $0.book == location.book }),
              book.chapters.indices.contains(location.chapter - 1)
        else { return nil }
        return book.chapters[location.chapter - 1][location.verse]
    }

    /// Every verse 0 up to each chapter's last verse, missing ones included.
    public static var locations: Set<VerseLocation> {
        Set(books.flatMap { book in
            book.chapters.indices.flatMap { index in
                (0...book.verseCounts[index]).map { VerseLocation(book: book.book, chapter: index + 1, verse: $0) }
            }
        })
    }

    private static let words = ["kelo", "vesh", "ana", "toru", "mibe", "sal", "doren", "pira", "uvel", "zan"]

    /// Invented words, different at every place: `Vesh toru pira, 2:3.`
    private static func verses(_ seed: Int, _ numbers: some Sequence<Int>, chapter: Int = 1) -> [Int: String] {
        Dictionary(uniqueKeysWithValues: numbers.map { verse in
            let first = words[(seed + verse) % words.count]
            let line = "\(first.prefix(1).uppercased())\(first.dropFirst()) \(words[(seed + chapter * 3) % words.count]) "
                + "\(words[(verse * 7) % words.count]), \(chapter):\(verse)."
            return (verse, line)
        })
    }
}
