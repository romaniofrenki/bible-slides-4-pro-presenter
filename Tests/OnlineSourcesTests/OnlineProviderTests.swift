import Foundation
@testable import OnlineSources
import SlidesCore
import Testing

/// A provider made up for this file: it shows the interface can be written without the library.
private struct StubProvider: OnlineProvider {
    var service = OnlineService(
        id: "stub", name: "Stub", host: "api.example.org", needsKey: true, languages: ["en"], numberings: [:]
    )

    func authorize(_ request: URLRequest, key: String) -> URLRequest {
        var request = request
        request.setValue(key, forHTTPHeaderField: "Stub-Key")
        return request
    }

    func translations(language: String, page: String?) -> OnlineCall<OnlinePage> {
        .answer(OnlinePage(
            translations: [OnlineListing(id: "1", name: "One", abbreviation: "ONE", language: language, attribution: nil)],
            nextPage: nil
        ))
    }

    func index(of translation: String) -> OnlineCall<OnlineIndex> {
        .answer(OnlineIndex(books: [Book(code: "JHN")!: .init(name: "John", chapters: 21, verseCounts: nil)]))
    }

    func chapter(_ chapter: Int, of book: Book, in translation: String) -> OnlineCall<[Int: String]> {
        let url = URL(string: "https://api.example.org/\(translation)/\(book.code)/\(chapter)")!
        return .request(URLRequest(url: url)) { data in
            [1: String(decoding: data, as: UTF8.self)]
        }
    }
}

@Suite struct OnlineProviderTests {
    @Test func anAnswerHoldsItsValueAndSendsNothing() throws {
        let call = StubProvider().translations(language: "en", page: nil)
        guard case let .answer(page) = call.form else { Issue.record("not an answer"); return }
        #expect(page.translations.map(\.id) == ["1"])
        #expect(page.translations.first?.language == "en")
        #expect(page.nextPage == nil)
    }

    @Test func aRequestHoldsItsRequestAndItsDecoder() throws {
        let call = StubProvider().chapter(3, of: Book(code: "JHN")!, in: "111")
        guard case let .request(request, decode) = call.form else { Issue.record("not a request"); return }
        #expect(request.url?.absoluteString == "https://api.example.org/111/JHN/3")
        #expect(try decode(Data("words".utf8)) == [1: "words"])
    }

    @Test func authorizeAddsTheKeyTheServicesWay() {
        let request = URLRequest(url: URL(string: "https://api.example.org/x")!)
        #expect(StubProvider().authorize(request, key: "k").value(forHTTPHeaderField: "Stub-Key") == "k")
    }

    @Test func aProviderGivesNoDetailsCallUnlessItHasOne() {
        #expect(StubProvider().translation("1") == nil)
    }

    @Test func anIndexLeavesVerseCountsOptional() throws {
        let call = StubProvider().index(of: "1")
        guard case let .answer(index) = call.form else { Issue.record("not an answer"); return }
        let john = try #require(index.books[Book(code: "JHN")!])
        #expect(john.name == "John")
        #expect(john.chapters == 21)
        #expect(john.verseCounts == nil)
    }

    /// One form, `<service>:<translation>`, built and read in one place.
    @Test func aTranslationsAppIDIsTheServicesIDAndItsOwn() {
        let service = StubProvider().service
        #expect(service.translationID("111") == "stub:111")
        #expect(service.translation(in: "stub:111") == "111")
        #expect(service.translation(in: service.translationID("a:b")) == "a:b")
        #expect(service.translation(in: "other:111") == nil)
        #expect(service.translation(in: "stubby:111") == nil)
        #expect(service.translation(in: "stub:") == nil)
        #expect(service.translation(in: "russyn") == nil)
    }

    @Test func aListedTranslationsNumberingIsTheServicesElseTheGuess() {
        var service = StubProvider().service
        let configured = Numbering(scheme: "rsc", corrections: [.init(from: "ROM 16:25-27", to: "ROM 14:24-26")])
        service.numberings = ["1": configured]
        let listing = { (id: String, language: String) in
            OnlineListing(id: id, name: "One", abbreviation: "ONE", language: language, attribution: nil)
        }
        #expect(service.numbering(for: listing("1", "en")) == configured)
        #expect(service.numbering(for: listing("2", "uk")) == Numbering(scheme: "rsc", corrections: []))
        #expect(service.numbering(for: listing("3", "en")) == Numbering(scheme: "eng", corrections: []))
    }
}
