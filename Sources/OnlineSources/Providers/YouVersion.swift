import Foundation
import SlidesCore

/// The YouVersion Platform API's adapter and its configuration: the key in `X-YVP-App-Key`, the
/// Bibles listed per language, a Bible's details (the only answer with its copyright notice), its
/// index with every verse, and a chapter as passage HTML.
/// Its shapes: `docs/research/2026-12-10-youversion-api.md`.
public struct YouVersion: OnlineProvider {
    public let service = OnlineService(
        id: "youversion", name: "YouVersion", host: "api.youversion.com", needsKey: true, languages: ["ru", "en"],
        numberings: [
            // НРП: the Synodal's numbering, but Romans' doxology is 16:25-27, as in English Bibles.
            "143": Numbering(scheme: "rsc", corrections: [.init(from: "ROM 16:25-27", to: "ROM 14:24-26")]),
        ]
    )

    public init() {}

    /// Its answers' fields are snake case (`next_page_token`).
    private static let decoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }()

    public func authorize(_ request: URLRequest, key: String) -> URLRequest {
        var request = request
        request.setValue(key, forHTTPHeaderField: "X-YVP-App-Key")
        return request
    }

    public func translations(language: String, page: String?) -> OnlineCall<OnlinePage> {
        var query = [URLQueryItem(name: "language_ranges[]", value: language), URLQueryItem(name: "page_size", value: "99")]
        if let page { query.append(URLQueryItem(name: "page_token", value: page)) }
        return .request(request("/v1/bibles", query)) { data in
            let list = try Self.decoder.decode(Listing.self, from: data)
            return OnlinePage(translations: list.data.map(\.listing), nextPage: list.nextPageToken)
        }
    }

    /// `GET /v1/bibles/{id}`: the listing sends `copyright` and `promotional_content` as null.
    public func translation(_ id: String) -> OnlineCall<OnlineListing>? {
        .request(request("/v1/bibles/\(id)")) { data in
            try Self.decoder.decode(Listing.Bible.self, from: data).listing
        }
    }

    public func index(of translation: String) -> OnlineCall<OnlineIndex> {
        .request(request("/v1/bibles/\(translation)/index")) { data in
            let index = try Self.decoder.decode(Index.self, from: data)
            var books: [Book: OnlineIndex.BookEntry] = [:]
            for entry in index.books {
                guard let book = Book(code: entry.id) else { continue }
                books[book] = entry.entry
            }
            return OnlineIndex(books: books)
        }
    }

    public func chapter(_ chapter: Int, of book: Book, in translation: String) -> OnlineCall<[Int: String]> {
        let query = [
            URLQueryItem(name: "format", value: "html"),
            URLQueryItem(name: "include_headings", value: "false"),
            URLQueryItem(name: "include_notes", value: "false"),
        ]
        return .request(request("/v1/bibles/\(translation)/passages/\(book.code).\(chapter)", query)) { [service] data in
            let passage = try Self.decoder.decode(Passage.self, from: data)
            guard let verses = PassageHTML.verses(in: passage.content) else {
                throw OnlineError.unreadable(service: service.name, reason: "its \"content\" isn't well-formed HTML")
            }
            return verses
        }
    }

    private func request(_ path: String, _ query: [URLQueryItem] = []) -> URLRequest {
        var components = URLComponents()
        components.scheme = "https"
        components.host = service.host
        components.path = path
        components.queryItems = query.isEmpty ? nil : query
        return URLRequest(url: components.url!)
    }
}

// MARK: - The JSON

private struct Listing: Decodable {
    struct Bible: Decodable {
        var id: Int
        var title: String
        var localizedTitle: String?
        var abbreviation: String
        var localizedAbbreviation: String?
        var languageTag: String
        var copyright: String?
        var promotionalContent: String?

        var listing: OnlineListing {
            OnlineListing(id: String(id), name: localizedTitle ?? title, abbreviation: localizedAbbreviation ?? abbreviation,
                          language: languageTag, attribution: notice)
        }

        /// `copyright`, else `promotional_content`, without whitespace at its ends; a blank one is none.
        private var notice: String? {
            [copyright, promotionalContent].lazy
                .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
                .first { !$0.isEmpty }
        }
    }

    var data: [Bible]
    var nextPageToken: String?
}

private struct Index: Decodable {
    struct BookEntry: Decodable {
        struct Chapter: Decodable {
            struct Verse: Decodable { var id: String }
            var id: String
            var verses: [Verse]?
        }

        var id: String
        var title: String
        var abbreviation: String?
        var chapters: [Chapter]

        /// Its name (the abbreviation when that is a whole word, as `Psalm` and `Бытие` are; else the
        /// title, for `Пс.` and the like), its numbered chapters (`INTRO` isn't one) and each one's
        /// largest verse number. A chapter listing no numbered verse leaves the whole book's counts
        /// nil, so the library counts them from the text rather than taking 0.
        var entry: OnlineIndex.BookEntry {
            let name = abbreviation.flatMap { $0.isEmpty || $0.contains(where: { ".~".contains($0) }) ? nil : $0 } ?? title
            let numbered = chapters.compactMap { chapter in Int(chapter.id).map { ($0, chapter) } }.sorted { $0.0 < $1.0 }
            let counts = numbered.map { _, chapter in (chapter.verses ?? []).compactMap { Int($0.id) }.max() }
            let known = counts.allSatisfy { $0 != nil } ? counts.compactMap { $0 } : nil
            return .init(name: name, chapters: numbered.count, verseCounts: known)
        }
    }

    var books: [BookEntry]
}

private struct Passage: Decodable {
    var content: String
}

// MARK: - The HTML

/// A passage's HTML read into verses: each `yv-v` marker starts a verse; the words before the first
/// marker inside a Psalm's title (`d`) are verse 0, any other words before it nothing; verse labels
/// (`yv-vlbl`), notes (`yv-n`), headings (`yv-h`) and editorial blocks (`iex`, `qa`, `sp`, `ms`, `mr`, `r` and the like) give nothing; every other element gives its
/// words; a block's start and end are a space. A verse with no words is left out.
private final class PassageHTML: NSObject, XMLParserDelegate {
    private static let silent: Set<String> = [
        "yv-vlbl", "yv-n", "yv-h",
        // Editorial blocks and labels: NIV's manuscript note (`iex`) is recorded between Mark 16:8 and 9;
        // the rest are USFM's (acrostic letters, speakers, major sections, references, descriptive titles).
        "iex", "qa", "sp", "ms", "ms1", "ms2", "mr", "r", "sr", "cl", "cd",
    ]

    private var verses: [Int: String] = [:]
    private var verse: Int?
    /// Per open element: whether it silences its words, whether it is a title.
    private var open: [(silent: Bool, title: Bool)] = []
    private var silentDepth = 0
    private var titleDepth = 0

    /// Nil when the HTML isn't well formed.
    static func verses(in html: String) -> [Int: String]? {
        let reader = PassageHTML()
        let parser = XMLParser(data: Data("<passage>\(html)</passage>".utf8))
        parser.delegate = reader
        guard parser.parse() else { return nil }
        return reader.verses.filter { !$0.value.allSatisfy(\.isWhitespace) }
    }

    func parser(_ parser: XMLParser, didStartElement element: String, namespaceURI: String?, qualifiedName: String?,
                attributes: [String: String] = [:]) {
        let classes = Set((attributes["class"] ?? "").split(separator: " ").map(String.init))
        if classes.contains("yv-v"), let number = attributes["v"].flatMap({ Int($0) }) { verse = number }
        let entry = (silent: !classes.isDisjoint(with: Self.silent), title: classes.contains("d"))
        open.append(entry)
        if entry.silent { silentDepth += 1 }
        if entry.title { titleDepth += 1 }
        if element == "div" { add(" ") }
    }

    func parser(_ parser: XMLParser, didEndElement element: String, namespaceURI: String?, qualifiedName: String?) {
        if element == "div" { add(" ") }
        guard let entry = open.popLast() else { return }
        if entry.silent { silentDepth -= 1 }
        if entry.title { titleDepth -= 1 }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        add(string)
    }

    private func add(_ text: String) {
        guard silentDepth == 0, let target = verse ?? (titleDepth > 0 ? 0 : nil) else { return }
        verses[target, default: ""] += text
    }
}
