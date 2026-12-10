/// One translation's data: its info, its book names, its chapters and verses, and their text.
/// Every answer comes from the translation's own data, never from a numbering table.
/// Adapters: `TranslationData` (the bundled files, and an in-memory source for tests);
/// later ProPresenter's installed Bibles (SRC-4) and a file you supply (SRC-5).
public protocol VerseSource: Sendable {
    var translation: TranslationInfo { get }

    /// The translation's own short name for the book; nil when it lacks the book.
    func bookName(_ book: Book) -> String?

    /// The last verse number of each chapter, chapter 1 first; empty when it lacks the book.
    /// A gap inside a chapter doesn't lower its count.
    func verseCounts(in book: Book) -> [Int]

    /// The verse's text; nil when there is no such verse. Verse 0 is a chapter's title.
    func text(at location: VerseLocation) -> String?

    /// Whether the translation has the verse, its text in memory or not yet fetched.
    /// By default, whether `text(at:)` answers.
    func hasVerse(at location: VerseLocation) -> Bool
}

extension VerseSource {
    public func hasVerse(at location: VerseLocation) -> Bool {
        text(at: location) != nil
    }
}
