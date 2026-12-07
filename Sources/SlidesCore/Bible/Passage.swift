/// One row of a passage: for each of the passage's translations, the verses that belong to the row.
/// Usually one verse each; none where a translation lacks the verse (and, once numberings are
/// mapped, several where they differ).
public struct VerseUnit: Equatable, Sendable, Identifiable {
    public struct Verse: Equatable, Sendable {
        /// In this verse's own translation's numbering.
        public var location: VerseLocation
        public var text: String

        public init(location: VerseLocation, text: String) {
            self.location = location
            self.text = text
        }
    }

    /// The location of its first verse in the first translation that has one, so it stays the
    /// same when the other translation changes.
    public var id: VerseUnitID
    /// One array per translation, in the passage's translation order.
    public var verses: [[Verse]]

    public init(id: VerseUnitID, verses: [[Verse]]) {
        self.id = id
        self.verses = verses
    }
}

/// A reference fetched from one or more translations (one or two in the app): built by
/// `PassageBuilder`, and the source of its own reference text (`referenceText`).
public struct Passage: Equatable, Sendable {
    public var reference: Reference
    public var translations: [TranslationInfo]
    /// Each translation's own name for the book, in the same order.
    public var bookNames: [String]
    /// Each translation's last verse number of each chapter of the book (`verseCounts(in:)`), in
    /// the same order: the reference text needs them to tell a run across a chapter end.
    public var verseCounts: [[Int]]
    /// Each has a verse in at least one translation.
    public var units: [VerseUnit]

    public init(reference: Reference, translations: [TranslationInfo], bookNames: [String],
                verseCounts: [[Int]], units: [VerseUnit]) {
        self.reference = reference
        self.translations = translations
        self.bookNames = bookNames
        self.verseCounts = verseCounts
        self.units = units
    }
}

extension Passage {
    /// The unit whose verse in the first translation is at this chapter and verse: how a verse
    /// typed by hand (`--break 5`) becomes the ID a break is stored under. The chapter may be left
    /// out only when the passage's first-translation verses are all in one chapter.
    public func unitID(chapter: Int?, verse: Int) -> VerseUnitID? {
        let located = units.flatMap { unit in unit.verses.first?.map { (location: $0.location, id: unit.id) } ?? [] }
        let chapter = chapter ?? Set(located.map(\.location.chapter)).onlyElement
        return located.first { $0.location.chapter == chapter && $0.location.verse == verse }?.id
    }
}

private extension Set {
    var onlyElement: Element? { count == 1 ? first : nil }
}

/// Why a reference gives no passage. Chapter and verse errors name the book in the typed-in
/// translation's own name (`no chapter 32 in Притчи`).
public enum PassageError: Error, Equatable {
    /// The translation (by ID) lacks the book.
    case bookMissing(Book, translation: String)
    case noSuchChapter(book: String, chapter: Int)
    /// Also when no source has any verse of the reference: then it names the first verse.
    case noSuchVerse(book: String, chapter: Int, verse: Int)
    /// A span that ends before it starts (`9:6-1`).
    case backwardsSpan
    /// The typed-in translation and a source (by ID) number verses differently; refused until
    /// the numbering is mapped (E05-T02).
    case numberingDiffers(String, String)
    /// No translation to fetch the verses from.
    case noTranslation
}
