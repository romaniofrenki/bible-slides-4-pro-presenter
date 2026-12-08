import Testing
@testable import SlidesCore

private func clean(_ text: String, _ rules: [TextCleaner.Rule]) throws -> String {
    try TextCleaner(rules: rules, fixes: []).clean(text, at: VerseLocation(book: Book(code: "GEN")!, chapter: 1, verse: 1))
}

/// The rules for ProPresenter's installed Bibles (SRC-4), on made-up words.
struct TextCleanerProPresenterRulesTests {
    @Test func removeTitleMarks() throws {
        let rule: [TextCleaner.Rule] = [.removeTitleMarks]
        #expect(try clean("^^Песнь выдуманная.^^ слово", rule) == "Песнь выдуманная. слово")
        #expect(try clean("слово ^^ другое", rule) == "слово  другое")
        #expect(try clean("слово^^", rule) == "слово")
        // A single caret is not a mark.
        #expect(try clean("a ^ b", rule) == "a ^ b")
    }

    /// `--` is a dash, spaced; a hyphen only where it joins a particle to its word, whole words only.
    @Test func doubleHyphenIsDashOrParticleHyphen() throws {
        let rule: [TextCleaner.Rule] = [.doubleHyphenIsDash]
        #expect(try clean("кто--то пришел", rule) == "кто-то пришел")
        #expect(try clean("что--нибудь", rule) == "что-нибудь")
        #expect(try clean("где--либо.", rule) == "где-либо.")
        #expect(try clean("скажи--ка", rule) == "скажи-ка")
        #expect(try clean("все--таки", rule) == "все-таки")
        #expect(try clean("кое--что", rule) == "кое-что")
        #expect(try clean("Кое--кто", rule) == "Кое-кто")
        // Whole words only: `тот` is not `то`, `кафедра` is not `ка`, `покое` is not `кое`.
        #expect(try clean("слово--тот", rule) == "слово — тот")
        #expect(try clean("слово--кафедра", rule) == "слово — кафедра")
        #expect(try clean("в покое--дом", rule) == "в покое — дом")
        #expect(try clean("слово -- дело", rule) == "слово  —  дело")
        #expect(try clean("слово,--", rule) == "слово, — ")
        #expect(try clean("--то", rule) == " — то")
        // A single hyphen is untouched.
        #expect(try clean("что-нибудь - да", rule) == "что-нибудь - да")
    }

    @Test func asciiQuotesAreCurly() throws {
        let rule: [TextCleaner.Rule] = [.asciiQuotesAreCurly]
        #expect(try clean("он сказал: `иди домой'.", rule) == "он сказал: “иди домой”.")
        #expect(try clean("“уже”", rule) == "“уже”")
    }
}
