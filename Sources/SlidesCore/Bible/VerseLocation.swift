/// A book, a chapter and a verse, in one translation's numbering.
/// Verse 0 is a Psalm's title, where the translation keeps it outside the numbered verses.
/// Ordered by book, then chapter, then verse.
public struct VerseLocation: Hashable, Sendable, Codable, Comparable {
    public var book: Book
    public var chapter: Int
    public var verse: Int

    public init(book: Book, chapter: Int, verse: Int) {
        self.book = book
        self.chapter = chapter
        self.verse = verse
    }

    public static func < (lhs: VerseLocation, rhs: VerseLocation) -> Bool {
        (lhs.book.number, lhs.chapter, lhs.verse) < (rhs.book.number, rhs.chapter, rhs.verse)
    }
}
