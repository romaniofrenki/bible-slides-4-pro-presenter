import Foundation
@testable import OnlineSources
import SlidesCore
import Testing
import TestSupport

private let key = "test-key-5150"
private let service = "Plain"
private let gen = Book(code: "GEN")!

/// One library over a fake transport, with a test clock and a sleep that doesn't wait.
private struct Rig {
    var transport = FakeTransport()
    var keys: CountedKeys
    var clock = TestClock()
    var sleeps = Sleeps()
    var library: OnlineLibrary

    init(_ provider: some OnlineProvider = PlainJSONProvider(), serve: Bool = true, keys: [String: String] = ["plain": key]) {
        self.keys = CountedKeys(keys)
        let (clock, sleeps) = (clock, sleeps)
        library = OnlineLibrary(provider: provider, keys: self.keys, transport: transport,
                                now: { clock.now }, sleep: { try await sleeps.sleep($0) })
        if serve { PlainJSONFixture.serve(transport) }
    }

    /// Genesis's chapter, as the made-up Bible is called by the library.
    func chapter(_ number: Int) async throws -> [Int: String] {
        try await library.chapter(number, of: gen, in: OnlineFixtureBible.id, named: "Made-up Version")
    }

    func sent(_ path: String) -> Int {
        transport.requests.filter { request in
            let components = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)!
            return components.path + (components.query.map { "?" + $0 } ?? "") == path
        }.count
    }
}

private func error(_ body: () async throws -> Void) async -> OnlineError? {
    do {
        try await body()
        return nil
    } catch let error as OnlineError {
        return error
    } catch {
        Issue.record("not an OnlineError: \(error)")
        return nil
    }
}

private let genesis1 = PlainJSONFixture.chapterPath("GEN", 1)
private let genesis2 = PlainJSONFixture.chapterPath("GEN", 2)

@Suite struct OnlineLibraryTests {
    // MARK: - Listing and loading

    @Test func theServiceIsTheProviders() {
        #expect(Rig().library.service == PlainJSONProvider().service)
    }

    @Test func translationsListsEveryPageOfEveryLanguageInOrderEachOnce() async throws {
        let rig = Rig(PlainJSONProvider(languages: ["ru", "en"]), serve: false)
        let listing = { (id: String, language: String) in
            OnlineListing(id: id, name: "N\(id)", abbreviation: "A\(id)", language: language, attribution: nil)
        }
        rig.transport.answer("/api/v2/translations?language=ru",
                             body: PlainJSONFixture.page([listing("5", "ru"), listing("7", "en")], cursor: "r2"))
        rig.transport.answer("/api/v2/translations?language=ru&cursor=r2",
                             body: PlainJSONFixture.page([listing("6", "ru")], cursor: nil))
        rig.transport.answer("/api/v2/translations?language=en",
                             body: PlainJSONFixture.page([listing("7", "en"), listing("8", "en")], cursor: nil))
        #expect(try await rig.library.translations().map(\.id) == ["5", "7", "6", "8"])
    }

    /// A service without a language filter answers its whole list for each language: only the
    /// service's languages (its own and the listings' tags normalized alike) are kept.
    @Test func aListingOutsideTheServicesLanguagesIsLeftOut() async throws {
        let rig = Rig(PlainJSONProvider(languages: ["en", "rus"]), serve: false)
        let listing = { (id: String, language: String) in
            OnlineListing(id: id, name: "N\(id)", abbreviation: "A\(id)", language: language, attribution: nil)
        }
        let everything = PlainJSONFixture.page(
            [listing("5", "en"), listing("6", "de"), listing("7", "ru-RU"), listing("8", "eng"), listing("9", "uk")], cursor: nil
        )
        rig.transport.answer("/api/v2/translations?language=en", body: everything)
        rig.transport.answer("/api/v2/translations?language=rus", body: everything)
        #expect(try await rig.library.translations().map(\.id) == ["5", "7", "8"])
        #expect(await error { _ = try await rig.library.load("6", scheme: nil) }
            == .notAvailable(service: service, translation: "6"))
    }

    @Test func pagingStopsWhenAPageTokenComesAgain() async throws {
        let rig = Rig(serve: false)
        let page = PlainJSONFixture.page(OnlineFixtureBible.pages[0], cursor: "p2")
        rig.transport.answer(PlainJSONFixture.listingPath, body: page)
        rig.transport.answer(PlainJSONFixture.secondPagePath, body: page)
        #expect(try await rig.library.translations().map(\.id) == ["7", "8"])
        #expect(rig.transport.requests.count == 2)
    }

    @Test func loadGivesTheListingsInfoAndTheIndexsBooks() async throws {
        let translation = try await Rig().library.load(OnlineFixtureBible.id, scheme: nil)
        let info = translation.translation
        #expect(info.id == "plain:7")
        #expect(info.name == "Made-up Version")
        #expect(info.shortName == "MUV")
        #expect(info.language == "en")
        #expect(info.attribution == "© Made-up Society. Invented words only.")
        #expect(translation.bookName(Book(code: "PSA")!) == "Tehvel")
        #expect(translation.bookName(Book(code: "1SA")!) == "Primo Saluvan")
    }

    @Test func theSchemeChosenComesFirstThenTheServicesThenTheLanguagesGuess() async throws {
        let configured = Numbering(scheme: "rsc", corrections: [.init(from: "PSA 2:1", to: nil)])
        let rig = Rig(PlainJSONProvider(numberings: ["7": configured]))
        #expect(try await rig.library.load("7", scheme: "eng").translation.numbering == Numbering(scheme: "eng", corrections: []))
        #expect(try await rig.library.load("7", scheme: "rsc").translation.numbering == configured)
        #expect(try await rig.library.load("7", scheme: nil).translation.numbering == configured)
        #expect(try await Rig().library.load("7", scheme: nil).translation.numbering == .guessed(language: "en"))

        let russian = Rig(PlainJSONProvider(languages: ["ru"]))
        var listing = OnlineFixtureBible.listing
        listing.language = "ru"
        russian.transport.answer("/api/v2/translations?language=ru", body: PlainJSONFixture.page([listing], cursor: nil))
        #expect(try await russian.library.load("7", scheme: nil).translation.numbering.scheme == "rsc")
    }

    @Test(arguments: [
        ("ru-RU", "ru"), ("RU", "ru"), ("rus", "ru"), ("ru_RU", "ru"), ("en-US", "en"), ("eng", "en"), ("ENG", "en"),
        ("ukr", "uk"), ("uk-UA", "uk"), ("zh-Hans-CN", "zh"), ("Xx-Qq", "xx"), ("qqq", "qqq"),
    ])
    func aListingsLanguageIsTheTwoLetterLowercaseCodeBeforeAnythingUsesIt(tag: String, code: String) async throws {
        // The service lists the code's language, so the listing is one of its languages.
        let rig = Rig(PlainJSONProvider(languages: [code]))
        var listing = OnlineFixtureBible.listing
        listing.language = tag
        rig.transport.answer("/api/v2/translations?language=\(code)", body: PlainJSONFixture.page([listing], cursor: nil))
        #expect(try await rig.library.translations().map(\.language) == [code])
        let info = try await rig.library.load("7", scheme: nil).translation
        #expect(info.language == code)
        #expect(info.numbering == .guessed(language: code))
    }

    @Test func aTranslationTheListingLacksIsNotAvailable() async {
        let rig = Rig()
        #expect(await error { _ = try await rig.library.load("99", scheme: nil) }
            == .notAvailable(service: service, translation: "99"))
    }

    // MARK: - A translation's details

    @Test func withDetailsLoadReadsTheDetailsAndTheIndexNotTheListing() async throws {
        let rig = Rig(Detailed())
        Detailed.serve(rig.transport)
        let translation = try await rig.library.load(OnlineFixtureBible.id, scheme: nil)
        let info = translation.translation
        #expect(info.id == "plain:7")
        #expect(info.name == "Made-up Version")
        #expect(info.shortName == "MUV")
        #expect(info.language == "en")
        #expect(info.attribution == "© Made-up Society. Invented words only.")
        #expect(info.numbering == .guessed(language: "en"))
        #expect(translation.bookName(Book(code: "PSA")!) == "Tehvel")
        #expect(rig.sent(Detailed.detailsPath("7")) == 1)
        #expect(rig.sent(PlainJSONFixture.indexPath) == 1)
        #expect(rig.sent(PlainJSONFixture.listingPath) == 0)
        #expect(rig.transport.requests.count == 2)
    }

    @Test func theDetailsLanguageIsNormalizedAsTheListingsIs() async throws {
        let rig = Rig(Detailed())
        Detailed.serve(rig.transport, language: "en-US")
        let info = try await rig.library.load("7", scheme: nil).translation
        #expect(info.language == "en")
        #expect(info.numbering == .guessed(language: "en"))
    }

    /// The app's ID is built from the ID asked for, whatever form the details give theirs in.
    @Test func theAppIDIsTheOneAskedForNotTheDetails() async throws {
        let rig = Rig(Detailed())
        Detailed.serve(rig.transport)
        let listing = OnlineFixtureBible.listing
        rig.transport.answer(Detailed.detailsPath("7"), body: """
            {"id": "seven", "name": "\(listing.name)", "abbreviation": "\(listing.abbreviation)", "language": "en"}
            """)
        #expect(try await rig.library.load("7", scheme: nil).translation.id == "plain:7")
    }

    @Test(arguments: [403, 404])
    func detailsRefusedOrNotThereAreNotAvailable(status: Int) async {
        let rig = Rig(Detailed())
        Detailed.serve(rig.transport)
        rig.transport.answer(Detailed.detailsPath("7"), status: status)
        #expect(await error { _ = try await rig.library.load("7", scheme: nil) }
            == .notAvailable(service: service, translation: "7"))
    }

    @Test func theDetailsAreKeptInTheCacheAsEveryAnswerIs() async throws {
        let rig = Rig(Detailed())
        Detailed.serve(rig.transport, headers: ["Cache-Control": "max-age=60"])
        _ = try await rig.library.load("7", scheme: nil)
        _ = try await rig.library.load("7", scheme: nil)
        #expect(rig.sent(Detailed.detailsPath("7")) == 1)
    }

    @Test func detailsThatFailStartTheCoolDownAsEveryRequestDoes() async {
        let rig = Rig(Detailed())
        Detailed.serve(rig.transport)
        rig.transport.answer(Detailed.detailsPath("7"), status: 429)
        #expect(await error { _ = try await rig.library.load("7", scheme: nil) } == .rateLimited(service: service))
        let sent = rig.transport.requests.count
        #expect(await error { _ = try await rig.library.load("7", scheme: nil) } == .rateLimited(service: service))
        #expect(await error { _ = try await rig.chapter(1) } == .rateLimited(service: service))
        #expect(rig.transport.requests.count == sent)
    }

    // MARK: - Requests that differ by more than the URL

    /// The plain provider whose chapters are all POSTs to one URL, told apart by their body.
    private struct Posting: OnlineProvider {
        var plain = PlainJSONProvider()
        var service: OnlineService { plain.service }
        func authorize(_ request: URLRequest, key: String) -> URLRequest { plain.authorize(request, key: key) }
        func translations(language: String, page: String?) -> OnlineCall<OnlinePage> {
            plain.translations(language: language, page: page)
        }
        func index(of translation: String) -> OnlineCall<OnlineIndex> { plain.index(of: translation) }
        func chapter(_ chapter: Int, of book: Book, in translation: String) -> OnlineCall<[Int: String]> {
            guard case let .request(request, decode) = plain.chapter(1, of: book, in: translation).form else {
                fatalError("the plain provider sends a request")
            }
            var post = request
            post.httpMethod = "POST"
            post.httpBody = Data("chapter=\(chapter)".utf8)
            return .request(post, decode: decode)
        }
    }

    @Test func aKeptAnswerIsNotUsedForARequestThatDiffersOnlyInItsBody() async throws {
        let rig = Rig(Posting(), serve: false)
        PlainJSONFixture.serve(rig.transport, verseCounts: false, headers: ["Cache-Control": "max-age=60"])
        _ = try await rig.chapter(1)
        _ = try await rig.chapter(2)
        #expect(rig.sent(genesis1) == 2)
        _ = try await rig.chapter(1)
        _ = try await rig.chapter(2)
        #expect(rig.sent(genesis1) == 2)
        #expect(rig.transport.requests.compactMap(\.httpBody).map { String(decoding: $0, as: UTF8.self) }
            == ["chapter=1", "chapter=2"])
    }

    @Test(.timeLimit(.minutes(1)))
    func twoRequestsThatDifferOnlyInTheirBodyAreBothSent() async throws {
        let rig = Rig(Posting())
        rig.transport.hold(genesis1)
        let fetches = [1, 2].map { chapter in Task { try await rig.chapter(chapter) } }
        await rig.transport.untilOpen(2)
        rig.transport.release(genesis1)
        for fetch in fetches { _ = try await fetch.value }
        #expect(rig.sent(genesis1) == 2)
    }

    // MARK: - The key

    @Test func noKeyIsNoKeyAndNothingIsSent() async {
        let rig = Rig(keys: [:])
        #expect(await error { _ = try await rig.library.translations() } == .noKey(service: service))
        #expect(await error { _ = try await rig.chapter(1) } == .noKey(service: service))
        #expect(rig.transport.requests.isEmpty)
    }

    @Test func anEmptyKeyIsNoKey() async {
        let rig = Rig(keys: ["plain": ""])
        #expect(await error { _ = try await rig.chapter(1) } == .noKey(service: service))
    }

    @Test func aServiceThatNeedsNoKeyRunsWithoutOne() async throws {
        let rig = Rig(PlainJSONProvider(needsKey: false), keys: [:])
        #expect(try await rig.library.translations().count == 3)
        #expect(rig.transport.requests.allSatisfy { $0.value(forHTTPHeaderField: "Authorization") == nil })
    }

    @Test func theKeyIsAttachedTheProvidersWayAndReadOnEveryCall() async throws {
        let rig = Rig()
        _ = try await rig.chapter(1)
        rig.keys.setKey("second-key", for: rig.library.service)
        _ = try await rig.chapter(2)
        #expect(rig.transport.requests.map { $0.value(forHTTPHeaderField: "Authorization") }
            == ["Bearer \(key)", "Bearer second-key"])
        #expect(rig.transport.requests.allSatisfy { !$0.url!.absoluteString.contains("key") })
    }

    // MARK: - The cache

    @Test func aKeptAnswerIsUsedWithoutARequestWhileItIsFresh() async throws {
        let rig = Rig(serve: false)
        PlainJSONFixture.serve(rig.transport, verseCounts: false, headers: ["Cache-Control": "max-age=60"])
        let first = try await rig.chapter(1)
        #expect(try await rig.chapter(1) == first)
        #expect(rig.sent(genesis1) == 1)
        rig.clock.advance(60)
        _ = try await rig.chapter(1)
        #expect(rig.sent(genesis1) == 2)
    }

    @Test func aNewKeyEmptiesTheCache() async throws {
        let rig = Rig(serve: false)
        PlainJSONFixture.serve(rig.transport, verseCounts: false, headers: ["Cache-Control": "max-age=60"])
        _ = try await rig.chapter(1)
        rig.keys.setKey("second-key", for: rig.library.service)
        _ = try await rig.chapter(1)
        #expect(rig.sent(genesis1) == 2)
    }

    /// A negative chapter or verse count from a service would trap where the chapters are built.
    @Test(arguments: [
        OnlineIndex.BookEntry(name: "Orvane", chapters: -1, verseCounts: nil),
        OnlineIndex.BookEntry(name: "Orvane", chapters: 2, verseCounts: [5, -3]),
    ])
    func aNegativeCountInTheIndexIsUnreadable(entry: OnlineIndex.BookEntry) async {
        struct Negative: OnlineProvider {
            var entry: OnlineIndex.BookEntry
            var plain = PlainJSONProvider()
            var service: OnlineService { plain.service }
            func authorize(_ request: URLRequest, key: String) -> URLRequest { plain.authorize(request, key: key) }
            func translations(language: String, page: String?) -> OnlineCall<OnlinePage> {
                plain.translations(language: language, page: page)
            }
            func index(of translation: String) -> OnlineCall<OnlineIndex> { .answer(OnlineIndex(books: [gen: entry])) }
            func chapter(_ chapter: Int, of book: Book, in translation: String) -> OnlineCall<[Int: String]> {
                plain.chapter(chapter, of: book, in: translation)
            }
        }
        let rig = Rig(Negative(entry: entry))
        #expect(await error { _ = try await rig.library.load("7", scheme: nil) }
            == .unreadable(service: service, reason: "a negative chapter or verse count"))
    }

    @Test func anAnswerCallIsUsedAsItIsAndSendsNothing() async throws {
        /// The plain provider, whose index is its own data.
        struct Answering: OnlineProvider {
            var plain = PlainJSONProvider()
            var service: OnlineService { plain.service }
            func authorize(_ request: URLRequest, key: String) -> URLRequest { plain.authorize(request, key: key) }
            func translations(language: String, page: String?) -> OnlineCall<OnlinePage> {
                plain.translations(language: language, page: page)
            }
            func index(of translation: String) -> OnlineCall<OnlineIndex> {
                .answer(OnlineIndex(books: [gen: .init(name: "Answered", chapters: 1, verseCounts: [2])]))
            }
            func chapter(_ chapter: Int, of book: Book, in translation: String) -> OnlineCall<[Int: String]> {
                plain.chapter(chapter, of: book, in: translation)
            }
        }
        let rig = Rig(Answering())
        let translation = try await rig.library.load("7", scheme: nil)
        #expect(translation.bookName(gen) == "Answered")
        #expect(rig.sent(PlainJSONFixture.indexPath) == 0)
    }

    // MARK: - The cool-down

    enum Trigger: Sendable, CustomTestStringConvertible {
        case status(Int)
        case failure(URLError.Code)

        var testDescription: String {
            switch self {
            case let .status(status): "status \(status)"
            case let .failure(code): "URLError \(code.rawValue)"
            }
        }

        func apply(to transport: FakeTransport, at path: String) {
            switch self {
            case let .status(status): transport.answer(path, status: status)
            case let .failure(code): transport.fail(path, with: URLError(code))
            }
        }
    }

    @Test(arguments: [
        (Trigger.status(401), OnlineError.badKey(service: service)),
        (.status(429), .rateLimited(service: service)),
        (.status(503), .serviceFailed(service: service, status: 503)),
        (.failure(.notConnectedToInternet), .offline(service: service)),
        (.failure(.secureConnectionFailed), .connectionFailed(service: service)),
    ])
    func aFailedRequestIsAnsweredWithItsErrorFor30SecondsWithoutARequest(trigger: Trigger, expected: OnlineError) async {
        let rig = Rig()
        trigger.apply(to: rig.transport, at: genesis1)
        #expect(await error { _ = try await rig.chapter(1) } == expected)
        let sent = rig.transport.requests.count
        #expect(await error { _ = try await rig.chapter(2) } == expected)
        #expect(await error { _ = try await rig.library.translations() } == expected)
        rig.clock.advance(29.9)
        #expect(await error { _ = try await rig.chapter(2) } == expected)
        #expect(rig.transport.requests.count == sent)
        rig.clock.advance(0.1)
        #expect(await error { _ = try await rig.chapter(2) } == nil)
        #expect(rig.sent(genesis2) == 1)
    }

    @Test func aNewKeyEndsTheCoolDown() async {
        let rig = Rig()
        rig.transport.answer(genesis1, status: 401)
        #expect(await error { _ = try await rig.chapter(1) } == .badKey(service: service))
        rig.keys.setKey("second-key", for: rig.library.service)
        #expect(await error { _ = try await rig.chapter(2) } == nil)
    }

    @Test(.timeLimit(.minutes(1)))
    func aRequestWaitingForItsTurnIsNotSentOnceTheCoolDownStarts() async {
        let rig = Rig(serve: false)
        let paths = (1...10).map { PlainJSONFixture.chapterPath("GEN", $0) }
        for path in paths {
            rig.transport.answer(path, status: 429)
            rig.transport.hold(path)
        }
        let fetches = (1...10).map { chapter in Task { try await rig.chapter(chapter) } }
        await rig.transport.untilOpen(4)
        await rig.keys.reads.until(10)
        paths.forEach(rig.transport.release)
        for fetch in fetches {
            #expect(await error { _ = try await fetch.value } == .rateLimited(service: service))
        }
        #expect(rig.transport.requests.count <= 4)
    }

    @Test func aListingRefusedAsABadKeyStartsTheCoolDown() async {
        let rig = Rig()
        rig.transport.answer(PlainJSONFixture.listingPath, status: 403)
        #expect(await error { _ = try await rig.library.translations() } == .badKey(service: service))
        let sent = rig.transport.requests.count
        #expect(await error { _ = try await rig.library.translations() } == .badKey(service: service))
        #expect(await error { _ = try await rig.chapter(1) } == .badKey(service: service))
        #expect(rig.transport.requests.count == sent)
    }

    @Test(.timeLimit(.minutes(1)))
    func aFailureUnderTheOldKeyStartsNoCoolDownForTheNewOne() async {
        let rig = Rig()
        rig.transport.answer(genesis1, status: 401)
        rig.transport.hold(genesis1)
        let old = Task { try await rig.chapter(1) }
        await rig.transport.untilOpen(1)
        rig.keys.setKey("second-key", for: rig.library.service)
        #expect(await error { _ = try await rig.chapter(2) } == nil)
        rig.transport.release(genesis1)
        #expect(await error { _ = try await old.value } == .badKey(service: service))
        #expect(await error { _ = try await rig.chapter(2) } == nil)
    }

    @Test(.timeLimit(.minutes(1)))
    func anAnswerUnderTheOldKeyIsNotKeptForTheNewOne() async throws {
        let rig = Rig(serve: false)
        PlainJSONFixture.serve(rig.transport, verseCounts: false, headers: ["Cache-Control": "max-age=60"])
        rig.transport.hold(genesis1)
        let old = Task { try await rig.chapter(1) }
        await rig.transport.untilOpen(1)
        rig.keys.setKey("second-key", for: rig.library.service)
        _ = try await rig.chapter(2)
        rig.transport.release(genesis1)
        _ = try await old.value
        _ = try await rig.chapter(1)
        #expect(rig.sent(genesis1) == 2)
    }

    @Test(.timeLimit(.minutes(1)))
    func aCallWithANewKeyDoesntShareTheOldKeysRequest() async throws {
        let rig = Rig()
        rig.transport.hold(genesis1)
        let old = Task { try await rig.chapter(1) }
        await rig.keys.reads.until(1)
        rig.keys.setKey("second-key", for: rig.library.service)
        let new = Task { try await rig.chapter(1) }
        await rig.keys.reads.until(2)
        rig.transport.release(genesis1)
        _ = try await (old.value, new.value)
        #expect(rig.transport.requests.map { $0.value(forHTTPHeaderField: "Authorization") }
            == ["Bearer \(key)", "Bearer second-key"])
    }

    /// Only a 5xx of the other statuses may pass by itself; a 400 or 422 stays until something changes.
    @Test(arguments: [403, 404, 302, 400, 412, 422])
    func aFailureThatWontPassByItselfStartsNoCoolDown(status: Int) async {
        let rig = Rig()
        rig.transport.answer(genesis1, status: status)
        _ = await error { _ = try await rig.chapter(1) }
        #expect(await error { _ = try await rig.chapter(2) } == nil)
    }

    @Test func aKeptAnswerIsUsedDuringTheCoolDown() async throws {
        let rig = Rig(serve: false)
        PlainJSONFixture.serve(rig.transport, verseCounts: false, headers: ["Cache-Control": "max-age=60"])
        let kept = try await rig.chapter(2)
        rig.transport.answer(genesis1, status: 429)
        _ = await error { _ = try await rig.chapter(1) }
        #expect(try await rig.chapter(2) == kept)
    }

    // MARK: - The request

    @Test func aRequestForAnotherHostIsRefusedBeforeItLeaves() async {
        let rig = Rig(PlainJSONProvider(base: "https://elsewhere.example"))
        #expect(await error { _ = try await rig.chapter(1) }
            == .notAllowedHost(service: service, host: "elsewhere.example", allowed: "api.plain.example"))
        #expect(rig.transport.requests.isEmpty)
    }

    @Test func aRequestWithoutHTTPSIsRefusedBeforeItLeaves() async {
        let rig = Rig(PlainJSONProvider(base: "http://api.plain.example"))
        #expect(await error { _ = try await rig.chapter(1) }
            == .notAllowedHost(service: service, host: "http://api.plain.example", allowed: "api.plain.example"))
        #expect(rig.transport.requests.isEmpty)
    }

    /// A request without a URL is refused as one for another host, before it leaves.
    @Test func aRequestWithoutAURLIsRefusedBeforeItLeaves() async {
        let rig = Rig(NoURLIndex())
        #expect(await error { _ = try await rig.library.load("7", scheme: nil) }
            == .notAllowedHost(service: service, host: "://", allowed: "api.plain.example"))
        #expect(rig.sent(PlainJSONFixture.indexPath) == 0)
    }

    /// A transport's `CancellationError` comes back as it is: not a failed connection, no cool-down.
    @Test func aCancelledSendIsNeitherAFailureOfTheServiceNorACoolDown() async throws {
        let rig = Rig()
        rig.transport.fail(PlainJSONFixture.indexPath, with: CancellationError())
        await #expect(throws: CancellationError.self) { _ = try await rig.library.load("7", scheme: nil) }
        PlainJSONFixture.serve(rig.transport)
        #expect(try await rig.library.load("7", scheme: nil).translation.id == "plain:7")
    }

    @Test(.timeLimit(.minutes(1)))
    func atMostFourRequestsAreOpenAtOnce() async throws {
        let rig = Rig(serve: false)
        let paths = (1...10).map { PlainJSONFixture.chapterPath("GEN", $0) }
        for path in paths {
            rig.transport.answer(path, body: PlainJSONFixture.chapter([1: "kelo"]))
            rig.transport.hold(path)
        }
        let fetches = (1...10).map { chapter in Task { try await rig.chapter(chapter) } }
        await rig.transport.untilOpen(4)
        await rig.keys.reads.until(10)
        paths.forEach(rig.transport.release)
        for fetch in fetches { #expect(try await fetch.value == [1: "kelo"]) }
        #expect(rig.transport.requests.count == 10)
        #expect(rig.transport.mostAtOnce == 4)
    }

    @Test(.timeLimit(.minutes(1)))
    func aChapterBeingFetchedIsAwaitedNotAskedAgain() async throws {
        let rig = Rig(serve: false)
        rig.transport.answer(genesis1, body: PlainJSONFixture.chapter([1: "kelo"]))
        rig.transport.hold(genesis1)
        let fetches = (1...3).map { _ in Task { try await rig.chapter(1) } }
        await rig.keys.reads.until(3)
        rig.transport.release(genesis1)
        for fetch in fetches { #expect(try await fetch.value == [1: "kelo"]) }
        #expect(rig.sent(genesis1) == 1)
    }

    // MARK: - The status

    @Test(arguments: [
        (401, OnlineError.badKey(service: service)),
        (403, .notAvailable(service: service, translation: "Made-up Version")),
        (429, .rateLimited(service: service)),
        (302, .serviceFailed(service: service, status: 302)),
        (400, .serviceFailed(service: service, status: 400)),
        (418, .serviceFailed(service: service, status: 418)),
    ])
    func aStatusIsItsError(status: Int, expected: OnlineError) async {
        let rig = Rig()
        rig.transport.answer(genesis1, status: status)
        #expect(await error { _ = try await rig.chapter(1) } == expected)
        #expect(rig.sent(genesis1) == 1)
        #expect(rig.sleeps.taken.isEmpty)
    }

    @Test func a404ChapterIsEmpty() async throws {
        let rig = Rig()
        rig.transport.answer(genesis1, status: 404)
        #expect(try await rig.chapter(1) == [:])
    }

    @Test func a404IndexIsNotFound() async {
        let rig = Rig()
        rig.transport.answer(PlainJSONFixture.indexPath, status: 404)
        #expect(await error { _ = try await rig.library.load("7", scheme: nil) }
            == .notFound(service: service, what: "translation 7"))
    }

    @Test func a403IndexIsNotAvailableByName() async {
        let rig = Rig()
        rig.transport.answer(PlainJSONFixture.indexPath, status: 403)
        #expect(await error { _ = try await rig.library.load("7", scheme: nil) }
            == .notAvailable(service: service, translation: "Made-up Version"))
    }

    @Test func aListingThatIsntThereOrIsntAllowedSaysSo() async {
        let missing = Rig()
        missing.transport.answer(PlainJSONFixture.listingPath, status: 404)
        #expect(await error { _ = try await missing.library.translations() }
            == .notFound(service: service, what: "translations in en"))
        let refused = Rig()
        refused.transport.answer(PlainJSONFixture.listingPath, status: 403)
        #expect(await error { _ = try await refused.library.translations() } == .badKey(service: service))
    }

    @Test func a5xxIsTriedOnceMoreAfterASecondThenFails() async {
        let rig = Rig()
        rig.transport.answer(genesis1, status: 503)
        #expect(await error { _ = try await rig.chapter(1) } == .serviceFailed(service: service, status: 503))
        #expect(rig.sent(genesis1) == 2)
        #expect(rig.sleeps.taken == [.seconds(1)])
    }

    @Test func a5xxThatPassesOnTheSecondTryAnswers() async throws {
        let rig = Rig()
        rig.transport.answer(genesis1, status: 500)
        let transport = rig.transport
        rig.sleeps.then { transport.answer(genesis1, body: PlainJSONFixture.chapter([1: "kelo"])) }
        #expect(try await rig.chapter(1) == [1: "kelo"])
        #expect(rig.sent(genesis1) == 2)
    }

    // MARK: - Transport failures

    @Test(arguments: [
        URLError.Code.notConnectedToInternet, .networkConnectionLost, .cannotFindHost, .cannotConnectToHost, .timedOut,
        .dnsLookupFailed, .dataNotAllowed,
    ])
    func aFailureThatMeansNoNetworkIsOffline(code: URLError.Code) async {
        let rig = Rig()
        rig.transport.fail(genesis1, with: URLError(code))
        #expect(await error { _ = try await rig.chapter(1) } == .offline(service: service))
    }

    @Test func anyOtherFailureIsConnectionFailedWithoutTheSystemsDescription() async {
        struct Odd: Error {}
        let withURL = URLError(.badServerResponse, userInfo: [NSURLErrorFailingURLStringErrorKey: "https://x/?key=\(key)"])
        for failure in [withURL, Odd()] as [any Error] {
            let rig = Rig()
            rig.transport.fail(genesis1, with: failure)
            let failed = await error { _ = try await rig.chapter(1) }
            #expect(failed == .connectionFailed(service: service))
            let sentence = failed?.sentence(themeFile: "") ?? ""
            #expect(!sentence.contains(key))
        }
    }

    @Test func theTransportsOwnRefusalPassesThrough() async {
        let rig = Rig()
        rig.transport.fail(genesis1, with: OnlineError.networkInTests)
        #expect(await error { _ = try await rig.chapter(1) } == .networkInTests)
    }

    // MARK: - Decoding and cleaning

    @Test(arguments: [
        ("{}", #"no "verses""#),
        (#"{"verses": "secret-words"}"#, #"unexpected "verses""#),
        ("<html>secret-words</html>", "not JSON"),
    ])
    func anAnswerThatCantBeReadIsUnreadableWithItsReasonNeverItsBytes(body: String, reason: String) async {
        let rig = Rig()
        rig.transport.answer(genesis1, body: body)
        #expect(await error { _ = try await rig.chapter(1) } == .unreadable(service: service, reason: reason))
    }

    @Test func aProvidersOwnReasonIsKept() async {
        struct Strict: OnlineProvider {
            var plain = PlainJSONProvider()
            var service: OnlineService { plain.service }
            func authorize(_ request: URLRequest, key: String) -> URLRequest { request }
            func translations(language: String, page: String?) -> OnlineCall<OnlinePage> {
                plain.translations(language: language, page: page)
            }
            func index(of translation: String) -> OnlineCall<OnlineIndex> { plain.index(of: translation) }
            func chapter(_ chapter: Int, of book: Book, in translation: String) -> OnlineCall<[Int: String]> {
                .request(URLRequest(url: URL(string: "https://api.plain.example/c")!)) { _ in
                    throw OnlineError.unreadable(service: "", reason: "no verse markers")
                }
            }
        }
        let rig = Rig(Strict())
        rig.transport.answer("/c", body: "x")
        #expect(await error { _ = try await rig.chapter(1) } == .unreadable(service: service, reason: "no verse markers"))
    }

    @Test func versesAndTitlesAreCleanedAndAVerseWithoutWordsIsLeftOut() async throws {
        let rig = Rig()
        rig.transport.answer(genesis1, body: PlainJSONFixture.chapter([0: "  Tehvel\n ana ", 1: "kelo\t\tvesh", 2: " \n "]))
        #expect(try await rig.chapter(1) == [0: "Tehvel ana", 1: "kelo vesh"])
    }
}

/// The plain provider, but its index request has no URL.
private struct NoURLIndex: OnlineProvider {
    let plain = PlainJSONProvider()
    var service: OnlineService { plain.service }

    func authorize(_ request: URLRequest, key: String) -> URLRequest { plain.authorize(request, key: key) }

    func translations(language: String, page: String?) -> OnlineCall<OnlinePage> {
        plain.translations(language: language, page: page)
    }

    func index(of translation: String) -> OnlineCall<OnlineIndex> {
        var request = URLRequest(url: URL(string: "https://api.plain.example/")!)
        request.url = nil
        return .request(request) { _ in OnlineIndex(books: [:]) }
    }

    func chapter(_ chapter: Int, of book: Book, in translation: String) -> OnlineCall<[Int: String]> {
        plain.chapter(chapter, of: book, in: translation)
    }
}
