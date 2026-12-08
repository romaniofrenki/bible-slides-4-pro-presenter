import Testing
@testable import SlidesCore

private func book(_ code: String) -> Book { Book(code: code)! }
private let john = book("JHN")

/// Several references on one line, bullets and quotes (IN-5).
struct ReferenceListTests {
    let parser = ReferenceParser()

    private func raws(_ list: String) -> [String] { parser.parse(list).map(\.raw) }
    private func outcome(_ entry: String) -> ParsedEntry.Outcome? { parser.parse(entry).first?.outcome }

    // MARK: - The comma rule (review focus 3)

    @Test func aCommaBeforeTextWithALetterEndsTheEntry() {
        #expect(parser.parse("Ин 3:16, Рим 8:28") == [
            ParsedEntry(raw: "Ин 3:16", line: 1, outcome: .reference(.verses(john, 3, 16))),
            ParsedEntry(raw: "Рим 8:28", line: 1, outcome: .reference(.verses(book("ROM"), 8, 28))),
        ])
        #expect(raws("Ин 3:16, 1 Кор 13:4") == ["Ин 3:16", "1 Кор 13:4"])
        #expect(parser.parse("Ин 3:16, 1 Кор 13:4")[1].outcome == .reference(.verses(book("1CO"), 13, 4)))
        #expect(raws("Ин 3:16,18, Рим 8:28") == ["Ин 3:16,18", "Рим 8:28"])
        #expect(raws("Пс 22, Ин 3:16") == ["Пс 22", "Ин 3:16"])
        #expect(raws("Ин 3:16,Рим 8:28") == ["Ин 3:16", "Рим 8:28"])
    }

    @Test func aCommaBeforeNumbersOnlyStaysInTheNumbers() {
        #expect(parser.parse("Ин 3:16, 18") == [ParsedEntry(raw: "Ин 3:16, 18", line: 1, outcome: .reference(
            Reference(book: john, spans: [.verse(3, 16), .verse(3, 18)])))])
        #expect(raws("Ин 3:16,18,20-22") == ["Ин 3:16,18,20-22"])
        #expect(raws("Пс 22,23") == ["Пс 22,23"])
        #expect(raws("Ин 3:16, 4:1") == ["Ин 3:16, 4:1"])
    }

    /// A comma at the end of a line has no text after it, so it stays in the numbers: no entry is
    /// added, and an unfinished number is malformed, as `Ин 3:16,` is.
    @Test func aCommaAtTheEndOfALineAddsNoEntry() {
        #expect(parser.parse("Ин 3:16, Рим 8:28,").map(\.outcome) == [
            .reference(.verses(john, 3, 16)), .notAReference(.malformedNumbers, at: 9),
        ])
        #expect(raws("Ин 3:16, Рим 8:28,\nПс 22:1") == ["Ин 3:16", "Рим 8:28,", "Пс 22:1"])
    }

    /// Only up to the next `,` or `;` counts: the letter must come before it.
    @Test func theTextAfterACommaEndsAtTheNextSeparator() {
        #expect(raws("Ин 3:16, 18; Рим 8:28") == ["Ин 3:16, 18", "Рим 8:28"])
        #expect(raws("Ин 3:16, 18, Рим 8:28") == ["Ин 3:16, 18", "Рим 8:28"])
    }

    /// An entry cut off by a comma is like any other: it takes its book from the entry before it.
    @Test func anEntryCutOffByACommaTakesTheBookBeforeIt() {
        let entries = parser.parse("Ин 3:16, Рим 8:28; 9:1")
        #expect(entries.map(\.outcome) == [
            .reference(.verses(john, 3, 16)), .reference(.verses(book("ROM"), 8, 28)), .reference(.verses(book("ROM"), 9, 1)),
        ])
        #expect(entries.map(\.standaloneText) == ["Ин 3:16", "Рим 8:28", "Рим 9:1"])
        // A text with a letter and no book name: the name is the text, not found.
        #expect(parser.parse("Ин 3:16, гл 4").map(\.outcome)[1] == .bookNotFound(name: "гл"))
    }

    @Test func entriesCutOffByACommaAreNumberedLikeAnyOther() {
        let job = Job(name: "list", list: "Ин 3:16, Рим 8:28\nПс 22:1")
        #expect(job.entries.map(\.text) == ["Ин 3:16", "Рим 8:28", "Пс 22:1"])
    }

    /// Text with a letter after a list's comma is another entry, not text after the numbers.
    @Test func textWithALetterAfterAListsCommaIsAnotherEntry() {
        #expect(raws("Ин 3:16,18 x") == ["Ин 3:16", "18 x"])
        #expect(parser.parse("Ин 3:16,18 x").map(\.outcome) == [.reference(.verses(john, 3, 16)), .notAReference(.noNumbers, at: 4)])
        // The rule doesn't look inside brackets: a comma there ends the entry too.
        #expect(raws("Ин 3:16 (чтение, вечер)") == ["Ин 3:16 (чтение", "вечер)"])
    }

    // MARK: - Bullets and quotes (review focus 4)

    @Test func aBulletAtTheStartIsDropped() {
        for list in ["• Ин 3:16", "•Ин 3:16", "* Ин 3:16", "- Ин 3:16", "– Ин 3:16", "— Ин 3:16"] {
            #expect(parser.parse(list) == [ParsedEntry(raw: "Ин 3:16", line: 1, outcome: .reference(.verses(john, 3, 16)))],
                    "\(list)")
        }
        #expect(raws("• Ин 3:16; • Рим 8:28\n- Пс 22:1, * Ис 53:5") == ["Ин 3:16", "Рим 8:28", "Пс 22:1", "Ис 53:5"])
    }

    @Test func quotesOrBracketsAroundAWholeEntryAreDropped() {
        for list in ["\"Ин 3:16\"", "«Ин 3:16»", "“Ин 3:16”", "„Ин 3:16“", "(Ин 3:16)", "[Ин 3:16]", "• «Ин 3:16»", "( Ин 3:16 )"] {
            #expect(parser.parse(list) == [ParsedEntry(raw: "Ин 3:16", line: 1, outcome: .reference(.verses(john, 3, 16)))],
                    "\(list)")
        }
        #expect(raws("«Ин 3:16», «Рим 8:28»") == ["Ин 3:16", "Рим 8:28"])
    }

    @Test func whatIsNotAroundAWholeEntryStays() {
        #expect(outcome("Ин 3:16 (чтение)") == .notAReference(.trailingText, at: 8))
        #expect(outcome("(Ин 3:16) (x)") == .bookNotFound(name: "(Ин"))
        #expect(outcome("1-е Коринфянам 13:4") == .reference(.verses(book("1CO"), 13, 4)))
        #expect(outcome("1. Ин 3:16") == .bookAmbiguous(name: "1. Ин", candidates: [john, book("1JN")]))
        #expect(outcome("(1) Ин 3:16") == .reference(.verses(john, 3, 16)))
        #expect(outcome("-Ин 3:16") == .bookNotFound(name: "-Ин"))
    }

    // MARK: - The partial reading reads the same entries

    @Test func thePartialReadingDropsBulletsAndQuotesToo() {
        let reading = parser.partialReading(of: "• «Ин 3:16»")
        #expect(reading.stage == .complete)
        #expect(reading.nameRange == 3..<5)
        #expect(reading.numbersRange == 6..<10)
        #expect(parser.partialReading(of: "Ин 3:16, Рим").problem == .notAReference(.trailingText, at: 7))
    }
}

private extension Reference.Span {
    static func verse(_ chapter: Int, _ verse: Int) -> Self {
        .init(start: .init(chapter: chapter, verse: verse), end: .init(chapter: chapter, verse: verse))
    }
}
