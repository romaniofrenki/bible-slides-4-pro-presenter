/// What one entry of the pasted list asks for: a book and one or more verse spans.
///
/// The parser reads `CH:V` and `CH:V-V` today; the model already holds what IN-3 will read:
/// spans that cross chapters, whole chapters (a point without a verse) and verse lists (several spans).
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
