import Foundation
import OnlineSources
import SlidesCore
import TestSupport

/// `OnlineFixtureBible` served in `FixedListProvider`'s dialect through a `FakeTransport`: its
/// listing is the provider's own, so only the index and the chapters are served.
enum FixedListFixture {
    struct Canon: Codable {
        struct Entry: Codable {
            var id, name: String
            var verses: [Int]
        }

        var canon: [Entry]
    }

    struct Passages: Codable {
        var passages: [String]
    }

    @Sendable static func serve(_ transport: FakeTransport) {
        let id = OnlineFixtureBible.id
        transport.answer("/canon?version=\(id)", body: json(Canon(canon: OnlineFixtureBible.books.map {
            .init(id: $0.book.code, name: $0.name, verses: $0.verseCounts)
        })))
        for book in OnlineFixtureBible.books {
            for (index, verses) in book.chapters.enumerated() {
                let passage = verses.sorted { $0.key < $1.key }.map { "[\($0.key)] \($0.value)" }.joined(separator: " ")
                transport.answer("/texts?q=\(book.book.code)+\(index + 1)&version=\(id)", body: json(Passages(passages: [passage])))
            }
        }
    }

    private static func json(_ value: some Encodable) -> String {
        String(decoding: try! JSONEncoder().encode(value), as: UTF8.self)
    }
}
