import Foundation
import OnlineSources
import SlidesCore
import TestSupport

/// `OnlineFixtureBible` served through a `FakeTransport` in YouVersion's real shapes
/// (`docs/research/2026-12-10-youversion-api.md`), with made-up words only: the listing per
/// language (none in Russian, the made-up Bibles over two English pages, without their notices, as
/// the live listing sends them), the made-up Bible's details with its notice, the index with every
/// verse of every chapter and an `INTRO`, and each chapter as passage HTML: a Psalm's title in a
/// `d` block, poetry lines in `q1`/`q2`, verse labels, the divine name in `nd`, and the missing
/// verse as its marker and `[3]` label with no words.
public enum YouVersionFixture {
    public static func listingPath(_ language: String, page: String? = nil) -> String {
        "/v1/bibles?language_ranges[]=\(language)&page_size=99" + (page.map { "&page_token=\($0)" } ?? "")
    }

    public static let detailsPath = "/v1/bibles/\(OnlineFixtureBible.id)"
    public static let indexPath = "/v1/bibles/\(OnlineFixtureBible.id)/index"

    public static func chapterPath(_ book: String, _ chapter: Int) -> String {
        "/v1/bibles/\(OnlineFixtureBible.id)/passages/\(book).\(chapter)?format=html&include_headings=false&include_notes=false"
    }

    @Sendable public static func serve(_ transport: FakeTransport) {
        let pages = OnlineFixtureBible.pages
        transport.answer(listingPath("ru"), body: json(["data": [Any](), "next_page_token": NSNull(), "total_size": 0]))
        transport.answer(listingPath("en"), body: page(pages[0], next: "p2", total: pages.joined().count))
        transport.answer(listingPath("en", page: "p2"), body: page(pages[1], next: nil, total: pages.joined().count))
        transport.answer(detailsPath, body: json(bible(OnlineFixtureBible.listing)))
        transport.answer(indexPath, body: json(["text_direction": "ltr", "books": OnlineFixtureBible.books.map(book)]))
        for book in OnlineFixtureBible.books {
            for (index, verses) in book.chapters.enumerated() {
                let passage = "\(book.book.code).\(index + 1)"
                transport.answer(chapterPath(book.book.code, index + 1), body: json([
                    "id": passage, "content": html(verses, poetry: book.book.code == "PSA"),
                    "reference": "\(book.name) \(index + 1)",
                ]))
            }
        }
    }

    /// One page of `GET /v1/bibles`: no Bible's notice, as the live listing sends none.
    private static func page(_ listings: [OnlineListing], next: String?, total: Int) -> String {
        json([
            "data": listings.map { listing in bible(listing, notice: false) },
            "next_page_token": next ?? NSNull(), "total_size": total,
        ])
    }

    /// One Bible, as the listing and `GET /v1/bibles/{id}` give it; the notice, made up, is its
    /// `copyright`, ending in a line break, when `notice`.
    private static func bible(_ listing: OnlineListing, notice: Bool = true) -> [String: Any] {
        let copyright = notice ? listing.attribution.map { $0 + "\n" } : nil
        return [
            "id": Int(listing.id)!, "abbreviation": listing.abbreviation, "localized_abbreviation": listing.abbreviation,
            "title": listing.name, "localized_title": listing.name, "language_tag": listing.language,
            "copyright": copyright ?? NSNull(), "promotional_content": NSNull(), "info": NSNull(),
            "publisher_name": NSNull(), "publisher_url": NSNull(), "books": ["GEN", "1SA", "PSA"],
            "youversion_deep_link": "https://example.org/bible/\(listing.id)", "organization_id": NSNull(),
        ]
    }

    /// One book of `GET /v1/bibles/{id}/index`: every verse up to each chapter's last, the missing
    /// one included, as the service lists them.
    private static func book(_ book: OnlineFixtureBible.BookText) -> [String: Any] {
        let code = book.book.code
        return [
            "id": code, "title": book.title, "full_title": "The Book of \(book.title)", "abbreviation": book.abbreviation,
            "canon": "old_testament",
            "chapters": book.verseCounts.enumerated().map { index, count -> [String: Any] in
                let chapter = index + 1
                return [
                    "id": "\(chapter)", "passage_id": "\(code).\(chapter)", "title": "\(chapter)",
                    "verses": (1...count).map { ["id": "\($0)", "passage_id": "\(code).\(chapter).\($0)", "title": "\($0)"] },
                ]
            },
            "intro": ["id": "INTRO", "passage_id": "\(code).INTRO", "title": "Intro"],
        ]
    }

    /// A chapter as YouVersion's passage HTML.
    private static func html(_ verses: [Int: String], poetry: Bool) -> String {
        var blocks = verses[0].map { [#"<div class="d">\#($0)</div>"#] } ?? []
        for number in 1...(verses.keys.max() ?? 0) {
            let marker = #"<span class="yv-v" v="\#(number)"></span>"#
            guard let text = verses[number] else {
                blocks.append(#"<div class="p">\#(marker)<span class="yv-vlbl">[\#(number)]</span></div>"#)
                continue
            }
            let label = #"<span class="yv-vlbl">\#(number)</span>"#
            let (first, rest) = text.firstIndex(of: " ").map { (text[..<$0], text[$0...]) } ?? (text[...], "")
            let words = #"<span class="nd">\#(first)</span>\#(rest)"#
            if poetry, let comma = words.firstIndex(of: ",") {
                let next = words.index(after: comma)
                blocks.append(#"<div class="q1">\#(marker)\#(label)\#(words[..<next])</div>"#)
                blocks.append(#"<div class="q2">\#(words[next...].drop { $0 == " " })</div>"#)
            } else {
                blocks.append(#"<div class="p">\#(marker)\#(label)\#(words)</div>"#)
            }
        }
        return "<div>" + blocks.joined() + "</div>"
    }

    private static func json(_ value: Any) -> String {
        String(decoding: try! JSONSerialization.data(withJSONObject: value), as: UTF8.self)
    }
}
