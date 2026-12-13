import Foundation
import SlidesCore

/// Runs one provider: lists its translations, loads one as an `OnlineTranslation`, and fetches its
/// chapters. Every call goes the same way: the key (read every time; a new one empties the cache
/// and ends the cool-down), the cache, the cool-down, the request (checked for `https` and the
/// service's host, at most 4 at once, one per request and key however many ask), the status, the
/// decoding, and, for a chapter, the cleaning. An answer or failure that comes back after the key
/// changed is given to its callers but neither kept nor allowed to start the cool-down.
public actor OnlineLibrary {
    /// How long every request that would be sent fails at once after a request failed with a
    /// failure that may pass.
    static let coolDown: TimeInterval = 30
    /// The most requests open at one time.
    static let mostAtOnce = 4

    private let provider: any OnlineProvider
    private let keys: any KeyStore
    private let transport: any Transport
    private let now: @Sendable () -> Date
    private let sleep: @Sendable (Duration) async throws -> Void

    private var cache: HTTPCache
    private var lastKey: String?
    private var coolingDown: (error: OnlineError, until: Date)?
    private var inFlight: [Asked: Task<Outcome, any Error>] = [:]
    private var open = 0
    private var waiting: [CheckedContinuation<Void, Never>] = []

    /// `now` and `sleep`: the clock and the wait before a 5xx is tried again; tests give their own.
    public init(
        provider: any OnlineProvider, keys: any KeyStore, transport: any Transport,
        now: @escaping @Sendable () -> Date = Date.init,
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.provider = provider
        self.keys = keys
        self.transport = transport
        self.now = now
        self.sleep = sleep
        cache = HTTPCache(now: now)
    }

    /// The provider's.
    public nonisolated var service: OnlineService { provider.service }

    /// Every page of the translations the key may use, for each of the service's languages in
    /// order, each translation once. Each listing's language is normalized here, once, to the
    /// two-letter lowercase code the core matches on (`ru-RU`, `RU`, `rus` are `ru`); a tag
    /// Foundation has no two-letter code for is kept, lowercased. Only the service's languages
    /// (normalized alike) are kept: a service without a language filter answers its whole list.
    public func translations() async throws -> [OnlineListing] {
        var listed: [OnlineListing] = []
        var seen: Set<String> = []
        let languages = Set(service.languages.map(Self.twoLetterLanguage))
        for language in service.languages {
            var page: String?
            var tokens: Set<String> = []
            repeat {
                let answer = try await value(
                    of: provider.translations(language: language, page: page),
                    notFound: .failure(.notFound(service: service.name, what: "translations in \(language)")),
                    forbidden: .badKey(service: service.name)
                )
                listed += answer.translations.map(Self.normalized).filter {
                    languages.contains($0.language) && seen.insert($0.id).inserted
                }
                page = answer.nextPage
            } while page.map { tokens.insert($0).inserted } ?? false
        }
        return listed
    }

    /// The translation with its details (the provider's details call when it gives one, else its
    /// listing), its index and its numbering by the `scheme` chosen (the catalog's stored choice),
    /// if any (`OnlineService.numbering(for:scheme:)`). Not listed, or details refused or not found, is
    /// `notAvailable`; a negative chapter or verse count in the index is `unreadable`. The app's ID
    /// is built from `translation`, whatever form the details give theirs in.
    public func load(_ translation: String, scheme: String?) async throws -> OnlineTranslation {
        let listing = try await details(of: translation)
        let index = try await value(
            of: provider.index(of: translation),
            notFound: .failure(.notFound(service: service.name, what: "translation \(translation)")),
            forbidden: .notAvailable(service: service.name, translation: listing.name)
        )
        let counts = index.books.values.flatMap { [$0.chapters] + ($0.verseCounts ?? []) }
        if counts.contains(where: { $0 < 0 }) {
            throw OnlineError.unreadable(service: service.name, reason: "a negative chapter or verse count")
        }
        let info = TranslationInfo(
            id: service.translationID(translation), name: listing.name, shortName: listing.abbreviation,
            language: listing.language,
            numbering: service.numbering(for: listing, scheme: scheme),
            attribution: listing.attribution
        )
        return OnlineTranslation(info: info, serviceID: translation, index: index, library: self)
    }

    /// The translation as its details call gives it, else as listed.
    private func details(of translation: String) async throws -> OnlineListing {
        let notAvailable = OnlineError.notAvailable(service: service.name, translation: translation)
        if let call = provider.translation(translation) {
            return Self.normalized(try await value(of: call, notFound: .failure(notAvailable), forbidden: notAvailable))
        }
        guard let listing = try await translations().first(where: { $0.id == translation }) else { throw notAvailable }
        return listing
    }

    /// The listing with its language normalized.
    private static func normalized(_ listing: OnlineListing) -> OnlineListing {
        var listing = listing
        listing.language = twoLetterLanguage(listing.language)
        return listing
    }

    /// The tag's primary subtag as a two-letter lowercase code. Foundation's `Locale.LanguageCode`
    /// maps a three-letter ISO 639-2 code (`rus`) to its two-letter one; no table of ours.
    private static func twoLetterLanguage(_ tag: String) -> String {
        let primary = tag.split(whereSeparator: { $0 == "-" || $0 == "_" }).first?.lowercased() ?? ""
        return Locale.LanguageCode(primary).identifier(.alpha2) ?? primary
    }

    /// One chapter's verses, verse 0 its title, each cleaned; a 404 is an empty chapter. `name`
    /// is the translation's, for `notAvailable`.
    func chapter(_ chapter: Int, of book: Book, in translation: String, named name: String) async throws -> [Int: String] {
        let verses = try await value(
            of: provider.chapter(chapter, of: book, in: translation),
            notFound: .success([:]),
            forbidden: .notAvailable(service: service.name, translation: name)
        )
        return try verses.reduce(into: [:]) { cleaned, verse in
            let location = VerseLocation(book: book, chapter: chapter, verse: verse.key)
            let text = try TextCleaner.online.clean(verse.value, at: location)
            if !text.isEmpty { cleaned[verse.key] = text }
        }
    }

    // MARK: - One call

    /// What a request came back as, before decoding.
    private enum Outcome: Sendable {
        case body(Data)
        case notFound
        case forbidden
    }

    /// A request as it is shared: the request (before the key is attached) and the key it goes with.
    private struct Asked: Hashable {
        var request: RequestID
        var key: String?
    }

    /// Runs `call`: a 404 is `notFound`'s value or error, a 403 `forbidden` (which, as `badKey`,
    /// starts the cool-down).
    private func value<Value: Sendable>(
        of call: OnlineCall<Value>, notFound: Result<Value, OnlineError>, forbidden: OnlineError
    ) async throws -> Value {
        let key = try currentKey()
        let request: URLRequest
        let decode: @Sendable (Data) throws -> Value
        switch call.form {
        case let .answer(value): return value
        case let .request(unauthorized, decoder): (request, decode) = (unauthorized, decoder)
        }
        let id = RequestID(request)
        let outcome: Outcome
        if let kept = cache.answer(for: id) {
            outcome = .body(kept)
        } else {
            try checkCoolDown()
            outcome = try await shared(request, id: id, key: key)
        }
        switch outcome {
        case let .body(data): return try decoded(data, with: decode)
        case .notFound: return try notFound.get()
        case .forbidden: throw failed(forbidden, key: key)
        }
    }

    /// The key, when the service needs one. A key other than the last one empties the cache and
    /// ends the cool-down: the answers depend on it.
    private func currentKey() throws -> String? {
        guard service.needsKey else { return nil }
        let key = keys.key(for: service).flatMap { $0.isEmpty ? nil : $0 }
        if key != lastKey {
            cache.removeAll()
            coolingDown = nil
            lastKey = key
        }
        guard let key else { throw OnlineError.noKey(service: service.name) }
        return key
    }

    /// The cool-down's error while it lasts.
    private func checkCoolDown() throws {
        if let coolingDown, now() < coolingDown.until { throw coolingDown.error }
    }

    /// `error`, after starting the cool-down when it may pass by itself (`isTransient`) and `key`
    /// is still the one in use.
    private func failed(_ error: OnlineError, key: String?) -> OnlineError {
        if error.isTransient, key == lastKey { coolingDown = (error, now() + Self.coolDown) }
        return error
    }

    /// The request's outcome, shared by every caller asking for the same request (method, URL and
    /// body) with the same key while it is open.
    private func shared(_ request: URLRequest, id: RequestID, key: String?) async throws -> Outcome {
        let asked = Asked(request: id, key: key)
        if let open = inFlight[asked] { return try await open.value }
        // Unstructured on purpose: the request is everyone's who asks for it, so one caller's
        // cancellation doesn't end it for the others. So nothing cancels a send but its transport.
        let task = Task { try await self.sent(request, id: id, key: key) }
        inFlight[asked] = task
        defer { inFlight[asked] = nil }
        return try await task.value
    }

    /// Sends the request, tries a 5xx once more after 1 s, and maps the answer; a 2xx is kept
    /// while `key` is still the one in use.
    private func sent(_ request: URLRequest, id: RequestID, key: String?) async throws -> Outcome {
        let authorized = try allowed(key.map { provider.authorize(request, key: $0) } ?? request)
        var (data, response) = try await sentOnce(authorized, key: key)
        if (500...599).contains(response.statusCode) {
            try await sleep(.seconds(1))
            (data, response) = try await sentOnce(authorized, key: key)
        }
        switch response.statusCode {
        case 200...299:
            if key == lastKey { cache.keep(data, from: response, for: id) }
            return .body(data)
        case 401: throw failed(.badKey(service: service.name), key: key)
        case 403: return .forbidden
        case 404: return .notFound
        case 429: throw failed(.rateLimited(service: service.name), key: key)
        case let status: throw failed(.serviceFailed(service: service.name, status: status), key: key)
        }
    }

    /// The request, when it goes over `https` to the service's host.
    private func allowed(_ request: URLRequest) throws -> URLRequest {
        let url = request.url
        let host = url?.host() ?? ""
        guard url?.scheme?.lowercased() == "https", host.lowercased() == service.host.lowercased() else {
            let shown = url?.scheme?.lowercased() == "https" ? host : "\(url?.scheme ?? "")://\(host)"
            throw OnlineError.notAllowedHost(service: service.name, host: shown, allowed: service.host)
        }
        return request
    }

    /// One send through the transport, within the limit, unless a cool-down started while it
    /// waited its turn; its failure as an `OnlineError`.
    private func sentOnce(_ request: URLRequest, key: String?) async throws -> (Data, HTTPURLResponse) {
        await takeSlot()
        defer { giveSlot() }
        try checkCoolDown()
        do {
            return try await transport.send(request)
        } catch let error as OnlineError {
            throw failed(error, key: key)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError where Self.noNetwork.contains(error.code) {
            throw failed(.offline(service: service.name), key: key)
        } catch {
            throw failed(.connectionFailed(service: service.name), key: key)
        }
    }

    private static let noNetwork: Set<URLError.Code> = [
        .notConnectedToInternet, .networkConnectionLost, .cannotFindHost, .cannotConnectToHost, .timedOut,
        .dnsLookupFailed, .dataNotAllowed,
    ]

    private func takeSlot() async {
        if open < Self.mostAtOnce {
            open += 1
            return
        }
        await withCheckedContinuation { waiting.append($0) }
    }

    /// Hands the slot to the first waiting request, else frees it.
    private func giveSlot() {
        if waiting.isEmpty {
            open -= 1
        } else {
            waiting.removeFirst().resume()
        }
    }

    // MARK: - Decoding

    private func decoded<Value>(_ data: Data, with decode: @Sendable (Data) throws -> Value) throws -> Value {
        do {
            return try decode(data)
        } catch {
            throw OnlineError.unreadable(service: service.name, reason: Self.reason(error))
        }
    }

    /// Why an answer couldn't be read, in the answer's terms, never its bytes.
    private static func reason(_ error: any Error) -> String {
        switch error {
        case let OnlineError.unreadable(_, reason):
            return reason
        case let DecodingError.keyNotFound(key, _):
            return "no \"\(key.stringValue)\""
        case let DecodingError.typeMismatch(_, context), let DecodingError.valueNotFound(_, context),
             let DecodingError.dataCorrupted(context):
            let path = context.codingPath.map { $0.intValue.map(String.init) ?? $0.stringValue }.joined(separator: ".")
            return path.isEmpty ? "not JSON" : "unexpected \"\(path)\""
        default:
            return "an unexpected answer"
        }
    }
}
