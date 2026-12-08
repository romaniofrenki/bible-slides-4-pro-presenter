import BibleSources
import Foundation
import Testing

private let copyOfTheRST = ProcessInfo.processInfo.environment["PROPRESENTER_RVBIBLE"].flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0) }

/// The installed RST, read from a copy the variable names (never from ProPresenter's folders).
/// Counts only: no verse of it is in this test.
struct InstalledRSTTests {
    @Test(.enabled(if: copyOfTheRST != nil, "set PROPRESENTER_RVBIBLE to a copy of the installed rst-ru.rvbible"))
    func countsOfTheInstalledRST() async throws {
        let cache = FileManager.default.temporaryDirectory.appendingPathComponent("InstalledRSTTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: cache) }
        let bible = try await RVBibleReader.read(installed: copyOfTheRST!, cacheFolder: cache)
        let books = bible.data.books
        let verses = books.flatMap(\.chapters).flatMap { $0.dropFirst() }.compactMap { $0 }
        let titles = books.first { $0.code == "PSA" }!.chapters.compactMap { $0.first ?? nil }
        let texts = verses + books.flatMap(\.chapters).compactMap { $0.first ?? nil }

        #expect(bible.data.info.shortName == "RST")
        #expect(bible.data.info.numbering.scheme == "rsc")
        #expect(books.count == 66)
        #expect(books.map(\.chapters.count).reduce(0, +) == 1189)
        #expect(verses.count == 31166)
        #expect(titles.count == 59)
        #expect(texts.filter { $0.contains("^^") }.count == 0)
        #expect(texts.filter { $0.contains("--") }.count == 0)
        #expect(bible.notes.isEmpty)
    }
}
