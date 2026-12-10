import Foundation
import OnlineSources
import SlidesCore

/// A test-only second service, in its own simple dialect: the key in `Authorization: Bearer`,
/// a listing in `{ "items": […], "cursor": … }`, an index with chapter counts (verse counts only
/// when the fixture gives them), and a chapter as `{ "verses": [ { "number": 1, "text": "…" } ] }`,
/// verse 0 its title. It shows the library runs a provider it was not written for.
struct PlainJSONProvider: OnlineProvider {
    var service: OnlineService
    /// Where its requests go: the service's host, unless a test makes the provider slip.
    var base: URL

    init(needsKey: Bool = true, languages: [String] = ["en"], numberings: [String: Numbering] = [:],
         base: String = "https://api.plain.example") {
        service = OnlineService(id: "plain", name: "Plain", host: "api.plain.example", needsKey: needsKey,
                                languages: languages, numberings: numberings)
        self.base = URL(string: base)!
    }

    func authorize(_ request: URLRequest, key: String) -> URLRequest {
        var request = request
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        return request
    }

    func translations(language: String, page: String?) -> OnlineCall<OnlinePage> {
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

    func index(of translation: String) -> OnlineCall<OnlineIndex> {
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

    func chapter(_ chapter: Int, of book: Book, in translation: String) -> OnlineCall<[Int: String]> {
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

    struct Listing: Codable {
        struct Item: Codable {
            var id, name, abbreviation, language: String
            var notice: String?
        }

        var items: [Item]
        var cursor: String?
    }

    struct Index: Codable {
        struct Entry: Codable {
            var code, name: String
            var chapters: Int
            var verses: [Int]?
        }

        var books: [Entry]
    }

    struct Chapter: Codable {
        struct Verse: Codable {
            var number: Int
            var text: String
        }

        var verses: [Verse]
    }
}
