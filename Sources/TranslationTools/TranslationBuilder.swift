import BibleSources
import Foundation
import SlidesCore

/// Builds a translation's data file from its recipe and its folder of USFM files:
/// read every book, clean every verse (titles too) with the source's cleaner, name each book.
/// The same recipe and files always give the same data, so `encoded()` gives the same bytes.
public enum TranslationBuilder {
    public enum BuildError: Error, Equatable {
        /// The recipe names no short name for a book the folder holds.
        case missingName(String)
        /// The recipe's cleaner isn't one of `cleaners`.
        case unknownCleaner(String)
        /// A fix belongs to a verse of a book that was built, but that verse isn't in it.
        case fixHasNoVerse(TextCleaner.Fix)
    }

    /// The cleaners a recipe can name, one per source.
    public static let cleaners: [String: TextCleaner] = ["ebible-synodal": .ebibleSynodal, "ebible-kjv": .ebibleKJV]

    /// Errors: a `BuildError`, a `USFMError`, or a `TextCleaner.FixError` when a fix's text
    /// doesn't occur exactly once in its verse.
    public static func build(recipe: TranslationRecipe, usfmFolder: URL) throws -> TranslationData {
        guard let cleaner = cleaners[recipe.cleaner] else { throw BuildError.unknownCleaner(recipe.cleaner) }
        let books = try USFMReader.books(inFolder: usfmFolder).map { usfm in
            guard let name = recipe.names[usfm.code] else { throw BuildError.missingName(usfm.code) }
            return try TranslationData.BookData(code: usfm.code, name: name, chapters: cleaned(usfm, with: cleaner))
        }
        let data = TranslationData(info: recipe.info, books: books)
        let built = Set(books.map(\.code))
        if let lost = cleaner.fixes.first(where: { built.contains($0.at.book.code) && data.text(at: $0.at) == nil }) {
            throw BuildError.fixHasNoVerse(lost)
        }
        return data
    }

    private static func cleaned(_ usfm: USFMBook, with cleaner: TextCleaner) throws -> [[String?]] {
        let book = Book(code: usfm.code)!   // USFMReader.books returns only the 66 books
        return try usfm.chapters.enumerated().map { chapter, verses in
            try verses.enumerated().map { verse, text in
                try text.map { try cleaner.clean($0, at: VerseLocation(book: book, chapter: chapter + 1, verse: verse)) }
            }
        }
    }
}
