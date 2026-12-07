/// One entry of the pasted list as the parser read it. No entry is ever dropped: one that is not
/// a reference keeps its text and says why.
public struct ParsedEntry: Equatable, Sendable {
    /// Why an entry is not a reference.
    public enum Problem: Equatable, Sendable {
        /// A name with no digit after it (`Ин`).
        case noNumbers
        /// A form IN-3 will read and this version doesn't yet: `3`, `3:16,18`, `3:16-4:2`, `3-4`.
        case unsupportedForm
        /// Numbers that are no reference form: `3:`, `3:16-`, a zero, a backwards range, a number too long.
        case malformedNumbers
        /// Text after numbers that read (`Ин 3:16 (чтение)`).
        case trailingText
        /// Numbers without a book name and no entry before them on the line to take it from.
        case noBook
    }

    public enum Outcome: Equatable, Sendable {
        case reference(Reference)
        /// `name`: the book name as typed.
        case bookNotFound(name: String)
        /// The candidates, in canon order.
        case bookAmbiguous(name: String, candidates: [Book])
        /// `at`: the offset in `raw`, in Characters, where the reading stopped.
        case notAReference(Problem, at: Int)
    }

    /// The entry as typed, trimmed.
    public var raw: String
    /// The 1-based line of the pasted text it came from.
    public var line: Int
    public var outcome: Outcome

    public init(raw: String, line: Int, outcome: Outcome) {
        self.raw = raw
        self.line = line
        self.outcome = outcome
    }
}
