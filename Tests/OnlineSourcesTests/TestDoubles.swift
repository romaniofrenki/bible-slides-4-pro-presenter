import Foundation
@testable import OnlineSources
import SlidesCore
import TestSupport

/// A clock the test moves by hand.
final class TestClock: @unchecked Sendable {
    private let lock = NSLock()
    private var time = Date(timeIntervalSinceReferenceDate: 0)
    var now: Date { lock.withLock { time } }
    func advance(_ seconds: TimeInterval) { lock.withLock { time += seconds } }
}

/// A sleep that doesn't wait: it records how long it was asked to sleep, then runs `then` (a test
/// changes an answer between two tries with it).
final class Sleeps: @unchecked Sendable {
    private let lock = NSLock()
    private var asked: [Duration] = []
    private var action: (@Sendable () -> Void)?

    var taken: [Duration] { lock.withLock { asked } }

    func then(_ action: @escaping @Sendable () -> Void) {
        lock.withLock { self.action = action }
    }

    func sleep(_ duration: Duration) async throws {
        let action = lock.withLock {
            asked.append(duration)
            return self.action
        }
        action?()
    }
}

/// A memory key store that counts its reads: the library reads the key once at the start of each
/// call, so a test waits on `reads` until that many calls have started.
final class CountedKeys: KeyStore, @unchecked Sendable {
    private let keys: MemoryKeyStore
    let reads = Tally()

    init(_ keys: [String: String]) {
        self.keys = MemoryKeyStore(keys)
    }

    func key(for service: OnlineService) -> String? {
        defer { reads.add() }
        return keys.key(for: service)
    }

    func setKey(_ key: String?, for service: OnlineService) {
        keys.setKey(key, for: service)
    }
}

/// `call` with its value changed by `transform`.
func mapped<A, B>(_ call: OnlineCall<A>, _ transform: @escaping @Sendable (A) -> B) -> OnlineCall<B> {
    switch call.form {
    case let .request(request, decode): .request(request) { try transform(decode($0)) }
    case let .answer(value): .answer(transform(value))
    }
}

/// The plain provider with a translation's details, at `/api/v2/translations/<id>` as
/// `{"id", "name", "abbreviation", "language", "notice"}`; its listing leaves every notice out, as
/// YouVersion's does. `slip` shows the contract catches details that differ from the listing.
struct Detailed: OnlineProvider {
    enum Slip: Sendable { case none, detailsLoseTheNotice, detailsNameAnother, detailsReadAnything }

    var slip = Slip.none
    var plain = PlainJSONProvider()
    var service: OnlineService { plain.service }

    static func detailsPath(_ translation: String) -> String { "/api/v2/translations/\(translation)" }

    /// The plain fixture, and the made-up Bible's details with `headers`; its `language` as given.
    static func serve(_ transport: FakeTransport, language: String = OnlineFixtureBible.listing.language,
                      headers: [String: String] = [:]) {
        PlainJSONFixture.serve(transport, verseCounts: false, headers: headers)
        let listing = OnlineFixtureBible.listing
        let details: [String: Any] = [
            "id": listing.id, "name": listing.name, "abbreviation": listing.abbreviation, "language": language,
            "notice": listing.attribution ?? NSNull(),
        ]
        let body = String(decoding: try! JSONSerialization.data(withJSONObject: details), as: UTF8.self)
        transport.answer(detailsPath(listing.id), headers: headers, body: body)
    }

    func authorize(_ request: URLRequest, key: String) -> URLRequest { plain.authorize(request, key: key) }

    func translations(language: String, page: String?) -> OnlineCall<OnlinePage> {
        mapped(plain.translations(language: language, page: page)) { page in
            OnlinePage(translations: page.translations.map { listing in
                var listing = listing
                listing.attribution = nil
                return listing
            }, nextPage: page.nextPage)
        }
    }

    func translation(_ id: String) -> OnlineCall<OnlineListing>? {
        let request = URLRequest(url: URL(string: "https://\(service.host)\(Self.detailsPath(id))")!)
        return .request(request) { [slip] data in
            if slip == .detailsReadAnything { return OnlineFixtureBible.listing }
            let item = try JSONDecoder().decode(PlainJSONProvider.Listing.Item.self, from: data)
            return OnlineListing(id: item.id, name: slip == .detailsNameAnother ? "Another Version" : item.name,
                                 abbreviation: item.abbreviation, language: item.language,
                                 attribution: slip == .detailsLoseTheNotice ? nil : item.notice)
        }
    }

    func index(of translation: String) -> OnlineCall<OnlineIndex> { plain.index(of: translation) }

    func chapter(_ chapter: Int, of book: Book, in translation: String) -> OnlineCall<[Int: String]> {
        plain.chapter(chapter, of: book, in: translation)
    }
}
