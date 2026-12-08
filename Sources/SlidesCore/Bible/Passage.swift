/// One row of a passage: one verse of the translation the list is typed in, and for each of the
/// passage's translations the verses it maps to there. Usually one verse each; none where a
/// translation lacks the verse, and several where the numberings differ.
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

    /// Its typed-in verse: the typed-in translation's ID and the verse's location there. It stays
    /// the same whichever translations are shown.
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
    /// The translation the reference is typed in; its verses are the units' IDs. It need not be
    /// one of `translations`.
    public var typedIn: TranslationInfo
    public var translations: [TranslationInfo]
    /// Each translation's own name for the book, in the same order.
    public var bookNames: [String]
    /// Each translation's last verse number of each chapter of the book (`verseCounts(in:)`), in
    /// the same order: the reference text needs them to tell a run across a chapter end.
    public var verseCounts: [[Int]]
    /// Each has a verse in at least one translation.
    public var units: [VerseUnit]

    public init(reference: Reference, typedIn: TranslationInfo, translations: [TranslationInfo],
                bookNames: [String], verseCounts: [[Int]], units: [VerseUnit]) {
        self.reference = reference
        self.typedIn = typedIn
        self.translations = translations
        self.bookNames = bookNames
        self.verseCounts = verseCounts
        self.units = units
    }
}

extension Passage {
    /// The unit whose typed-in verse is at this chapter and verse: how a verse typed by hand
    /// (`--break 5`) becomes the ID a break is stored under. The chapter may be left out only when
    /// the units' typed-in verses are all in one chapter.
    public func unitID(chapter: Int?, verse: Int) -> VerseUnitID? {
        let chapter = chapter ?? Set(units.map(\.id.chapter)).onlyElement
        return units.first { $0.id.chapter == chapter && $0.id.verse == verse }?.id
    }

    /// Whether its translations number its verses differently (SRC-9): some shown verse has
    /// another chapter or verse number than the typed-in verse it stands with.
    public var numbersDiffer: Bool {
        units.contains { unit in
            unit.verses.joined().contains { $0.location.chapter != unit.id.chapter || $0.location.verse != unit.id.verse }
        }
    }
}

private extension Set {
    var onlyElement: Element? { count == 1 ? first : nil }
}

/// Why a reference gives no passage. Chapter and verse errors name the book in the typed-in
/// translation's own name (`no chapter 32 in Притчи`).
public enum PassageError: Error, Equatable {
    /// The translation (by its name) lacks the book (by the name the reference was typed in, the
    /// book's code when even the typed-in translation has none).
    case bookMissing(book: String, translation: String)
    case noSuchChapter(book: String, chapter: Int)
    /// Also when no source has any verse of the reference: then it names the first verse.
    case noSuchVerse(book: String, chapter: Int, verse: Int)
    /// A span that ends before it starts (`9:6-1`).
    case backwardsSpan
    /// The translation (by ID) and the typed-in one number verses differently, and `scheme`, one
    /// of the two, has no numbering table.
    case noNumberingTable(translation: String, scheme: String)
    /// The numbering entry (a table's pair or an edition's correction) met when mapping to the
    /// translation (by ID) can't be read.
    case badNumbering(translation: String, entry: String)
    /// No translation to fetch the verses from.
    case noTranslation

    /// Why the reference gives no passage, in one sentence starting lowercase (or with a quote, for
    /// a translation's name).
    public var sentence: String {
        switch self {
        case .bookMissing(let book, let translation): "\"\(translation)\" has no \(book)"
        case .noSuchChapter(let book, let chapter): "no chapter \(chapter) in \(book)"
        case .noSuchVerse(let book, let chapter, let verse): "no verse \(verse) in \(book) \(chapter)"
        case .backwardsSpan: "the verses run backwards"
        case .noNumberingTable(let translation, let scheme):
            "no verse numbering table for the scheme \(scheme), needed to map to the translation \(translation)"
        case .badNumbering(let translation, let entry):
            "the translation \(translation) has a numbering entry that can't be read: \(entry)"
        case .noTranslation: "no translation to read it in"
        }
    }

    /// `sentence`, and for a verse past its chapter's end, where the chapter ends, by `typedIn`'s
    /// data: `no verse 40 in Иоанна 3: the chapter ends at verse 36`. `typedIn` is the translation
    /// the reference was read in, whose name the error's book is in. A gap inside a chapter keeps
    /// the plain sentence: the chapter's end would say nothing about it.
    public func sentence(chapterEndsFrom typedIn: any VerseSource) -> String {
        guard case .noSuchVerse(let name, let chapter, let verse) = self, chapter >= 1,
              let book = Book.all.first(where: { typedIn.bookName($0) == name }),
              let last = typedIn.verseCounts(in: book).dropFirst(chapter - 1).first, verse > last
        else { return sentence }
        return "\(sentence): the chapter ends at verse \(last)"
    }
}
