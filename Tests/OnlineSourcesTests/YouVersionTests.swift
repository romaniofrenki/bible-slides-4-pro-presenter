import Foundation
@testable import OnlineSources
import SlidesCore
import Testing
import TestSupport

/// The request a call sends, or nil for an answer.
private func request<V>(of call: OnlineCall<V>) -> URLRequest? {
    guard case let .request(request, _) = call.form else { return nil }
    return request
}

/// The call's value for an answer with this body.
private func decoded<V>(_ call: OnlineCall<V>, _ body: String) throws -> V {
    switch call.form {
    case let .request(_, decode): try decode(Data(body.utf8))
    case let .answer(value): value
    }
}

/// A chapter's verses from YouVersion's passage HTML, as `content` holds it.
private func verses(_ html: String) throws -> [Int: String] {
    let body = try JSONSerialization.data(withJSONObject: ["id": "PSA.1", "content": html, "reference": "Tehvel 1"])
    return try decoded(YouVersion().chapter(1, of: Book(code: "PSA")!, in: "7"), String(decoding: body, as: UTF8.self))
}

/// Collapses whitespace as the library's cleaning does, so a test reads the words.
private func words(_ verses: [Int: String]) -> [Int: String] {
    verses.mapValues { $0.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
}

@Suite struct YouVersionTests {
    @Test func itKeepsTheContract() async {
        #expect(await ProviderContract.failures(of: YouVersion(), serving: YouVersionFixture.serve, withVerseCounts: true) == [])
    }

    // MARK: - The configuration

    @Test func itIsTheServiceItSaysItIs() {
        let service = YouVersion().service
        #expect(service.id == "youversion")
        #expect(service.name == "YouVersion")
        #expect(service.host == "api.youversion.com")
        #expect(service.needsKey)
        #expect(service.languages == ["ru", "en"])
    }

    @Test func itsRussianBibleIsNumberedRscWithRomansDoxologyCorrected() {
        #expect(YouVersion().service.numberings == [
            "143": Numbering(scheme: "rsc", corrections: [.init(from: "ROM 16:25-27", to: "ROM 14:24-26")]),
        ])
    }

    @Test func theCorrectionMapsRomansDoxologyToEnglishNumbering() throws {
        let mapper = try VerseMapper(from: YouVersion().service.numberings["143"]!, to: Numbering(scheme: "eng", corrections: []))
        let romans = Book(code: "ROM")!
        #expect(mapper.map(VerseLocation(book: romans, chapter: 16, verse: 25)) == [VerseLocation(book: romans, chapter: 16, verse: 25)])
        #expect(mapper.map(VerseLocation(book: romans, chapter: 16, verse: 27)) == [VerseLocation(book: romans, chapter: 16, verse: 27)])
        #expect(mapper.map(VerseLocation(book: romans, chapter: 14, verse: 23)) == [VerseLocation(book: romans, chapter: 14, verse: 23)])
    }

    @Test func theAppsProvidersAreYouVersion() {
        #expect(OnlineProviders.all.map(\.service.id) == ["youversion"])
    }

    @Test func theKeyGoesInItsHeader() {
        let plain = URLRequest(url: URL(string: "https://api.youversion.com/v1/bibles/7/index")!)
        let authorized = YouVersion().authorize(plain, key: "made-up-key")
        #expect(authorized.value(forHTTPHeaderField: "X-YVP-App-Key") == "made-up-key")
        #expect(authorized.url == plain.url)
    }

    // MARK: - The requests

    @Test func theListingAsksForOneLanguageNinetyNineAtATime() {
        let first = request(of: YouVersion().translations(language: "ru", page: nil))?.url
        #expect(first?.absoluteString.removingPercentEncoding
            == "https://api.youversion.com/v1/bibles?language_ranges[]=ru&page_size=99")
        let next = request(of: YouVersion().translations(language: "en", page: "tok 2"))?.url
        #expect(next?.absoluteString.removingPercentEncoding
            == "https://api.youversion.com/v1/bibles?language_ranges[]=en&page_size=99&page_token=tok 2")
    }

    @Test func theIndexAndAChapterHaveTheirPaths() {
        let index = request(of: YouVersion().index(of: "7"))?.url
        #expect(index?.absoluteString == "https://api.youversion.com/v1/bibles/7/index")
        let chapter = request(of: YouVersion().chapter(3, of: Book(code: "1SA")!, in: "7"))?.url
        #expect(chapter?.absoluteString
            == "https://api.youversion.com/v1/bibles/7/passages/1SA.3?format=html&include_headings=false&include_notes=false")
    }

    // MARK: - The listing

    @Test func aListingPageGivesEachBibleAndTheNextToken() throws {
        let body = """
        {"data": [
          {"id": 7, "abbreviation": "MUV", "localized_abbreviation": "MUV-L", "title": "Made-up Version",
           "localized_title": "Made-up Version L", "language_tag": "en", "copyright": "© Made-up Society",
           "promotional_content": "Read more made-up words", "books": ["GEN"]},
          {"id": 8, "abbreviation": "SMU", "localized_abbreviation": null, "title": "Second Made-up",
           "localized_title": null, "language_tag": "en", "copyright": null, "promotional_content": "Promo only"},
          {"id": 9, "abbreviation": "TMU", "title": "Third Made-up", "language_tag": "en"}
        ], "next_page_token": "tok2", "total_size": 4}
        """
        let page = try decoded(YouVersion().translations(language: "en", page: nil), body)
        #expect(page.translations == [
            OnlineListing(id: "7", name: "Made-up Version L", abbreviation: "MUV-L", language: "en",
                          attribution: "© Made-up Society"),
            OnlineListing(id: "8", name: "Second Made-up", abbreviation: "SMU", language: "en", attribution: "Promo only"),
            OnlineListing(id: "9", name: "Third Made-up", abbreviation: "TMU", language: "en", attribution: nil),
        ])
        #expect(page.nextPage == "tok2")
    }

    @Test func theLastPageHasNoNextToken() throws {
        let page = try decoded(YouVersion().translations(language: "ru", page: "tok2"),
                               #"{"data": [], "next_page_token": null, "total_size": 0}"#)
        #expect(page.translations.isEmpty)
        #expect(page.nextPage == nil)
    }

    @Test func aListingWithoutDataCantBeRead() {
        #expect(throws: (any Error).self) {
            try decoded(YouVersion().translations(language: "en", page: nil), #"{"items": []}"#)
        }
    }

    // MARK: - A Bible's details

    @Test func theDetailsAreOneBiblesPath() {
        let details = YouVersion().translation("7").flatMap { request(of: $0) }?.url
        #expect(details?.absoluteString == "https://api.youversion.com/v1/bibles/7")
    }

    @Test func theDetailsGiveTheBibleWithItsCopyrightNotice() throws {
        let body = """
        {"id": 7, "abbreviation": "MUV", "localized_abbreviation": "MUV-L", "title": "Made-up Version",
         "localized_title": "Made-up Version L", "language_tag": "en",
         "copyright": "  © Made-up Society.\\nInvented words only.\\n", "promotional_content": "Read more made-up words",
         "publisher_name": null, "books": ["GEN"]}
        """
        let details = try decoded(try #require(YouVersion().translation("7")), body)
        #expect(details == OnlineListing(id: "7", name: "Made-up Version L", abbreviation: "MUV-L", language: "en",
                                         attribution: "© Made-up Society.\nInvented words only."))
    }

    @Test(arguments: [#""copyright": null"#, #""copyright": " \n ""#, #""copyright": """#])
    func withoutACopyrightThePromotionalContentIsTheNotice(copyright: String) throws {
        let body = """
        {"id": 8, "abbreviation": "SMU", "title": "Second Made-up", "language_tag": "en", \(copyright),
         "promotional_content": " Promo only "}
        """
        #expect(try decoded(try #require(YouVersion().translation("8")), body).attribution == "Promo only")
    }

    @Test func withNeitherThereIsNoNotice() throws {
        let body = #"{"id": 9, "abbreviation": "TMU", "title": "Third Made-up", "language_tag": "en", "copyright": " "}"#
        #expect(try decoded(try #require(YouVersion().translation("9")), body).attribution == nil)
    }

    // MARK: - The index

    private func index(_ books: String) throws -> OnlineIndex {
        try decoded(YouVersion().index(of: "7"), #"{"text_direction": "ltr", "books": [\#(books)]}"#)
    }

    private func book(_ code: String, title: String, abbreviation: String, verses: [Int]) -> String {
        let chapters = verses.enumerated().map { index, count in
            let list = (1...count).map { #"{"id": "\#($0)", "passage_id": "\#(code).\#(index + 1).\#($0)", "title": "\#($0)"}"# }
            return #"{"id": "\#(index + 1)", "passage_id": "\#(code).\#(index + 1)", "title": "\#(index + 1)", "verses": [\#(list.joined(separator: ","))]}"#
        }
        return #"{"id": "\#(code)", "title": "\#(title)", "full_title": "The Book of \#(title)", "abbreviation": "\#(abbreviation)", "canon": "old_testament", "chapters": [\#(chapters.joined(separator: ","))], "intro": {"id": "INTRO", "passage_id": "\#(code).INTRO", "title": "Intro"}}"#
    }

    @Test func aBooksNameIsItsAbbreviationWhenThatIsAWholeWord() throws {
        let index = try index(book("PSA", title: "Liber Tehvel", abbreviation: "Tehvel", verses: [4, 30]))
        #expect(index.books[Book(code: "PSA")!] == .init(name: "Tehvel", chapters: 2, verseCounts: [4, 30]))
    }

    @Test(arguments: ["1 Sal.", "Пр~Сал"])
    func anAbbreviationWithADotOrATildeGivesTheTitle(abbreviation: String) throws {
        let index = try index(book("1SA", title: "Primo Saluvan", abbreviation: abbreviation, verses: [4]))
        #expect(index.books[Book(code: "1SA")!]?.name == "Primo Saluvan")
    }

    @Test func anEmptyAbbreviationGivesTheTitle() throws {
        let index = try index(book("PSA", title: "Liber Tehvel", abbreviation: "", verses: [4]))
        #expect(index.books[Book(code: "PSA")!]?.name == "Liber Tehvel")
    }

    @Test func onlyNumberedChaptersCountAndTheirLargestVerseIsTheCount() throws {
        let body = """
        {"id": "GEN", "title": "Liber Orvane", "abbreviation": "Orvane", "chapters": [
          {"id": "INTRO", "passage_id": "GEN.INTRO", "title": "Intro", "verses": []},
          {"id": "1", "passage_id": "GEN.1", "title": "1", "verses": [{"id": "1"}, {"id": "2"}, {"id": "5"}]},
          {"id": "2", "passage_id": "GEN.2", "title": "2", "verses": [{"id": "1"}, {"id": "3"}]}
        ]}
        """
        let index = try index(body)
        #expect(index.books[Book(code: "GEN")!] == .init(name: "Orvane", chapters: 2, verseCounts: [5, 3]))
    }

    @Test(arguments: [#""verses": []"#, #""verses": null"#, #""title": "2""#])
    func aChapterWithoutVersesLeavesItsBooksCountsToTheText(verses: String) throws {
        let body = """
        {"id": "GEN", "title": "Liber Orvane", "abbreviation": "Orvane", "chapters": [
          {"id": "1", "passage_id": "GEN.1", "title": "1", "verses": [{"id": "1"}, {"id": "5"}]},
          {"id": "2", "passage_id": "GEN.2", \(verses)}
        ]}
        """
        let index = try index(body)
        #expect(index.books[Book(code: "GEN")!] == .init(name: "Orvane", chapters: 2, verseCounts: nil))
    }

    @Test func aBookTheAppDoesntKnowIsLeftOut() throws {
        let index = try index([
            book("GEN", title: "Liber Orvane", abbreviation: "Orvane", verses: [2]),
            book("TOB", title: "Liber Tobel", abbreviation: "Tobel", verses: [2]),
        ].joined(separator: ","))
        #expect(Set(index.books.keys) == [Book(code: "GEN")!])
    }

    // MARK: - A chapter's HTML

    @Test func aPsalmsTitleInDIsVerseZero() throws {
        let html = #"<div><div class="d">Tehvel ana Doren.</div><div class="q1"><span class="yv-v" v="1"></span><span class="yv-vlbl">1</span>Kelo vesh toru.</div></div>"#
        #expect(words(try verses(html)) == [0: "Tehvel ana Doren.", 1: "Kelo vesh toru."])
    }

    @Test func aTitleThatHoldsAMarkerIsThatVerse() throws {
        let html = #"<div><div class="d"><span class="yv-v" v="1"></span><span class="yv-vlbl">1</span>Tehvel ana Doren.</div><div class="q1"><span class="yv-v" v="2"></span><span class="yv-vlbl">2</span>Kelo vesh.</div></div>"#
        #expect(words(try verses(html)) == [1: "Tehvel ana Doren.", 2: "Kelo vesh."])
    }

    @Test func wordsBeforeTheFirstMarkerOutsideATitleGiveNothing() throws {
        let html = #"<div><div class="p">Stray mibe.</div><div class="p"><span class="yv-v" v="1"></span><span class="yv-vlbl">1</span>Kelo.</div></div>"#
        #expect(words(try verses(html)) == [1: "Kelo."])
    }

    @Test func aMissingVerseIsLeftOut() throws {
        let html = #"<div><div class="p"><span class="yv-v" v="20"></span><span class="yv-vlbl">20</span>Kelo <span class="wj">vesh toru.</span><span class="yv-v" v="21"></span><span class="yv-vlbl">[21]</span></div><div class="p"><span class="yv-v" v="22"></span><span class="yv-vlbl">22</span>Mibe sal.</div></div>"#
        #expect(words(try verses(html)) == [20: "Kelo vesh toru.", 22: "Mibe sal."])
    }

    @Test func notesHeadingsAndLabelsGiveNothing() throws {
        let html = #"<div><div class="s1 yv-h">Orvane Heading</div><div class="p"><span class="yv-v" v="1"></span><span class="yv-vlbl">1</span>Kelo<span class="yv-n f"><span class="fr">1:1 </span><span class="ft">Or <span class="ref" usfm="GEN.2.1">Orvane 2:1</span></span><span class="fqa">pira</span></span> vesh.</div></div>"#
        #expect(words(try verses(html)) == [1: "Kelo vesh."])
    }

    @Test(arguments: ["iex", "qa", "sp", "ms", "ms1", "ms2", "mr", "r", "sr", "cl", "cd"])
    func editorialBlocksBetweenVersesGiveNothing(blockClass: String) throws {
        let html = #"<div><div class="p"><span class="yv-v" v="8"></span><span class="yv-vlbl">8</span>Kelo vesh.</div><div class="\#(blockClass)">Orvane mibe sal toru.</div><div class="p"><span class="yv-v" v="9"></span><span class="yv-vlbl">9</span>Doren ana.</div></div>"#
        #expect(words(try verses(html)) == [8: "Kelo vesh.", 9: "Doren ana."])
    }

    @Test func anItalicSpanKeepsItsWords() throws {
        let html = #"<div><div class="p"><span class="yv-v" v="8"></span><span class="yv-vlbl">8</span>Kelo <span class="it">vesh</span> toru.</div></div>"#
        #expect(words(try verses(html)) == [8: "Kelo vesh toru."])
    }

    @Test func wordsOfJesusTheDivineNameAddedWordsAndSelahGiveTheirWords() throws {
        let html = #"<div><div class="q1"><span class="yv-v" v="3"></span><span class="yv-vlbl">3</span><span class="wj">Kelo</span> <span class="nd">Doren</span> <span class="add">ana</span> toru <span class="qs">Selavo</span> <span class="tl">zan</span></div></div>"#
        #expect(words(try verses(html)) == [3: "Kelo Doren ana toru Selavo zan"])
    }

    @Test func poetryLinesJoinWithASpace() throws {
        let html = #"<div><div class="q1"><span class="yv-v" v="1"></span><span class="yv-vlbl">1</span>Kelo vesh,</div><div class="q2">toru mibe.</div><div class="q1"><span class="yv-v" v="2"></span><span class="yv-vlbl">2</span>Sal</div><div class="q2">doren.</div></div>"#
        #expect(words(try verses(html)) == [1: "Kelo vesh, toru mibe.", 2: "Sal doren."])
    }

    @Test func aChapterThatIsntHTMLCantBeRead() {
        #expect(throws: (any Error).self) { try verses("<div><span>Kelo</div>") }
    }
}
