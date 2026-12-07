import Foundation

/// A whole translation in memory: the shape of a bundled data file, and a `VerseSource`.
/// Tests build one directly.
public struct TranslationData: Equatable, Sendable, Codable, VerseSource {
    public struct BookData: Equatable, Sendable, Codable {
        /// The USFM code (`JHN`).
        public var code: String
        /// The translation's short name (`Иоанна`).
        public var name: String
        /// `chapters[c - 1][v]` is chapter c, verse v: index 0 is the chapter's title or null,
        /// and a null after it is a gap.
        public var chapters: [[String?]]

        public init(code: String, name: String, chapters: [[String?]]) {
            self.code = code
            self.name = name
            self.chapters = chapters
        }
    }

    public var info: TranslationInfo
    public var books: [BookData]

    public init(info: TranslationInfo, books: [BookData]) {
        self.info = info
        self.books = books
    }

    /// The data file's exact bytes: JSON with sorted keys, pretty-printed, slashes and
    /// non-ASCII as they are, and a final newline. The same data always gives the same bytes.
    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted, .withoutEscapingSlashes]
        return try encoder.encode(self) + Data("\n".utf8)
    }

    public init(decoding data: Data) throws {
        self = try JSONDecoder().decode(Self.self, from: data)
    }

    // MARK: - VerseSource

    public var translation: TranslationInfo { info }

    public func bookName(_ book: Book) -> String? {
        data(for: book)?.name
    }

    public func verseCounts(in book: Book) -> [Int] {
        data(for: book)?.chapters.map { max($0.count - 1, 0) } ?? []
    }

    public func text(at location: VerseLocation) -> String? {
        guard let chapters = data(for: location.book)?.chapters,
              chapters.indices.contains(location.chapter - 1)
        else { return nil }
        let verses = chapters[location.chapter - 1]
        guard verses.indices.contains(location.verse) else { return nil }
        return verses[location.verse]
    }

    private func data(for book: Book) -> BookData? {
        books.first { $0.code == book.code }
    }
}
