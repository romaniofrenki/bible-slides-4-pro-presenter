import Foundation
import OnlineSources
import SlidesCore

/// `OnlineFixtureBible` served in `PlainJSONProvider`'s dialect through a `FakeTransport`.
public enum PlainJSONFixture {
    public static let listingPath = "/api/v2/translations?language=en"
    public static let secondPagePath = "/api/v2/translations?language=en&cursor=p2"
    public static let indexPath = "/api/v2/translations/\(OnlineFixtureBible.id)/books"

    public static func chapterPath(_ book: String, _ chapter: Int) -> String {
        "/api/v2/translations/\(OnlineFixtureBible.id)/books/\(book)/chapters/\(chapter)"
    }

    /// The listing over two pages, the index (chapter counts only, as the dialect's service gives
    /// them) and every chapter.
    @Sendable public static func serve(_ transport: FakeTransport) {
        serve(transport, verseCounts: false)
    }

    /// The same; the index has verse counts when `verseCounts`, and every answer has `headers`.
    public static func serve(_ transport: FakeTransport, verseCounts: Bool, headers: [String: String] = [:]) {
        let pages = OnlineFixtureBible.pages
        transport.answer(listingPath, headers: headers, body: page(pages[0], cursor: "p2"))
        transport.answer(secondPagePath, headers: headers, body: page(pages[1], cursor: nil))
        transport.answer(indexPath, headers: headers, body: json(PlainJSONProvider.Index(books: OnlineFixtureBible.books.map {
            .init(code: $0.book.code, name: $0.name, chapters: $0.chapters.count, verses: verseCounts ? $0.verseCounts : nil)
        })))
        for book in OnlineFixtureBible.books {
            for (index, verses) in book.chapters.enumerated() {
                transport.answer(chapterPath(book.book.code, index + 1), headers: headers, body: chapter(verses))
            }
        }
    }

    /// One page of the listing.
    public static func page(_ listings: [OnlineListing], cursor: String?) -> String {
        json(PlainJSONProvider.Listing(items: listings.map {
            .init(id: $0.id, name: $0.name, abbreviation: $0.abbreviation, language: $0.language, notice: $0.attribution)
        }, cursor: cursor))
    }

    /// One chapter's answer.
    public static func chapter(_ verses: [Int: String]) -> String {
        json(PlainJSONProvider.Chapter(verses: verses.sorted { $0.key < $1.key }.map { .init(number: $0.key, text: $0.value) }))
    }

    private static func json(_ value: some Encodable) -> String {
        String(decoding: try! JSONEncoder().encode(value), as: UTF8.self)
    }
}
