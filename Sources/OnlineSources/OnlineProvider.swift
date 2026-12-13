import Foundation
import SlidesCore

/// The code that speaks one online Bible service's dialect (its adapter): the requests it builds,
/// the answers it reads, where its key goes, and its configuration. The only part written per
/// service. Pure: no state, no network, no async. It never sends, retries, caches, reads the key,
/// maps statuses to errors, or cleans text beyond removing its own markup; the library does.
public protocol OnlineProvider: Sendable {
    /// Who the service is and how the app uses it.
    var service: OnlineService { get }
    /// The request with the key attached: a header or a query item, the service's way. Kept apart
    /// from the calls, so no call's request (and so no cache or sharing key, which is the call's
    /// method, URL and body) holds the key; `ProviderContract` checks that none does. Not called
    /// when the service needs no key.
    func authorize(_ request: URLRequest, key: String) -> URLRequest
    /// The translations the key may use in one language, one page; `page` is the previous page's
    /// token, nil for a service whose listing is one page. Called once per language; a service
    /// without a language filter answers its whole list each time, and the library keeps only the
    /// listings in the service's languages.
    func translations(language: String, page: String?) -> OnlineCall<OnlinePage>
    /// One translation's details, for a service whose listing leaves something out (YouVersion's
    /// has no copyright notice): when given, `load` reads the translation from it, not the listing.
    /// Nil, the default, for a service whose listing holds everything.
    func translation(_ id: String) -> OnlineCall<OnlineListing>?
    /// One translation's books.
    func index(of translation: String) -> OnlineCall<OnlineIndex>
    /// One chapter's verses, verse 0 its title; a verse without words is left out.
    func chapter(_ chapter: Int, of book: Book, in translation: String) -> OnlineCall<[Int: String]>
}

public extension OnlineProvider {
    /// No details call: the listing holds everything.
    func translation(_ id: String) -> OnlineCall<OnlineListing>? { nil }
}

/// Who a service is, in one value, with its configuration kept beside its adapter so nothing
/// outside the adapter changes for a new service.
public struct OnlineService: Hashable, Sendable {
    /// `youversion`: the prefix of its translations' IDs and the name of its key.
    public var id: String
    /// `YouVersion`: in every sentence.
    public var name: String
    /// `api.youversion.com`: the only host the library sends to, over `https`.
    public var host: String
    /// False lets a keyless service run without `noKey`.
    public var needsKey: Bool
    /// The languages whose translations are listed, in this order.
    public var languages: [String]
    /// Numberings by the service's translation ID, where the language's guess is wrong.
    public var numberings: [String: Numbering]

    public init(
        id: String, name: String, host: String, needsKey: Bool, languages: [String], numberings: [String: Numbering]
    ) {
        self.id = id
        self.name = name
        self.host = host
        self.needsKey = needsKey
        self.languages = languages
        self.numberings = numberings
    }

    /// The app's ID of one of the service's translations: `youversion:111`. No bundled or imported
    /// ID has a `:`, and an installed Bible's starts `propresenter:`.
    public func translationID(_ translation: String) -> String {
        "\(id):\(translation)"
    }

    /// The service's own ID in one of its translations' app IDs (`111` in `youversion:111`); nil
    /// for another service's ID, or none.
    public func translation(in appID: String) -> String? {
        let prefix = "\(id):"
        guard appID.hasPrefix(prefix), appID.count > prefix.count else { return nil }
        return String(appID.dropFirst(prefix.count))
    }

    /// A listed translation's numbering. With no `scheme` chosen: the service's, else the
    /// language's guess. With one: the service's when it is of that scheme (its corrections kept),
    /// else the scheme's without corrections.
    public func numbering(for listing: OnlineListing, scheme: String? = nil) -> Numbering {
        let own = numberings[listing.id] ?? .guessed(language: listing.language)
        guard let scheme, scheme != own.scheme else { return own }
        return Numbering(scheme: scheme, corrections: [])
    }
}

/// One call a provider asks of its service: a request and how to read its answer, or, for a
/// service with no such endpoint, the answer itself (no request).
public struct OnlineCall<Value: Sendable>: Sendable {
    enum Form: Sendable {
        case request(URLRequest, decode: @Sendable (Data) throws -> Value)
        case answer(Value)
    }

    let form: Form

    /// A request, unauthorized, and how to read a 2xx answer's body.
    public static func request(_ request: URLRequest, decode: @escaping @Sendable (Data) throws -> Value) -> Self {
        Self(form: .request(request, decode: decode))
    }

    /// The answer, from the adapter's own data: no request is sent.
    public static func answer(_ value: Value) -> Self {
        Self(form: .answer(value))
    }
}

/// One page of the translations a key may use.
public struct OnlinePage: Sendable {
    public var translations: [OnlineListing]
    /// The token for the next page, nil on the last.
    public var nextPage: String?

    public init(translations: [OnlineListing], nextPage: String?) {
        self.translations = translations
        self.nextPage = nextPage
    }
}

/// One translation a service offers to the key, as its listing gives it.
public struct OnlineListing: Hashable, Sendable {
    /// The service's own ID (`111`), without the service's prefix.
    public var id: String
    public var name: String
    public var abbreviation: String
    /// The service's tag (`ru-RU`, `rus`, `en`), in any form: the library normalizes it to the
    /// two-letter lowercase code the core matches on, so the adapter passes it on as given.
    public var language: String
    /// The copyright notice its licence asks to be shown with its text.
    public var attribution: String?

    public init(id: String, name: String, abbreviation: String, language: String, attribution: String?) {
        self.id = id
        self.name = name
        self.abbreviation = abbreviation
        self.language = language
        self.attribution = attribution
    }
}

/// One translation's books: names, chapter counts and, when the service gives them in the same
/// answer, each chapter's verse count.
public struct OnlineIndex: Sendable {
    public struct BookEntry: Hashable, Sendable {
        public var name: String
        public var chapters: Int
        /// Each chapter's verse count, chapter 1 first; nil when the service gives them only per
        /// chapter (the library then counts them from the fetched text).
        public var verseCounts: [Int]?

        public init(name: String, chapters: Int, verseCounts: [Int]?) {
            self.name = name
            self.chapters = chapters
            self.verseCounts = verseCounts
        }
    }

    /// Books the app doesn't know are left out.
    public var books: [Book: BookEntry]

    public init(books: [Book: BookEntry]) {
        self.books = books
    }
}
