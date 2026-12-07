/// One verse unit of one translation: the verse a piece of text belongs to.
/// The passage model (E03) uses it as its unit ID; a `BoxText` segment carries it so that
/// manual splitting can find verse boundaries (PRV-3).
public struct VerseUnitID: Hashable, Sendable, Codable {
    public var translationID: String
    /// The book's number in the translation's book order.
    public var book: Int
    public var chapter: Int
    public var verse: Int

    public init(translationID: String, book: Int, chapter: Int, verse: Int) {
        self.translationID = translationID
        self.book = book
        self.chapter = chapter
        self.verse = verse
    }

    public init(translationID: String, location: VerseLocation) {
        self.init(translationID: translationID, book: location.book.number,
                  chapter: location.chapter, verse: location.verse)
    }
}
