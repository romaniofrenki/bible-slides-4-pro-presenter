import Foundation
import OnlineSources
import SlidesCore
import Testing
import TestSupport

/// The live tests' key store, or nil when they don't run: only with `YOUVERSION_LIVE=1` and a key
/// in the file at `YOUVERSION_ENV_FILE` (default: the main checkout's `.env`), as a line
/// `YOUVERSION_API_KEY=…` or `YOUVERSION_API=…`. The key is never printed, logged or asserted on.
private let liveKeys: EnvironmentKeyStore? = {
    guard ProcessInfo.processInfo.environment["YOUVERSION_LIVE"] == "1",
          let file = LocalFiles.url(env: "YOUVERSION_ENV_FILE", default: ".env"),
          let lines = try? String(contentsOf: file, encoding: .utf8)
    else { return nil }
    var environment: [String: String] = [:]
    for line in lines.split(whereSeparator: \.isNewline) {
        let parts = line.split(separator: "=", maxSplits: 1)
        let name = parts.first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
        guard parts.count == 2, ["YOUVERSION_API_KEY", "YOUVERSION_API"].contains(name) else { continue }
        environment[name] = parts[1].trimmingCharacters(in: CharacterSet.whitespaces.union(["\"", "'"]))
    }
    let keys = EnvironmentKeyStore(environment: environment)
    return keys.key(for: YouVersion().service) == nil ? nil : keys
}()

/// One library for every live test, so its cache spares the service: the listing (a page or two),
/// two Bibles' details (`load` reads no listing), two indexes and six chapters in all.
private let liveLibrary = liveKeys.map {
    OnlineLibrary(provider: YouVersion(), keys: $0, transport: URLSessionTransport())
}

private let john = Book(code: "JHN")!
private let psalms = Book(code: "PSA")!

/// Whether `source` has words at the verse. A Bool, so a failed expectation never shows the text.
private func hasWords(_ source: any VerseSource, _ book: Book, _ chapter: Int, _ verse: Int) -> Bool {
    let text = source.text(at: VerseLocation(book: book, chapter: chapter, verse: verse))
    return text.map { !$0.allSatisfy(\.isWhitespace) } ?? false
}

/// The real service, checked for shape only, never against a copy of its text; nothing fetched is
/// printed or saved. Off unless asked for.
@Suite(.serialized, .enabled(if: liveLibrary != nil,
                             "E10-T04: live YouVersion tests run only with YOUVERSION_LIVE=1 and a key in YOUVERSION_ENV_FILE"))
struct YouVersionLiveTests {
    private func load(_ translation: String) async throws -> OnlineTranslation {
        try await liveLibrary!.load(translation, numbering: nil)
    }

    /// The catalog lists from this, and `load` doesn't read it, so only this test covers the listing's
    /// paging and decoding. IDs only: nothing listed is printed.
    @Test func theListingHasTheNIVAndTheNRP() async throws {
        let ids = try await liveLibrary!.translations().map(\.id)
        #expect(ids.contains("111"), "the key's listing has no 111")
        #expect(ids.contains("143"), "the key's listing has no 143")
    }

    @Test(arguments: ["111", "143"])
    func john3v16HasWords(translation: String) async throws {
        let fetched = try await load(translation).withText(of: [VerseLocation(book: john, chapter: 3, verse: 16)])
        #expect(hasWords(fetched, john, 3, 16), "\(translation): John 3:16 has no words")
    }

    @Test func theNIVsPsalm3HasItsTitleAsVerse0() async throws {
        let locations = Set((0...2).map { VerseLocation(book: psalms, chapter: 3, verse: $0) })
        let fetched = try await load("111").withText(of: locations)
        #expect(hasWords(fetched, psalms, 3, 0), "111: Psalm 3 has no title as verse 0")
        #expect(hasWords(fetched, psalms, 3, 1), "111: Psalm 3:1 has no words")
    }

    @Test func theNRPsPsalm3NumbersItsTitleAsVerse1() async throws {
        let locations = Set((0...2).map { VerseLocation(book: psalms, chapter: 3, verse: $0) })
        let fetched = try await load("143").withText(of: locations)
        let titleAsVerse0 = hasWords(fetched, psalms, 3, 0)
        #expect(!titleAsVerse0, "143: Psalm 3 has a verse 0; its title should be verse 1")
        #expect(hasWords(fetched, psalms, 3, 1), "143: Psalm 3:1 has no words")
        #expect(hasWords(fetched, psalms, 3, 2), "143: Psalm 3:2 has no words")
    }

    @Test(arguments: ["111", "143"])
    func aRangeAcrossAChaptersEndHasEveryVerse(translation: String) async throws {
        let translationSource = try await load(translation)
        let last = translationSource.verseCounts(in: john)[2]
        #expect(last == 36, "\(translation): John 3 has \(last) verses")
        let range = [(3, last - 1), (3, last), (4, 1), (4, 2)]
        let fetched = try await translationSource.withText(of: Set(range.map {
            VerseLocation(book: john, chapter: $0.0, verse: $0.1)
        }))
        for (chapter, verse) in range {
            #expect(hasWords(fetched, john, chapter, verse), "\(translation): John \(chapter):\(verse) has no words")
        }
    }

    @Test func theLanguagesAndNumberingsAreTheExpectedOnes() async throws {
        let niv = try await load("111").translation
        let nrp = try await load("143").translation
        // The details' `language_tag` as it comes: the library, not the adapter, would normalize it.
        #expect(niv.language == "en")
        #expect(nrp.language == "ru")
        #expect(niv.numbering == Numbering(scheme: "eng", corrections: []))
        #expect(nrp.numbering == Numbering(scheme: "rsc", corrections: [.init(from: "ROM 16:25-27", to: "ROM 14:24-26")]))
    }

    /// The notice comes from the Bible's details (the listing sends none), as plain text. Checked
    /// with Booleans only: a notice is never printed or compared with a copy.
    @Test(arguments: ["111", "143"])
    func eachBibleHasItsCopyrightNotice(translation: String) async throws {
        let notice = try await load(translation).translation.attribution
        #expect(notice.map { !$0.isEmpty } == true, "\(translation) has no copyright notice")
        let markup = "<[a-zA-Z/]|&[a-zA-Z0-9#]+;"
        let plain = notice.map {
            $0.range(of: markup, options: .regularExpression) == nil && $0 == $0.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        #expect(plain != false, "\(translation)'s notice isn't plain text")
    }

    @Test(arguments: ["111", "143"])
    func everyBooksNameParsesBackToItsBook(translation: String) async throws {
        let source = try await load(translation)
        let names = BookNames.standard.adding(source)
        let missing = Book.all.filter { source.bookName($0) == nil }.map(\.code)
        #expect(missing.isEmpty, "\(translation) has no name for \(missing)")
        let wrong = Book.all.filter { book in
            source.bookName(book).map { names.match($0) != .book(book) } ?? false
        }.map(\.code)
        #expect(wrong.isEmpty, "\(translation): the names of \(wrong) don't parse back to their books")
    }
}
