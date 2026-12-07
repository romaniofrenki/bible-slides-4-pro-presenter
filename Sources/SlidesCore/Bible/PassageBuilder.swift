/// Turns a reference into a passage: reads it in the numbering of the translation it was typed in,
/// checks that its chapters and verses exist there, and fetches each verse from every source.
public enum PassageBuilder {
    /// - Parameters:
    ///   - typedIn: the translation whose numbering the reference is written in. Every check and
    ///     every verse count reads its data.
    ///   - sources: the translations to fetch, in the passage's order (one or two in the app).
    public static func passage(
        for reference: Reference, typedIn: any VerseSource, from sources: [any VerseSource]
    ) throws(PassageError) -> Passage {
        guard !sources.isEmpty else { throw .noTranslation }
        for source in sources where source.translation.numbering != typedIn.translation.numbering {
            // Until E05-T02 maps numberings, only equal numberings pair verse for verse.
            throw .numberingDiffers(typedIn.translation.id, source.translation.id)
        }
        let book = reference.book
        var bookNames: [String] = []
        for source in [typedIn] + sources {
            guard let name = source.bookName(book) else {
                throw .bookMissing(book, translation: source.translation.id)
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

        // A location no source has a verse for gives no unit.
        let units = locations.compactMap { location -> VerseUnit? in
            let verses = sources.map { source in
                source.text(at: location).map { [VerseUnit.Verse(location: location, text: $0)] } ?? []
            }
            guard let owner = sources.indices.first(where: { !verses[$0].isEmpty }) else { return nil }
            return VerseUnit(id: VerseUnitID(translationID: sources[owner].translation.id, location: verses[owner][0].location),
                             verses: verses)
        }
        if units.isEmpty, let first = locations.first {
            throw .noSuchVerse(book: chapters.name, chapter: first.chapter, verse: first.verse)
        }
        return Passage(reference: reference, translations: sources.map(\.translation), bookNames: bookNames,
                       verseCounts: sources.map { $0.verseCounts(in: book) }, units: units)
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

    /// The span's verses that exist, in order. A start without a verse is the chapter's title
    /// (verse 0) where it has one; an end without a verse is the chapter's last verse. Named
    /// verses must exist; gaps between them are skipped. A span that ends before it starts is an error.
    func locations(in span: Reference.Span) throws(PassageError) -> [VerseLocation] {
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

    /// The point's verse, checked against the data, or `default` when it names none.
    private func verse(_ point: Reference.Point, default: @autoclosure () -> Int) throws(PassageError) -> Int {
        guard lastVerses.indices.contains(point.chapter - 1) else {
            throw .noSuchChapter(book: name, chapter: point.chapter)
        }
        guard let verse = point.verse else { return `default`() }
        guard verse >= 1, source.text(at: at(point.chapter, verse)) != nil else {
            throw .noSuchVerse(book: name, chapter: point.chapter, verse: verse)
        }
        return verse
    }

    /// Only for chapters that exist: `verse(_:default:)` checks a span's chapters first.
    private func lastVerse(of chapter: Int) -> Int { lastVerses[chapter - 1] }

    private func at(_ chapter: Int, _ verse: Int) -> VerseLocation {
        VerseLocation(book: book, chapter: chapter, verse: verse)
    }
}
