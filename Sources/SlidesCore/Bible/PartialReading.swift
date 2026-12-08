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

    public init(name: String, nameRange: Range<Int>, books: BookNames.Match, chapter: Int?,
                verses: ClosedRange<Int>?, numbersRange: Range<Int>?, stage: Stage, problem: ParsedEntry.Outcome?) {
        self.name = name
        self.nameRange = nameRange
        self.books = books
        self.chapter = chapter
        self.verses = verses
        self.numbersRange = numbersRange
        self.stage = stage
        self.problem = problem
    }
}
