import SlidesCore

/// One online translation, loaded: its info and its index (book names, chapter and verse counts)
/// now, its text per job. Its own `text(at:)` answers nil; `withText(of:)` fetches the chapters a
/// job reads, through its library.
public struct OnlineTranslation: FetchingVerseSource {
    /// The verse count of a chapter whose count the index lacks, before its text is fetched: the
    /// largest verse number the app reads anywhere, so a job's whole chapter is asked for whole.
    public static let unknownVerseCount = 300

    public let translation: TranslationInfo
    /// The translation's ID in its service (`111`), without the service's prefix.
    let serviceID: String
    let index: OnlineIndex
    let library: OnlineLibrary

    init(info: TranslationInfo, serviceID: String, index: OnlineIndex, library: OnlineLibrary) {
        translation = info
        self.serviceID = serviceID
        self.index = index
        self.library = library
    }

    public func bookName(_ book: Book) -> String? {
        index.books[book]?.name
    }

    /// The index's counts; `unknownVerseCount` for each chapter of a book it has none for.
    public func verseCounts(in book: Book) -> [Int] {
        guard let entry = index.books[book] else { return [] }
        return entry.verseCounts ?? Array(repeating: Self.unknownVerseCount, count: entry.chapters)
    }

    public func text(at location: VerseLocation) -> String? {
        nil
    }

    /// Verse 1 up to the chapter's count in the index.
    public func hasVerse(at location: VerseLocation) -> Bool {
        let counts = verseCounts(in: location.book)
        guard counts.indices.contains(location.chapter - 1) else { return false }
        return location.verse >= 1 && location.verse <= counts[location.chapter - 1]
    }

    /// The index's books and names with the text of every chapter `locations` touch, fetched in
    /// parallel (within the library's limit); every other chapter padded with nils to its count
    /// in the index, or, where the index has none, to 0. A fetched chapter keeps the index's count
    /// (a verse past it is left out), or, where the index has none, counts to its last verse.
    public func withText(of locations: Set<VerseLocation>) async throws -> any VerseSource {
        let touched = Set(locations.map { Chapter(book: $0.book, number: $0.chapter) }).filter { chapter in
            chapter.number >= 1 && chapter.number <= index.books[chapter.book]?.chapters ?? 0
        }
        let fetched = try await withThrowingTaskGroup(of: (Chapter, [Int: String]).self) { group in
            for chapter in touched {
                group.addTask {
                    (chapter, try await library.chapter(chapter.number, of: chapter.book, in: serviceID,
                                                        named: translation.name))
                }
            }
            return try await group.reduce(into: [:]) { $0[$1.0] = $1.1 }
        }
        let books = index.books.sorted { $0.key < $1.key }.map { book, entry in
            TranslationData.BookData(code: book.code, name: entry.name, chapters: (1..<entry.chapters + 1).map { number in
                let verses = fetched[Chapter(book: book, number: number)]
                let count = entry.verseCounts?[safe: number - 1] ?? verses.flatMap { $0.keys.max() } ?? 0
                return (0...count).map { verses?[$0] }
            })
        }
        return TranslationData(info: translation, books: books)
    }

    private struct Chapter: Hashable, Sendable {
        var book: Book
        var number: Int
    }
}

extension Array {
    fileprivate subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
