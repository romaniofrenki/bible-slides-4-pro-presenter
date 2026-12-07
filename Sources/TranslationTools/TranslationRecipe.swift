import Foundation
import SlidesCore

/// How one translation's data file is built: one recipe file per translation in the repo
/// (`Translations/<id>.recipe.json`). The source files themselves are never committed.
public struct TranslationRecipe: Equatable, Sendable, Codable {
    /// Where the source files came from, so a rebuild can check it has the same download.
    public struct Source: Equatable, Sendable, Codable {
        public var url: String
        /// The day of the download (`2026-12-07`).
        public var retrieved: String
        /// The licence line, as the source states it.
        public var license: String
        /// Downloaded archive name → its sha256.
        public var sha256: [String: String]

        public init(url: String, retrieved: String, license: String, sha256: [String: String]) {
            self.url = url
            self.retrieved = retrieved
            self.license = license
            self.sha256 = sha256
        }
    }

    /// Goes into the data file as it is.
    public var info: TranslationInfo
    /// The name of the source's `TextCleaner` (`ebible-synodal`): see `TranslationBuilder.cleaners`.
    public var cleaner: String
    /// USFM code → the book's short name on slides, for every book the source holds.
    public var names: [String: String]
    public var source: Source

    public init(info: TranslationInfo, cleaner: String, names: [String: String], source: Source) {
        self.info = info
        self.cleaner = cleaner
        self.names = names
        self.source = source
    }

    public init(decoding data: Data) throws {
        self = try JSONDecoder().decode(Self.self, from: data)
    }
}
