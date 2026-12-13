import Foundation
@testable import OnlineSources
import SlidesCore
import Testing
import TestSupport

/// The plain provider with one slip, to show the contract catches it.
struct Slipping: OnlineProvider {
    enum Slip: Sendable { case keyInTheRequest, keyInAHeader, keyInABody, firstPageOnly, noTitles, wrongHost, noVerseCounts }

    var slip: Slip
    var plain = PlainJSONProvider()
    var service: OnlineService { plain.service }

    func authorize(_ request: URLRequest, key: String) -> URLRequest { plain.authorize(request, key: key) }

    func translations(language: String, page: String?) -> OnlineCall<OnlinePage> {
        let call = plain.translations(language: language, page: page)
        guard slip == .firstPageOnly else { return call }
        return mapped(call) { OnlinePage(translations: $0.translations, nextPage: nil) }
    }

    func index(of translation: String) -> OnlineCall<OnlineIndex> {
        let call = plain.index(of: translation)
        guard slip == .noVerseCounts else { return call }
        return mapped(call) { index in
            OnlineIndex(books: index.books.mapValues { .init(name: $0.name, chapters: $0.chapters, verseCounts: nil) })
        }
    }

    func chapter(_ chapter: Int, of book: Book, in translation: String) -> OnlineCall<[Int: String]> {
        switch slip {
        case .keyInTheRequest, .keyInAHeader, .keyInABody:
            // The slip: the key is in the request the provider builds, before `authorize`.
            keyed(plain.chapter(chapter, of: book, in: translation))
        case .noTitles: mapped(plain.chapter(chapter, of: book, in: translation)) { $0.filter { $0.key != 0 } }
        case .wrongHost: PlainJSONProvider(base: "https://elsewhere.example").chapter(chapter, of: book, in: translation)
        default: plain.chapter(chapter, of: book, in: translation)
        }
    }

    private func keyed(_ call: OnlineCall<[Int: String]>) -> OnlineCall<[Int: String]> {
        guard case let .request(built, decode) = call.form else { return call }
        var request = built
        switch slip {
        case .keyInAHeader: request.setValue(ProviderContract.key, forHTTPHeaderField: "X-Token")
        case .keyInABody: request.httpBody = Data("token=\(ProviderContract.key)".utf8)
        default: request.url = request.url?.appending(queryItems: [URLQueryItem(name: "token", value: ProviderContract.key)])
        }
        return .request(request, decode: decode)
    }
}

/// The plain provider with its key in a query item, which the interface allows: `authorize` adds
/// `token=<key>` to the URL and no call holds it.
private struct QueryKey: OnlineProvider {
    var plain = PlainJSONProvider()
    var service: OnlineService { plain.service }
    func authorize(_ request: URLRequest, key: String) -> URLRequest {
        var request = request
        request.url = request.url?.appending(queryItems: [URLQueryItem(name: "token", value: key)])
        return request
    }
    func translations(language: String, page: String?) -> OnlineCall<OnlinePage> {
        plain.translations(language: language, page: page)
    }
    func index(of translation: String) -> OnlineCall<OnlineIndex> { plain.index(of: translation) }
    func chapter(_ chapter: Int, of book: Book, in translation: String) -> OnlineCall<[Int: String]> {
        plain.chapter(chapter, of: book, in: translation)
    }
}

/// The plain provider whose index is its own data, as a service without an index endpoint's is.
private struct OwnIndex: OnlineProvider {
    var plain = PlainJSONProvider()
    var service: OnlineService { plain.service }
    func authorize(_ request: URLRequest, key: String) -> URLRequest { plain.authorize(request, key: key) }
    func translations(language: String, page: String?) -> OnlineCall<OnlinePage> {
        plain.translations(language: language, page: page)
    }
    func index(of translation: String) -> OnlineCall<OnlineIndex> {
        .answer(OnlineIndex(books: Dictionary(uniqueKeysWithValues: OnlineFixtureBible.books.map {
            ($0.book, OnlineIndex.BookEntry(name: $0.name, chapters: $0.chapters.count, verseCounts: $0.verseCounts))
        })))
    }
    func chapter(_ chapter: Int, of book: Book, in translation: String) -> OnlineCall<[Int: String]> {
        plain.chapter(chapter, of: book, in: translation)
    }
}

/// A provider with details, whose index is its own data: of its three loading calls, only the
/// details are a request before the chapters.
private struct DetailedOwnIndex: OnlineProvider {
    var detailed = Detailed()
    var service: OnlineService { detailed.service }
    func authorize(_ request: URLRequest, key: String) -> URLRequest { detailed.authorize(request, key: key) }
    func translations(language: String, page: String?) -> OnlineCall<OnlinePage> {
        detailed.translations(language: language, page: page)
    }
    func translation(_ id: String) -> OnlineCall<OnlineListing>? { detailed.translation(id) }
    func index(of translation: String) -> OnlineCall<OnlineIndex> {
        .answer(OnlineIndex(books: Dictionary(uniqueKeysWithValues: OnlineFixtureBible.books.map {
            ($0.book, OnlineIndex.BookEntry(name: $0.name, chapters: $0.chapters.count, verseCounts: $0.verseCounts))
        })))
    }
    func chapter(_ chapter: Int, of book: Book, in translation: String) -> OnlineCall<[Int: String]> {
        detailed.chapter(chapter, of: book, in: translation)
    }
}

@Suite struct ProviderContractTests {
    @Test func aProviderWithDetailsAndItsOwnIndexKeepsTheContract() async {
        #expect(await ProviderContract.failures(of: DetailedOwnIndex(), serving: { Detailed.serve($0) }, withVerseCounts: true) == [])
    }

    @Test func aProviderThatAnswersItsIndexItselfKeepsTheContract() async {
        #expect(await ProviderContract.failures(of: OwnIndex(), serving: PlainJSONFixture.serve, withVerseCounts: true) == [])
    }

    @Test func aProviderWhoseKeyGoesInAQueryItemKeepsTheContract() async {
        #expect(await ProviderContract.failures(of: QueryKey(), serving: {
            PlainJSONFixture.serve($0)
            $0.answerAlso(withQuery: "token=\(ProviderContract.key)")
        }) == [])
    }

    @Test func thePlainProviderKeepsTheContract() async {
        #expect(await ProviderContract.failures(of: PlainJSONProvider(), serving: PlainJSONFixture.serve) == [])
    }

    /// A service whose listing is one request with no next page (one language), as API.Bible's
    /// and helloao's are; a dropped page is still caught (`firstPageOnly`).
    @Test func aProviderWhoseListingIsOneUnpagedRequestKeepsTheContract() async {
        #expect(await ProviderContract.failures(of: PlainJSONProvider(), serving: {
            PlainJSONFixture.serve($0)
            $0.answer(PlainJSONFixture.listingPath, body: PlainJSONFixture.page(OnlineFixtureBible.pages.flatMap { $0 }, cursor: nil))
        }) == [])
    }

    @Test func itHoldsWhenTheIndexHasVerseCountsToo() async {
        #expect(await ProviderContract.failures(of: PlainJSONProvider(), serving: {
            PlainJSONFixture.serve($0, verseCounts: true)
        }, withVerseCounts: true) == [])
    }

    @Test func aProviderWithDetailsKeepsTheContractThoughItsListingHasNoNotice() async {
        #expect(await ProviderContract.failures(of: Detailed(), serving: { Detailed.serve($0) }) == [])
    }

    @Test(arguments: [
        (Detailed.Slip.detailsLoseTheNotice, "attribution: nil"),
        (.detailsNameAnother, "Another Version"),
    ])
    func itNamesDetailsThatDifferFromTheListing(slip: Detailed.Slip, said: String) async {
        let failures = await ProviderContract.failures(of: Detailed(slip: slip), serving: { Detailed.serve($0) })
        #expect(failures.contains { $0.contains("translation's details") && $0.contains(said) }, "\(failures)")
    }

    @Test func itChecksTheDetailsRequestsFailures() async {
        let failures = await ProviderContract.failures(of: Detailed(slip: .detailsReadAnything), serving: { Detailed.serve($0) })
        #expect(failures.contains { $0.contains("details that can't be read gave no error") }, "\(failures)")
    }

    @Test func aProviderThatDropsTheIndexsVerseCountsIsNamed() async {
        let failures = await ProviderContract.failures(of: Slipping(slip: .noVerseCounts), serving: {
            PlainJSONFixture.serve($0, verseCounts: true)
        }, withVerseCounts: true)
        #expect(failures.contains { $0.contains("GEN's verse counts are [300, 300], not [5, 3]") }, "\(failures)")
    }

    @Test(arguments: [
        (Slipping.Slip.keyInTheRequest, "the key is in a call's request"),
        (.keyInAHeader, "the key is in a call's request"),
        (.keyInABody, "the key is in a call's request"),
        (.firstPageOnly, "listing"),
        (.noTitles, "PSA 1:0"),
        (.wrongHost, "elsewhere.example"),
    ])
    func itNamesAProvidersSlip(slip: Slipping.Slip, said: String) async {
        let failures = await ProviderContract.failures(of: Slipping(slip: slip), serving: PlainJSONFixture.serve)
        #expect(failures.contains { $0.contains(said) }, "\(failures)")
    }
}
