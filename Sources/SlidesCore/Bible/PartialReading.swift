/// How far one entry's text has got, read by the same steps `ReferenceParser.parse` takes: the
/// name, its books, the chapter, the verses, and why it isn't a reference yet when that isn't just
/// the next thing still to type. `ReferenceParser.partialReading(of:)` gives it.
///
/// Offsets are in the text as given, in characters, counting any spaces around the entry and
/// invisible characters the parser drops.
public struct PartialReading: Equatable, Sendable {
    /// What the text is waiting for.
    public enum Stage: Equatable, Sendable {
        /// A book: the name is no book or several (`books`), or nothing is typed.
        case name
        /// The chapter: the name is one book, and no chapter is read yet.
        case chapter
        /// The verse or the range: the chapter is read, and the text is no reference yet.
        case verse
        /// `parse` reads the text as one reference: `books`, `chapter` and `verses` are it.
        case complete
    }

    /// The text before the numbers, trimmed, as typed: empty when there is none.
    public var name: String
    public var nameRange: Range<Int>
    /// What `BookNames.match` gives for the name as it stands, with a list marker's two readings
    /// (`1. Ин`: John or 1 John), as the parser looks it up. `.notFound` for an empty name.
    public var books: BookNames.Match
    public var chapter: Int?
    /// The verse or the range within `chapter`, as far as they were read: never a backwards range,
    /// and only the first verse or range of a form not read yet (`3:16,18`, `3:16-4:2`).
    public var verses: ClosedRange<Int>?
    /// Where the numbers that were read are, up to where the reading of them stopped; nil when
    /// the text has none.
    public var numbersRange: Range<Int>?
    public var stage: Stage
    /// Why the text isn't a reference, when the stage alone doesn't say: what `parse` gives for
    /// it (a form not read yet, numbers that are no form, text after the numbers), with `at` moved
    /// into the text as given; a second entry, after a `;` or a line break, is text after the first.
    /// Otherwise nil: when the text is a reference, when it only stops before the next number to
    /// type (`Ин`, `Ин 3`, `Ин 3:`, `Ин 3:16-`), and when the name is no single book (`books` says why).
    public var problem: ParsedEntry.Outcome?
    /// The items of the numbers before the last one, each as the span it reads as, in order
    /// (`3:16,18-20`: 3:16). Empty for one item.
    public var itemsBefore: [Reference.Span]
    /// The last item of the numbers, the one being typed, as far as it was read (`3:16,18-20`: the
    /// `18-20`); nil when the text has no numbers.
    public var lastItem: Item?

    /// One item of the numbers as far as it was read.
    public struct Item: Equatable, Sendable {
        /// What an item that isn't finished waits for.
        public enum Waiting: Equatable, Sendable {
            /// A verse of `chapter`, after its `:` (`3:`, `3:16-4:`).
            case verse(chapter: Int)
            /// The range's end, after its `-` (`3:16-`, `22-`).
            case end
        }

        /// Where it is in the text, up to where the reading stopped; empty where the next item
        /// will be, when nothing of it is typed yet (`3:16,`).
        public var range: Range<Int>
        /// The chapter a bare number in it is a verse of: the one the item before it ended in, once
        /// a `:` was read (`3:16,18`: 3); nil for the first item and after whole chapters.
        public var chapterBefore: Int?
        /// Its first point, once read: a point without a verse is a chapter.
        public var start: Reference.Point?
        /// Its range's end, once read; never one that runs backwards (`3:18-16`, and `3:16-4`, which
        /// is verse 4 of chapter 3).
        public var end: Reference.Point?
        public var waiting: Waiting?

        public init(range: Range<Int>, chapterBefore: Int?, start: Reference.Point?, end: Reference.Point?,
                    waiting: Waiting?) {
            self.range = range
            self.chapterBefore = chapterBefore
            self.start = start
            self.end = end
            self.waiting = waiting
        }

        /// The span it reads as, once nothing of it is waiting: from `start` to `end`, or `start` alone.
        public var span: Reference.Span? {
            guard waiting == nil, let start else { return nil }
            return Reference.Span(start: start, end: end ?? start)
        }
    }

    public init(name: String, nameRange: Range<Int>, books: BookNames.Match, chapter: Int?,
                verses: ClosedRange<Int>?, numbersRange: Range<Int>?, stage: Stage, problem: ParsedEntry.Outcome?,
                itemsBefore: [Reference.Span], lastItem: Item?) {
        self.name = name
        self.nameRange = nameRange
        self.books = books
        self.chapter = chapter
        self.verses = verses
        self.numbersRange = numbersRange
        self.stage = stage
        self.problem = problem
        self.itemsBefore = itemsBefore
        self.lastItem = lastItem
    }

    /// A reading of one item, the one `chapter` and `verses` describe, in `numbersRange`, with
    /// nothing waiting.
    public init(name: String, nameRange: Range<Int>, books: BookNames.Match, chapter: Int?,
                verses: ClosedRange<Int>?, numbersRange: Range<Int>?, stage: Stage, problem: ParsedEntry.Outcome?) {
        let item: Item? = if let chapter, let numbersRange {
            Item(range: numbersRange, chapterBefore: nil, start: Reference.Point(chapter: chapter, verse: verses?.lowerBound),
                 end: verses.flatMap { $0.count > 1 ? Reference.Point(chapter: chapter, verse: $0.upperBound) : nil },
                 waiting: nil)
        } else {
            nil
        }
        self.init(name: name, nameRange: nameRange, books: books, chapter: chapter, verses: verses,
                  numbersRange: numbersRange, stage: stage, problem: problem, itemsBefore: [], lastItem: item)
    }
}
