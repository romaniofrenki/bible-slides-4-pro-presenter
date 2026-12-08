/// Turns a reference into a passage: reads it in the numbering of the translation it was typed in,
/// checks that its chapters and verses exist there, and lines each source's verses up with them
/// through the numbering mapping.
public enum PassageBuilder {
    /// - Parameters:
    ///   - typedIn: the translation whose numbering the reference is written in. Every check and
    ///     every verse count reads its data; the units follow its verses.
    ///   - sources: the translations to fetch, in the passage's order (one or two in the app).
    public static func passage(
        for reference: Reference, typedIn: any VerseSource, from sources: [any VerseSource]
    ) throws(PassageError) -> Passage {
        try passage(for: reference, typedIn: typedIn, from: sources, tables: nil)
    }

    /// `tables`: the numbering tables to map with; nil for the bundled ones.
    static func passage(
        for reference: Reference, typedIn: any VerseSource, from sources: [any VerseSource], tables: [NumberingTable]?
    ) throws(PassageError) -> Passage {
        guard !sources.isEmpty else { throw .noTranslation }
        let mappers = try sources.map { source throws(PassageError) in
            try mapper(from: typedIn.translation, to: source.translation, tables: tables)
        }
        let book = reference.book
        var bookNames: [String] = []
        for source in [typedIn] + sources {
            guard let name = source.bookName(book) else {
                throw .bookMissing(book: bookNames.first ?? book.code, translation: source.translation.name)
            }
            bookNames.append(name)
        }
        let chapters = Chapters(source: typedIn, book: book, name: bookNames.removeFirst())

        var locations: [VerseLocation] = []
        var seen: Set<VerseLocation> = []
        for span in reference.spans {
            for location in try chapters.locations(in: span) where seen.insert(location).inserted {
                locations.append(location)
            }
        }

        // Each typed-in verse takes, from each source, the verses it maps to that exist there and
        // that no earlier unit took. A unit with no verse on any side is not made.
        var taken = Array(repeating: Set<VerseLocation>(), count: sources.count)
        let units = locations.compactMap { location -> VerseUnit? in
            let verses = sources.indices.map { index in
                mappers[index].map(location).compactMap { target -> VerseUnit.Verse? in
                    guard !taken[index].contains(target), let text = sources[index].text(at: target) else { return nil }
                    taken[index].insert(target)
                    return VerseUnit.Verse(location: target, text: text)
                }
            }
            guard verses.contains(where: { !$0.isEmpty }) else { return nil }
            return VerseUnit(id: VerseUnitID(translationID: typedIn.translation.id, location: location), verses: verses)
        }
        if units.isEmpty, let first = locations.first {
            throw .noSuchVerse(book: chapters.name, chapter: first.chapter, verse: first.verse)
        }
        return Passage(reference: reference, typedIn: typedIn.translation, translations: sources.map(\.translation),
                       bookNames: bookNames, verseCounts: sources.map { $0.verseCounts(in: book) }, units: units)
    }

    /// The mapping from the typed-in translation's numbering to a source's, its errors named
    /// after the source.
    private static func mapper(from typedIn: TranslationInfo, to source: TranslationInfo,
                               tables: [NumberingTable]?) throws(PassageError) -> VerseMapper {
        do {
            if let tables { return try VerseMapper(from: typedIn.numbering, to: source.numbering, tables: tables) }
            return try VerseMapper(from: typedIn.numbering, to: source.numbering)
        } catch {
            switch error {
            case .noTable(let scheme): throw .noNumberingTable(translation: source.id, scheme: scheme)
            case .badEntry(let entry): throw .badNumbering(translation: source.id, entry: entry)
            }
        }
    }
}

/// One book of the typed-in translation, answering which locations a span covers.
private struct Chapters {
    let source: any VerseSource
    let book: Book
    /// The translation's own name for the book, for the errors.
    let name: String
    let lastVerses: [Int]

    init(source: any VerseSource, book: Book, name: String) {
        self.source = source
        self.book = book
        self.name = name
        self.lastVerses = source.verseCounts(in: book)
    }

    /// The span's verses that exist, in order. Its chapters must exist, then its named verses: a
    /// start without a verse is the chapter's title (verse 0) where it has one; an end without a
    /// verse is the chapter's last verse. Gaps between them are skipped. A span that ends before
    /// it starts is an error.
    func locations(in span: Reference.Span) throws(PassageError) -> [VerseLocation] {
        for chapter in [span.start.chapter, span.end.chapter] where !lastVerses.indices.contains(chapter - 1) {
            throw .noSuchChapter(book: name, chapter: chapter)
        }
        let first = try verse(span.start, default: 0)
        let last = try verse(span.end, default: lastVerse(of: span.end.chapter))
        guard (span.start.chapter, first) <= (span.end.chapter, last) else { throw .backwardsSpan }
        var result: [VerseLocation] = []
        for chapter in stride(from: span.start.chapter, through: span.end.chapter, by: 1) {
            let from = chapter == span.start.chapter ? first : 0
            let to = chapter == span.end.chapter ? last : lastVerse(of: chapter)
            for verse in stride(from: from, through: to, by: 1) {
                let location = at(chapter, verse)
                if source.text(at: location) != nil { result.append(location) }
            }
        }
        return result
    }

    /// The point's verse, checked against the data, or `default` when it names none. Only for a
    /// chapter that exists: `locations(in:)` checks them first.
    private func verse(_ point: Reference.Point, default: @autoclosure () -> Int) throws(PassageError) -> Int {
        guard let verse = point.verse else { return `default`() }
        guard verse >= 1, source.text(at: at(point.chapter, verse)) != nil else {
            throw .noSuchVerse(book: name, chapter: point.chapter, verse: verse)
        }
        return verse
    }

    /// Only for chapters that exist: `locations(in:)` checks a span's chapters first.
    private func lastVerse(of chapter: Int) -> Int { lastVerses[chapter - 1] }

    private func at(_ chapter: Int, _ verse: Int) -> VerseLocation {
        VerseLocation(book: book, chapter: chapter, verse: verse)
    }
}
