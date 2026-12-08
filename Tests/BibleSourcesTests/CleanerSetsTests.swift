import BibleSources
import SlidesCore
import Testing

private let somewhere = VerseLocation(book: Book(code: "PSA")!, chapter: 3, verse: 1)

/// The two sets for ProPresenter's installed Bibles, on made-up words.
struct CleanerSetsTests {
    @Test func everyInstalledBibleLosesItsTitleMarksAndExtraWhitespace() throws {
        let set = TextCleaner.proPresenter
        #expect(set.rules == [.removeTitleMarks, .collapseWhitespace])
        #expect(set.fixes.isEmpty)
        // A line break at the end, as in every verse of the installed KJ21; quotes, `--` and brackets stay.
        #expect(try set.clean("^^A made-up title^^  can't be [added] -- \"here\"\n", at: somewhere)
            == "A made-up title can't be [added] -- \"here\"")
    }

    @Test func theRSTSetAddsTheDashAndTheQuotes() throws {
        let set = TextCleaner.proPresenterRST
        #expect(set.rules == [.removeTitleMarks, .doubleHyphenIsDash, .asciiQuotesAreCurly, .collapseWhitespace])
        #expect(set.fixes.isEmpty)
        #expect(try set.clean("^^Слово^^ кто--то сказал--`иди [домой]'  --тот--кафедра", at: somewhere)
            == "Слово кто-то сказал — “иди [домой]” — тот — кафедра")
        #expect(try set.clean("слово -- дело", at: somewhere) == "слово — дело")
    }

    /// The RST's set only for a file whose abbreviation is `RST` and whose language is `Russian`.
    @Test func theSetIsChosenByAbbreviationAndLanguage() {
        #expect(TextCleaner.forInstalledBible(abbreviation: "RST", language: "Russian").rules == TextCleaner.proPresenterRST.rules)
        #expect(TextCleaner.forInstalledBible(abbreviation: "RST", language: "Ukrainian").rules == TextCleaner.proPresenter.rules)
        #expect(TextCleaner.forInstalledBible(abbreviation: "NRT", language: "Russian").rules == TextCleaner.proPresenter.rules)
        #expect(TextCleaner.forInstalledBible(abbreviation: "KJ21", language: "English").rules == TextCleaner.proPresenter.rules)
        #expect(TextCleaner.forInstalledBible(abbreviation: "rst", language: "russian").rules == TextCleaner.proPresenter.rules)
    }
}
