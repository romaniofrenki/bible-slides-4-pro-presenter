import Foundation
@testable import OnlineSources
import SlidesCore
import Testing
import TestSupport

/// A third, test-only service, unlike YouVersion and `PlainJSONProvider`, to prove a provider plugs
/// in by adding only its own files: keyless, its translations a fixed list (an `OnlineCall.answer`,
/// no request), an index with every chapter's verse count, and chapters as
/// `{"passages":["[1] words [2] words"]}`, the verse numbers in brackets, at `/texts?q=GEN+1`.
struct FixedListProvider: OnlineProvider {
    let service = OnlineService(
        id: "fixedlist", name: "Fixed List", host: "texts.fixedlist.example", needsKey: false, languages: ["en"],
        numberings: [:]
    )

    /// No key: the request goes out as it is.
    func authorize(_ request: URLRequest, key: String) -> URLRequest { request }

    func translations(language: String, page: String?) -> OnlineCall<OnlinePage> {
        .answer(OnlinePage(translations: OnlineFixtureBible.pages.joined().filter { $0.language == language }, nextPage: nil))
    }

    func index(of translation: String) -> OnlineCall<OnlineIndex> {
        .request(request("/canon", "version=\(translation)")) { data in
            let canon = try JSONDecoder().decode(FixedListFixture.Canon.self, from: data).canon
            var books: [Book: OnlineIndex.BookEntry] = [:]
            for entry in canon {
                guard let book = Book(code: entry.id) else { continue }
                books[book] = .init(name: entry.name, chapters: entry.verses.count, verseCounts: entry.verses)
            }
            return OnlineIndex(books: books)
        }
    }

    func chapter(_ chapter: Int, of book: Book, in translation: String) -> OnlineCall<[Int: String]> {
        .request(request("/texts", "q=\(book.code)+\(chapter)&version=\(translation)")) { data in
            let passage = try JSONDecoder().decode(FixedListFixture.Passages.self, from: data).passages.first ?? ""
            return Self.verses(in: passage)
        }
    }

    /// `[1] first words [2] more words` as verses 1 and 2; a bracket number starts a verse.
    private static func verses(in passage: String) -> [Int: String] {
        var verses: [Int: String] = [:]
        for part in passage.split(separator: "[") {
            let pieces = part.split(separator: "]", maxSplits: 1)
            guard pieces.count == 2, let number = Int(pieces[0]) else { continue }
            verses[number] = pieces[1].trimmingCharacters(in: .whitespaces)
        }
        return verses
    }

    private func request(_ path: String, _ query: String) -> URLRequest {
        var components = URLComponents()
        components.scheme = "https"
        components.host = service.host
        components.path = path
        components.percentEncodedQuery = query
        return URLRequest(url: components.url!)
    }
}

@Suite struct FixedListProviderTests {
    @Test func aThirdProviderAddedByItsOwnFilesKeepsTheContract() async {
        #expect(await ProviderContract.failures(of: FixedListProvider(), serving: FixedListFixture.serve, withVerseCounts: true) == [])
    }
}
