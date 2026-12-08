/// What one entry of the pasted list asks for: a book and one or more verse spans.
///
/// Each item the parser reads is one span: a verse or a range (`3:16`, `3:16-18`), a range across
/// chapters (`3:16-4:2`), a whole chapter or chapters (points without a verse: `22`, `22-23`); a
/// list (`3:16,18`) is several spans.
/// Whether the chapters and verses exist is a translation's question, not the reference's.
public struct Reference: Equatable, Sendable {
    /// A chapter and, usually, a verse. Without a verse it means the chapter's start when it starts
    /// a span (its title, where it has one) and the chapter's end when it ends one.
    public struct Point: Equatable, Sendable {
        public var chapter: Int
        public var verse: Int?

        public init(chapter: Int, verse: Int?) {
            self.chapter = chapter
            self.verse = verse
        }
    }

    /// From `start` to `end`, both included. It may cross chapters.
    public struct Span: Equatable, Sendable {
        public var start: Point
        public var end: Point

        public init(start: Point, end: Point) {
            self.start = start
            self.end = end
        }
    }

    public var book: Book
    /// At least one, in the order they were written.
    public var spans: [Span]

    public init(book: Book, spans: [Span]) {
        precondition(!spans.isEmpty, "A reference has at least one span.")
        self.book = book
        self.spans = spans
    }

    /// `verses(john, 3, 16)` is `Ин 3:16`; `verses(john, 3, 16, 18)` is `Ин 3:16-18`.
    public static func verses(_ book: Book, _ chapter: Int, _ from: Int, _ to: Int? = nil) -> Reference {
        Reference(book: book, spans: [Span(start: Point(chapter: chapter, verse: from),
                                           end: Point(chapter: chapter, verse: to ?? from))])
    }
}
