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

        /// Why the entry gives no passage, in one sentence starting lowercase; an ambiguous
        /// book's candidates by `source`'s own names (by code where it lacks one). A reference
        /// is a reason only where one entry holds several.
        public func sentence(bookNamesFrom source: any VerseSource) -> String {
            switch self {
            case .reference: "it is more than one reference"
            case .bookNotFound(let name): "no book called \"\(name)\""
            case .bookAmbiguous(let name, let candidates):
                "\"\(name)\" could be \(Explanation.alternatives(candidates.map { source.bookName($0) ?? $0.code }))"
            case .notAReference(let problem, _):
                switch problem {
                case .noNumbers: "no chapter or verse after the book's name"
                case .unsupportedForm: "this form of reference can't be read yet"
                case .malformedNumbers: "the numbers are no chapter and verse"
                case .trailingText: "there is text after the reference"
                case .noBook: "no book's name"
                }
            }
        }
    }

    /// The entry as typed, trimmed.
    public var raw: String
    /// The 1-based line of the pasted text it came from.
    public var line: Int
    public var outcome: Outcome
    /// The entry as it would be typed on a line of its own: `raw`, with the book name it took from
    /// the entry before it in front (`Ин 3:16; 4:1` → `Ин 4:1`). Parsed alone, it gives the same
    /// outcome, with any offset moved by the added name.
    public var standaloneText: String

    /// `standaloneText` defaults to `raw`: an entry with its own book name, or none to take.
    public init(raw: String, line: Int, outcome: Outcome, standaloneText: String? = nil) {
        self.raw = raw
        self.line = line
        self.outcome = outcome
        self.standaloneText = standaloneText ?? raw
    }
}
