import Foundation
import OnlineSources
import SlidesCore

/// A test-only second service, in its own simple dialect: the key in `Authorization: Bearer`,
/// a listing in `{ "items": […], "cursor": … }`, an index with chapter counts (verse counts only
/// when the fixture gives them), and a chapter as `{ "verses": [ { "number": 1, "text": "…" } ] }`,
/// verse 0 its title. It shows the library runs a provider it was not written for. Test-only: in
/// TestSupport so the catalog's tests run it too.
public struct PlainJSONProvider: OnlineProvider {
    public var service: OnlineService
    /// Where its requests go: the service's host, unless a test makes the provider slip.
    public var base: URL

    /// `id` and `name`: another service's, where a test runs two.
    public init(id: String = "plain", name: String = "Plain", needsKey: Bool = true, languages: [String] = ["en"],
                numberings: [String: Numbering] = [:], base: String = "https://api.plain.example") {
        service = OnlineService(id: id, name: name, host: "api.plain.example", needsKey: needsKey,
                                languages: languages, numberings: numberings)
        self.base = URL(string: base)!
    }

    public func authorize(_ request: URLRequest, key: String) -> URLRequest {
        var request = request
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        return request
    }

    public func translations(language: String, page: String?) -> OnlineCall<OnlinePage> {
        var query = [URLQueryItem(name: "language", value: language)]
        if let page { query.append(URLQueryItem(name: "cursor", value: page)) }
        return .request(request("/api/v2/translations", query)) { data in
            let list = try JSONDecoder().decode(Listing.self, from: data)
            return OnlinePage(
                translations: list.items.map {
                    OnlineListing(id: $0.id, name: $0.name, abbreviation: $0.abbreviation, language: $0.language,
                                  attribution: $0.notice)
                },
                nextPage: list.cursor
            )
        }
    }

    public func index(of translation: String) -> OnlineCall<OnlineIndex> {
        .request(request("/api/v2/translations/\(translation)/books")) { data in
            let index = try JSONDecoder().decode(Index.self, from: data)
            var books: [Book: OnlineIndex.BookEntry] = [:]
            for entry in index.books {
                guard let book = Book(code: entry.code) else { continue }
                books[book] = .init(name: entry.name, chapters: entry.chapters, verseCounts: entry.verses)
            }
            return OnlineIndex(books: books)
        }
    }

    public func chapter(_ chapter: Int, of book: Book, in translation: String) -> OnlineCall<[Int: String]> {
        .request(request("/api/v2/translations/\(translation)/books/\(book.code)/chapters/\(chapter)")) { data in
            let verses = try JSONDecoder().decode(Chapter.self, from: data).verses
            return Dictionary(verses.map { ($0.number, $0.text) }) { first, _ in first }
        }
    }

    private func request(_ path: String, _ query: [URLQueryItem] = []) -> URLRequest {
        var components = URLComponents(url: base, resolvingAgainstBaseURL: false)!
        components.path = path
        components.queryItems = query.isEmpty ? nil : query
        return URLRequest(url: components.url!)
    }

    public struct Listing: Codable {
        public struct Item: Codable {
            public var id, name, abbreviation, language: String
            public var notice: String?
        }

        public var items: [Item]
        public var cursor: String?
    }

    public struct Index: Codable {
        public struct Entry: Codable {
            public var code, name: String
            public var chapters: Int
            public var verses: [Int]?
        }

        public var books: [Entry]
    }

    public struct Chapter: Codable {
        public struct Verse: Codable {
            public var number: Int
            public var text: String
        }

        public var verses: [Verse]
    }
}
