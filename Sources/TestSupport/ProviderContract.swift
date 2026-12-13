import Foundation
import OnlineSources
import SlidesCore

/// What every provider must give the library, checked over a `FakeTransport` that serves
/// `OnlineFixtureBible` in the provider's dialect: the listing across two pages (without notices,
/// when the provider gives a translation's details); the made-up Bible loaded with its info (from
/// the details when the provider gives them: the same translation as listed, its notice kept), names and counts (the fixture's, or 300s unless it serves them); every verse's text, verse 0, a missing verse as nil;
/// a 404 chapter as empty; each status and transport failure as its `OnlineError`; a 403 or 404 on the
/// details as `notAvailable`, details that can't be read as `unreadable`; no request to
/// another host; the key in no call's unauthorized request (URL, headers or body: it is attached
/// by `authorize`, in a header or a query item, the service's way). Each provider's test runs it in one line:
///
///     #expect(await ProviderContract.failures(of: MyProvider(), serving: MyFixture.serve) == [])
///
/// `serve` answers the listing, the details (when the provider asks for them), the index and every
/// chapter of the made-up Bible, as the provider asks for them. Each failure is one sentence naming the case.
public enum ProviderContract {
    /// The key every check uses; it must appear in no call's unauthorized request. Public so a
    /// test of the contract can plant it.
    public static let key = "contract-key-3141"

    /// `withVerseCounts`: the index `serve` gives has every chapter's verse count, so the loaded
    /// translation must have them too, not 300s.
    public static func failures(
        of provider: any OnlineProvider, serving serve: @escaping @Sendable (FakeTransport) -> Void,
        withVerseCounts: Bool = false
    ) async -> [String] {
        let check = Check(provider: provider, serve: serve, withVerseCounts: withVerseCounts)
        await check.run()
        return check.failures
    }
}

/// One run of the contract: its libraries' transports and what failed.
private final class Check {
    let provider: any OnlineProvider
    /// The provider, recording each request it builds as `authorize` receives it, unauthorized.
    private let built: BuiltRequests
    let serve: @Sendable (FakeTransport) -> Void
    let withVerseCounts: Bool
    private(set) var failures: [String] = []
    private var transports: [FakeTransport] = []

    init(provider: any OnlineProvider, serve: @escaping @Sendable (FakeTransport) -> Void, withVerseCounts: Bool) {
        self.provider = provider
        built = BuiltRequests(provider)
        self.serve = serve
        self.withVerseCounts = withVerseCounts
    }

    private var service: OnlineService { provider.service }
    private let id = OnlineFixtureBible.id
    private let firstVerse = VerseLocation(book: Book(code: "GEN")!, chapter: 1, verse: 1)

    func run() async {
        await listing()
        await loading()
        await text()
        let paths = await paths()
        if let chapter = paths.chapter { await failuresOfChapters(at: chapter) }
        if let index = paths.index { await failuresOfTheIndex(at: index) }
        if let details = paths.details { await failuresOfTheDetails(at: details) }
        requestsStayedOnTheHost()
        theKeyStayedOutOfTheCalls()
    }

    // MARK: - The cases

    private func listing() async {
        let (library, transport) = rig()
        do {
            // A provider with details may leave the notice out of its listing, as YouVersion's does.
            let listed = try await library.translations().map { listing in
                var listing = listing
                if hasDetails(listing.id), listing.attribution == nil {
                    listing.attribution = OnlineFixtureBible.pages.joined().first { $0.id == listing.id }?.attribution
                }
                return listing
            }
            let expected = OnlineFixtureBible.pages.flatMap { $0 }
            if listed != expected { fail("the listing gave \(listed.map(\.id)), not \(expected.map(\.id)) (or their details differ)") }
            // A listing given as an answer sends no request; one sent as requests must read both pages.
            if transport.requests.count == 1 { fail("the listing wasn't read over its two pages") }
        } catch {
            fail("the listing failed: \(said(error, transport))")
        }
    }

    private func loading() async {
        let (library, transport) = rig()
        do {
            let translation = try await library.load(id, numbering: nil)
            let listing = OnlineFixtureBible.listing
            let expected = TranslationInfo(
                id: "\(service.id):\(id)", name: listing.name, shortName: listing.abbreviation, language: listing.language,
                numbering: service.numberings[id] ?? .guessed(language: listing.language), attribution: listing.attribution
            )
            if translation.translation != expected {
                let from = hasDetails(id) ? " (from the translation's details)" : ""
                fail("the loaded info\(from) is \(translation.translation), not \(expected)")
            }
            for book in OnlineFixtureBible.books {
                let name = translation.bookName(book.book)
                if name != book.name { fail("\(book.book.code)'s name is \(quoted(name)), not \(quoted(book.name))") }
                let counts = translation.verseCounts(in: book.book)
                let unknown = Array(repeating: OnlineTranslation.unknownVerseCount, count: book.chapters.count)
                if withVerseCounts, counts != book.verseCounts {
                    fail("\(book.book.code)'s verse counts are \(counts), not \(book.verseCounts)")
                } else if counts != book.verseCounts && counts != unknown {
                    fail("\(book.book.code)'s verse counts are \(counts), not \(book.verseCounts) (or \(unknown) unknown)")
                }
            }
            let extra = Book.all.filter { book in
                translation.bookName(book) != nil && !OnlineFixtureBible.books.contains { $0.book == book }
            }
            if !extra.isEmpty { fail("the index has \(extra.map(\.code)), which the made-up Bible lacks") }
        } catch {
            fail("loading the made-up Bible failed: \(said(error, transport))")
        }
    }

    private func text() async {
        let (library, transport) = rig()
        do {
            let fetched = try await library.load(id, numbering: nil).withText(of: OnlineFixtureBible.locations)
            let wrong = OnlineFixtureBible.locations.sorted().compactMap { location -> String? in
                let got = fetched.text(at: location)
                let expected = OnlineFixtureBible.text(at: location)
                guard got != expected else { return nil }
                return "\(location.book.code) \(location.chapter):\(location.verse) is \(quoted(got)), not \(quoted(expected))"
            }
            if !wrong.isEmpty {
                fail("\(wrong.count) verses read wrong: " + wrong.prefix(5).joined(separator: "; "))
            }
            for book in OnlineFixtureBible.books where fetched.verseCounts(in: book.book) != book.verseCounts {
                fail("\(book.book.code)'s verse counts after the fetch are \(fetched.verseCounts(in: book.book)), not \(book.verseCounts)")
            }
        } catch {
            fail("fetching the made-up Bible's text failed: \(said(error, transport))")
        }
    }

    /// The details' request, the index's and the first chapter's, as the provider makes them, each told
    /// apart by its own failure; nil for one the provider doesn't give or answers itself (no request,
    /// so no status to check).
    private func paths() async -> (details: String?, index: String?, chapter: String?) {
        let (library, transport) = rig()
        let sent = { transport.requests.map(FakeTransport.pathAndQuery(of:)) }
        do {
            _ = try await library.translations()
            let listed = Set(sent())
            let before = sent().count
            let translation = try await library.load(id, numbering: nil)
            let loading = sent().dropFirst(before).filter { !listed.contains($0) }
            var details: String?
            var index: String?
            for path in loading {
                if hasDetails(id) { await kind(of: path, details: &details, index: &index) } else { index = path }
            }
            let fetching = sent().count
            _ = try await translation.withText(of: [firstVerse])
            return (details, index, sent().count > fetching ? sent().last : nil)
        } catch {
            fail("finding the details', the index's and a chapter's requests failed: \(said(error, transport))")
            return (nil, nil, nil)
        }
    }

    /// Which of `load`'s requests `path` is, by what a 404 on it gives: the details' `notAvailable`,
    /// the index's `notFound`; not by the order they came in.
    private func kind(of path: String, details: inout String?, index: inout String?) async {
        let (library, _) = rig { $0.answer(path, status: 404) }
        do {
            _ = try await library.load(id, numbering: nil)
        } catch let error as OnlineError {
            switch error {
            case .notAvailable: details = path
            case .notFound: index = path
            default: break
            }
        } catch {}
    }

    private func failuresOfChapters(at path: String) async {
        let (library, _) = rig { $0.answer(path, status: 404) }
        do {
            let fetched = try await library.load(id, numbering: nil).withText(of: [firstVerse])
            if let text = fetched.text(at: firstVerse) { fail("a 404 chapter isn't empty: GEN 1:1 is \(quoted(text))") }
        } catch {
            fail("a 404 chapter failed instead of being empty: \(said(error, nil))")
        }
        let name = OnlineFixtureBible.listing.name
        let cases: [(String, (FakeTransport) -> Void, OnlineError?)] = [
            ("a 401 chapter", { $0.answer(path, status: 401) }, .badKey(service: service.name)),
            ("a 403 chapter", { $0.answer(path, status: 403) }, .notAvailable(service: service.name, translation: name)),
            ("a 429 chapter", { $0.answer(path, status: 429) }, .rateLimited(service: service.name)),
            ("a 500 chapter", { $0.answer(path, status: 500) }, .serviceFailed(service: service.name, status: 500)),
            ("a 302 chapter", { $0.answer(path, status: 302) }, .serviceFailed(service: service.name, status: 302)),
            ("a chapter with no network", { $0.fail(path, with: URLError(.notConnectedToInternet)) }, .offline(service: service.name)),
            ("a chapter whose connection failed", { $0.fail(path, with: URLError(.badServerResponse)) },
             .connectionFailed(service: service.name)),
            ("a chapter that can't be read", { $0.answer(path, body: "\u{1}not an answer") }, nil),
        ]
        for (what, change, expected) in cases {
            let (library, _) = rig(change)
            do {
                let translation = try await library.load(id, numbering: nil)
                _ = try await translation.withText(of: [firstVerse])
                fail("\(what) gave no error")
            } catch {
                expect(error, expected, for: what)
            }
        }
    }

    private func failuresOfTheIndex(at path: String) async {
        let cases: [(String, (FakeTransport) -> Void, OnlineError?)] = [
            ("a 404 index", { $0.answer(path, status: 404) }, .notFound(service: service.name, what: "translation \(id)")),
            ("an index that can't be read", { $0.answer(path, body: "\u{1}not an answer") }, nil),
        ]
        for (what, change, expected) in cases {
            let (library, _) = rig(change)
            do {
                _ = try await library.load(id, numbering: nil)
                fail("\(what) gave no error")
            } catch {
                expect(error, expected, for: what)
            }
        }
    }

    private func failuresOfTheDetails(at path: String) async {
        let notAvailable = OnlineError.notAvailable(service: service.name, translation: id)
        let cases: [(String, (FakeTransport) -> Void, OnlineError?)] = [
            ("details refused with a 403", { $0.answer(path, status: 403) }, notAvailable),
            ("details not found (a 404)", { $0.answer(path, status: 404) }, notAvailable),
            ("details that can't be read", { $0.answer(path, body: "\u{1}not an answer") }, nil),
        ]
        for (what, change, expected) in cases {
            let (library, _) = rig(change)
            do {
                _ = try await library.load(id, numbering: nil)
                fail("\(what) gave no error")
            } catch {
                expect(error, expected, for: what)
            }
        }
    }

    private func requestsStayedOnTheHost() {
        let requests = transports.flatMap(\.requests).compactMap(\.url)
        if let stray = requests.first(where: { $0.scheme != "https" || $0.host() != service.host }) {
            fail("a request went to \(stray.scheme ?? "")://\(stray.host() ?? ""), not https://\(service.host)")
        }
    }

    /// The requests the provider built, before `authorize`, hold no key: not in the URL, a header or the body.
    private func theKeyStayedOutOfTheCalls() {
        let key = ProviderContract.key
        let leaking = built.requests.first { request in
            var parts = [request.url?.absoluteString ?? "", request.httpBody.map { String(decoding: $0, as: UTF8.self) } ?? ""]
            for (name, value) in request.allHTTPHeaderFields ?? [:] { parts += [name, value] }
            return parts.contains { $0.contains(key) }
        }
        if let leaking { fail("the key is in a call's request: \(leaking.url?.path() ?? "")") }
    }

    // MARK: - Helpers

    /// A library over a new transport serving the made-up Bible, then `change`d.
    private func rig(_ change: (FakeTransport) -> Void = { _ in }) -> (OnlineLibrary, FakeTransport) {
        let transport = FakeTransport()
        serve(transport)
        change(transport)
        transports.append(transport)
        let library = OnlineLibrary(provider: built, keys: MemoryKeyStore([service.id: ProviderContract.key]),
                                    transport: transport, sleep: { _ in })
        return (library, transport)
    }

    /// `expected` nil means any `unreadable`.
    private func expect(_ error: any Error, _ expected: OnlineError?, for what: String) {
        switch (error as? OnlineError, expected) {
        case let (got?, expected?) where got == expected: return
        case (.unreadable?, nil): return
        default:
            let wanted = expected.map { quoted($0.sentence(themeFile: "")) } ?? "unreadable"
            fail("\(what) gave \(quoted(said(error, nil))), not \(wanted)")
        }
    }

    /// Whether the provider gives the translation's details.
    private func hasDetails(_ translation: String) -> Bool {
        provider.translation(translation) != nil
    }

    private func fail(_ what: String) {
        failures.append("\(service.name): \(what)")
    }

    /// The error's sentence; for a failed connection, the last request too, which the fixture may not serve.
    private func said(_ error: any Error, _ transport: FakeTransport?) -> String {
        let sentence = (error as? OnlineError)?.sentence(themeFile: "") ?? String(describing: error)
        guard case .connectionFailed? = error as? OnlineError, let last = transport?.requests.last else { return sentence }
        return "\(sentence) (the last request, \(FakeTransport.pathAndQuery(of: last)), may not be served)"
    }

    private func quoted(_ text: String?) -> String {
        text.map { "\"\($0)\"" } ?? "nil"
    }
}

/// A provider that passes everything to `provider` and records each request given to `authorize`:
/// the request a call built, before the key is attached.
private final class BuiltRequests: OnlineProvider, @unchecked Sendable {
    private let provider: any OnlineProvider
    private let lock = NSLock()
    private var seen: [URLRequest] = []

    init(_ provider: any OnlineProvider) {
        self.provider = provider
    }

    var requests: [URLRequest] { lock.withLock { seen } }
    var service: OnlineService { provider.service }

    func authorize(_ request: URLRequest, key: String) -> URLRequest {
        lock.withLock { seen.append(request) }
        return provider.authorize(request, key: key)
    }

    func translations(language: String, page: String?) -> OnlineCall<OnlinePage> {
        provider.translations(language: language, page: page)
    }

    func translation(_ id: String) -> OnlineCall<OnlineListing>? { provider.translation(id) }

    func index(of translation: String) -> OnlineCall<OnlineIndex> { provider.index(of: translation) }

    func chapter(_ chapter: Int, of book: Book, in translation: String) -> OnlineCall<[Int: String]> {
        provider.chapter(chapter, of: book, in: translation)
    }
}
