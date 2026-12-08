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

    /// In a list of several entries, a comma with nothing after it up to `;` or the line end is
    /// a separator left over: it is dropped and adds no entry.
    @Test func aCommaAtTheEndOfAnEntryInAListIsDropped() {
        #expect(parser.parse("Ин 3:16, Рим 8:28,") == [
            ParsedEntry(raw: "Ин 3:16", line: 1, outcome: .reference(.verses(john, 3, 16))),
            ParsedEntry(raw: "Рим 8:28", line: 1, outcome: .reference(.verses(book("ROM"), 8, 28))),
        ])
        #expect(parser.parse("Ин 3:16,\nРим 8:28,") == [
            ParsedEntry(raw: "Ин 3:16", line: 1, outcome: .reference(.verses(john, 3, 16))),
            ParsedEntry(raw: "Рим 8:28", line: 2, outcome: .reference(.verses(book("ROM"), 8, 28))),
        ])
        #expect(raws("Ин 3:16, Рим 8:28 ,  ;Пс 22:1,") == ["Ин 3:16", "Рим 8:28", "Пс 22:1"])
        #expect(raws("«Ин 3:16», «Рим 8:28»,") == ["Ин 3:16", "Рим 8:28"])
    }

    /// One entry alone keeps its comma: it waits for the next number, and the builder's partial
    /// reading says so.
    @Test func aCommaAtTheEndOfAnEntryAloneStays() {
        #expect(outcome("Ин 3:16,") == .notAReference(.malformedNumbers, at: 8))
        #expect(outcome("Ин 3:16, ;") == .notAReference(.malformedNumbers, at: 8))
        let reading = parser.partialReading(of: "Ин 3:16,")
        #expect(reading.stage == .verse)
        #expect(reading.problem == nil)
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

    /// A comma followed by a digit starts no entry, unless what follows is a numbered book's
    /// name and its numbers (`1 Кор 13:4`): a verse's note stays in its entry.
    @Test func aCommaBeforeADigitStartsNoEntry() {
        #expect(raws("Ин 3:16, 18a") == ["Ин 3:16, 18a"])
        #expect(raws("Ин 3:16,18 x") == ["Ин 3:16,18 x"])
        #expect(outcome("Ин 3:16,18 x") == .notAReference(.trailingText, at: 11))
        #expect(raws("Ин 3:16, 1 Кор 13:4") == ["Ин 3:16", "1 Кор 13:4"])
        #expect(raws("Ин 3:16, 1Кор13:4") == ["Ин 3:16", "1Кор13:4"])
        #expect(raws("Ин 3:16, 2 Пет") == ["Ин 3:16, 2 Пет"])
    }

    /// A comma inside brackets or quotes ends no entry. They are open until they close, or until
    /// the line or the entry (`;`) ends.
    @Test func aCommaInsideBracketsOrQuotesEndsNoEntry() {
        #expect(parser.parse("Ин 3:16 (утро, вечер)") == [
            ParsedEntry(raw: "Ин 3:16 (утро, вечер)", line: 1, outcome: .notAReference(.trailingText, at: 8)),
        ])
        #expect(raws("Ин 3:16 [утро, вечер], Рим 8:28") == ["Ин 3:16 [утро, вечер]", "Рим 8:28"])
        #expect(raws("Ин 3:16 «утро, вечер», Рим 8:28") == ["Ин 3:16 «утро, вечер»", "Рим 8:28"])
        #expect(raws("Ин 3:16 \"утро, вечер\", Рим 8:28") == ["Ин 3:16 \"утро, вечер\"", "Рим 8:28"])
    }

    @Test func anUnclosedBracketEndsWithItsLineOrEntry() {
        #expect(raws("Ин 3:16 (утро, вечер\nРим 8:28, Пс 22:1") == ["Ин 3:16 (утро, вечер", "Рим 8:28", "Пс 22:1"])
        #expect(raws("Ин 3:16 (утро; Рим 8:28, Пс 22:1") == ["Ин 3:16 (утро", "Рим 8:28", "Пс 22:1"])
        #expect(raws("Ин 3:16 \"утро, вечер\nРим 8:28, Пс 22:1") == ["Ин 3:16 \"утро, вечер", "Рим 8:28", "Пс 22:1"])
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
