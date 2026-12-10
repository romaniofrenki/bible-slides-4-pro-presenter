import Foundation
import SlidesCore
import Testing

// Made-up texts only.

private let info = TranslationInfo(id: "one", name: "One", shortName: "O", language: "ru",
                                   numbering: Numbering(scheme: "rsc", corrections: []))

/// Psalm 1 with a title and a gap at verse 2; Psalm 2 without a title.
private let data = TranslationData(info: info, books: [
    .init(code: "PSA", name: "Пс", chapters: [["Заглавие.", "а", nil, "в"], [nil, "г"]]),
])

private func at(_ chapter: Int, _ verse: Int) -> VerseLocation {
    VerseLocation(book: Book(code: "PSA")!, chapter: chapter, verse: verse)
}

private struct Passing: TransientError {}
private struct Lasting: Error {}
/// One type whose values are transient or not, as an enum of a service's failures is.
private struct Sometimes: TransientError { var isTransient: Bool }

struct FetchingSourceTests {
    // MARK: - Attribution

    @Test func aMissingAttributionIsNotWritten() throws {
        let json = String(decoding: try JSONEncoder().encode(info), as: UTF8.self)
        #expect(info.attribution == nil)
        #expect(!json.contains("attribution"))
    }

    @Test func anAttributionIsWrittenAndReadBack() throws {
        var noticed = info
        noticed.attribution = "© Made-up Society"
        let read = try JSONDecoder().decode(TranslationInfo.self, from: JSONEncoder().encode(noticed))
        #expect(read == noticed)
        #expect(read.attribution == "© Made-up Society")
    }

    // MARK: - hasVerse

    @Test func hasVerseIsWhetherThereIsText() {
        #expect(data.hasVerse(at: at(1, 0)))
        #expect(data.hasVerse(at: at(1, 1)))
        #expect(!data.hasVerse(at: at(1, 2)))
        #expect(!data.hasVerse(at: at(2, 0)))
        #expect(!data.hasVerse(at: at(3, 1)))
    }

    // MARK: - Transient errors

    @Test func aTransientErrorIsTransient() {
        #expect(Explanation.isTransient(Passing()))
        #expect(!Explanation.isTransient(Lasting()))
    }

    @Test func aTransientErrorTypeSaysWhichOfItsValuesAre() {
        #expect(Explanation.isTransient(Sometimes(isTransient: true)))
        #expect(!Explanation.isTransient(Sometimes(isTransient: false)))
        #expect(!Explanation.isTransient(TextFetchError(translationID: "one", underlying: Sometimes(isTransient: false))))
    }

    @Test func aFailedFetchIsTransientWhenItsUnderlyingErrorIs() {
        #expect(Explanation.isTransient(TextFetchError(translationID: "one", underlying: Passing())))
        #expect(!Explanation.isTransient(TextFetchError(translationID: "one", underlying: Lasting())))
    }

    @Test func aFailedFetchSaysItsUnderlyingSentence() {
        struct Said: ExplainedError {
            func sentence(themeFile: String) -> String { "the service can't be reached" }
        }
        let error = TextFetchError(translationID: "one", underlying: Said())
        #expect(error.translationID == "one")
        #expect(Explanation.sentence(of: error, themeFile: "T") == "the service can't be reached")
    }

    // MARK: - No network

    /// The core fetches nothing itself: a `FetchingVerseSource` does, from another module.
    @Test func theCoreUsesNoNetwork() throws {
        let core = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/SlidesCore")
        let files = FileManager.default.enumerator(at: core, includingPropertiesForKeys: nil)!
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        #expect(files.count > 10)
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            for word in ["import Network", "import CFNetwork", "URLSession", "URLRequest"] {
                #expect(!text.contains(word), "\(file.lastPathComponent) names \(word)")
            }
        }
    }
}
