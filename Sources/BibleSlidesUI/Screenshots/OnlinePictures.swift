import Foundation
import OnlineSources
import SlidesCore

/// The screenshot walk's online service: a made-up provider over a transport in memory, its typed
/// and built-in keys in `MemoryKeyStore`s. Nothing leaves the process and the Keychain is never read: the pictures of
/// the Translations sheet's `Online` group show made-up Bibles, and a made-up key only as dots.
/// The walk says what the next listing answers (`reply`), or holds it to show the check.
final class OnlinePictures: Transport, @unchecked Sendable {
    /// What a listing request gets.
    enum Reply {
        /// The 25 made-up translations.
        case listing
        /// That status, with no body.
        case status(Int)
        /// No network.
        case offline
        /// Nothing until `release()`: the key is being checked.
        case held
    }

    /// The made-up service, whose key the walk sets and removes.
    static let service = MadeUpProvider().service

    /// The typed key, which the walk saves and removes through the sheet.
    let keys = MemoryKeyStore()
    /// The built-in key: none until the walk gives one.
    let builtInKeys = MemoryKeyStore()
    /// The model's store and the library's: the typed key over the built-in one.
    var appKeys: LayeredKeyStore { LayeredKeyStore(typed: keys, builtIn: builtInKeys) }
    private let lock = NSLock()
    private var nextReply = Reply.listing
    private var waiting: [CheckedContinuation<Void, Never>] = []
    private var heldCount = 0

    /// The one library over this service, for the walk's catalog.
    private(set) lazy var library = OnlineLibrary(provider: MadeUpProvider(), keys: appKeys, transport: self, sleep: { _ in })

    var reply: Reply {
        get { lock.withLock { nextReply } }
        set { lock.withLock { nextReply = newValue } }
    }

    /// Requests waiting for `release()`.
    var held: Int { lock.withLock { heldCount } }

    /// Answers the held requests with the listing, and the next ones too.
    func release() {
        let released = lock.withLock {
            nextReply = .listing
            heldCount = 0
            defer { waiting = [] }
            return waiting
        }
        for request in released { request.resume() }
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        var status = 200
        switch reply {
        case .listing: break
        case let .status(code): status = code
        case .offline: throw URLError(.notConnectedToInternet)
        case .held:
            await withCheckedContinuation { continuation in
                lock.withLock {
                    waiting.append(continuation)
                    heldCount += 1
                }
            }
        }
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
        return (Data(), response)
    }
}

/// The walk's made-up service: its listing is one request for each language (the body isn't read: the 25
/// translations are here, each asked for by its language), its index and chapters are answered without one: John and the Psalms, every verse a
/// made-up line.
struct MadeUpProvider: OnlineProvider {
    let service = OnlineService(id: "madeup", name: "Made-up Bibles", host: "api.madeup.invalid", needsKey: true,
                                languages: Self.languages, numberings: [:])

    /// The languages its listings use; like a real service's, a listing asks for one at a time.
    static let languages = ["en", "ru", "de", "es", "uk"]

    func authorize(_ request: URLRequest, key: String) -> URLRequest {
        var request = request
        request.setValue(key, forHTTPHeaderField: "X-Made-Up-Key")
        return request
    }

    func translations(language: String, page: String?) -> OnlineCall<OnlinePage> {
        .request(URLRequest(url: URL(string: "https://api.madeup.invalid/bibles?language=\(language)")!)) { _ in
            OnlinePage(translations: Self.listings.filter { $0.language == language }, nextPage: nil)
        }
    }

    func index(of translation: String) -> OnlineCall<OnlineIndex> {
        .answer(OnlineIndex(books: [
            Book(code: "JHN")!: .init(name: "John", chapters: 21, verseCounts: Array(repeating: 50, count: 21)),
            Book(code: "PSA")!: .init(name: "Psalms", chapters: 150, verseCounts: Array(repeating: 30, count: 150)),
        ]))
    }

    func chapter(_ chapter: Int, of book: Book, in translation: String) -> OnlineCall<[Int: String]> {
        .answer(Dictionary(uniqueKeysWithValues: (1...50).map { ($0, "Made-up words \(chapter):\($0).") }))
    }

    /// 25 made-up translations in five languages, one of them with a single translation; one
    /// with a Cyrillic name; the first English one with a long notice, one with none.
    static let listings: [OnlineListing] = {
        let longNotice = """
        Made-up American Version. Text © 2026 the Made-up Bible Society.
        Used by permission of its made-up publisher. All rights reserved worldwide.
        No part of this made-up text may be copied, stored or shown without the notice above,
        except in the presentations of a congregation that uses it in worship,
        where this notice is shown once with the verses.
        """
        let english = ["Made-up American Version", "Made-up Common Bible", "Made-up Easy Reading", "Made-up Living Words",
                       "Made-up Modern English", "Made-up Plain Version", "Made-up Standard Bible", "Made-up Study Bible"]
        let russian = ["Выдуманный перевод", "Made-up Russian Modern", "Made-up Russian Plain", "Made-up Synodal Revised",
                       "Made-up Russian Study", "Made-up Russian Easy"]
        let german = ["Made-up German Bible", "Made-up German Modern", "Made-up German Plain", "Made-up German Study"]
        let spanish = ["Made-up Spanish Bible", "Made-up Spanish Modern", "Made-up Spanish Plain", "Made-up Spanish Easy",
                       "Made-up Spanish Study", "Made-up Spanish Living"]
        let ukrainian = ["Made-up Ukrainian Bible"]
        var listings: [OnlineListing] = []
        for (language, names) in [("en", english), ("ru", russian), ("de", german), ("es", spanish), ("uk", ukrainian)] {
            for name in names {
                let id = String(listings.count + 1)
                let abbreviation = "M" + name.split(separator: " ").dropFirst().map { String($0.prefix(1)) }.joined()
                let notice: String? = id == "1" ? longNotice : id == "2" ? nil : "Text © 2026 the Made-up Bible Society."
                listings.append(OnlineListing(id: id, name: name, abbreviation: abbreviation, language: language,
                                              attribution: notice))
            }
        }
        return listings
    }()
}
