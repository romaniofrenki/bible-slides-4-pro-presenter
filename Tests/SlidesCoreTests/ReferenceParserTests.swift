import Testing
@testable import SlidesCore

private func book(_ code: String) -> Book { Book(code: code)! }
private let john = book("JHN")

struct ReferenceParserTests {
    let parser = ReferenceParser()

    private func outcomes(_ list: String) -> [ParsedEntry.Outcome] { parser.parse(list).map(\.outcome) }
    private func outcome(_ entry: String) -> ParsedEntry.Outcome? { parser.parse(entry).first?.outcome }

    // MARK: - Splitting the list

    @Test func oneReferencePerLine() {
        #expect(parser.parse("Ин 3:16\nПс 22:1") == [
            ParsedEntry(raw: "Ин 3:16", line: 1, outcome: .reference(.verses(john, 3, 16))),
            ParsedEntry(raw: "Пс 22:1", line: 2, outcome: .reference(.verses(book("PSA"), 22, 1))),
        ])
    }

    @Test func severalOnALineSeparatedBySemicolons() {
        #expect(parser.parse("Ин 3:16; Пс 22:1;Притчи 9:1-6") == [
            ParsedEntry(raw: "Ин 3:16", line: 1, outcome: .reference(.verses(john, 3, 16))),
            ParsedEntry(raw: "Пс 22:1", line: 1, outcome: .reference(.verses(book("PSA"), 22, 1))),
            ParsedEntry(raw: "Притчи 9:1-6", line: 1, outcome: .reference(.verses(book("PRO"), 9, 1, 6))),
        ])
    }

    @Test func mixedLinesAndSemicolonsKeepOrderAndLineNumbers() {
        let entries = parser.parse("Пс 22:1; Ин 3:16\nПритчи 9:1-6\n\nИн 1:1; Пс 1:1")
        #expect(entries.map(\.raw) == ["Пс 22:1", "Ин 3:16", "Притчи 9:1-6", "Ин 1:1", "Пс 1:1"])
        #expect(entries.map(\.line) == [1, 1, 2, 4, 4])
    }

    @Test func emptyLinesAndEmptyEntriesAreSkipped() {
        let entries = parser.parse("\n  \nИн 3:16;; ;\n;\nПс 22:1;\n\n")
        #expect(entries.map(\.raw) == ["Ин 3:16", "Пс 22:1"])
        #expect(entries.map(\.line) == [3, 5])
        #expect(parser.parse("").isEmpty)
        #expect(parser.parse(" ;\n\t").isEmpty)
    }

    @Test func pastedWhitespaceAndLineEnds() {
        let windows = parser.parse("Ин 3:16\r\nПс 22:1\r\n")
        #expect(windows.map(\.line) == [1, 2])
        #expect(windows.map(\.raw) == ["Ин 3:16", "Пс 22:1"])

        let oldMac = parser.parse("Ин 3:16\rПс 22:1\u{2028}Ин 1:1")
        #expect(oldMac.map(\.line) == [1, 2, 3])

        let tabsAndNonBreaking = parser.parse("\tИн\u{00A0}3:16 ;\u{00A0}Песня\u{00A0}Песней\t2:1\t;")
        #expect(tabsAndNonBreaking == [
            ParsedEntry(raw: "Ин\u{00A0}3:16", line: 1, outcome: .reference(.verses(john, 3, 16))),
            ParsedEntry(raw: "Песня\u{00A0}Песней\t2:1", line: 1, outcome: .reference(.verses(book("SNG"), 2, 1))),
        ])
    }

    // MARK: - Reading

    @Test func singleVerseAndRange() {
        #expect(outcome("Ин 3:16") == .reference(Reference(book: john, spans: [
            .init(start: .init(chapter: 3, verse: 16), end: .init(chapter: 3, verse: 16)),
        ])))
        #expect(outcome("Притчи 9:1-6") == .reference(Reference(book: book("PRO"), spans: [
            .init(start: .init(chapter: 9, verse: 1), end: .init(chapter: 9, verse: 6)),
        ])))
    }

    @Test func everyDashReadsAlike() {
        let expected = ParsedEntry.Outcome.reference(.verses(john, 3, 16, 18))
        for entry in ["Ин 3:16-18", "Ин 3:16–18", "Ин 3:16—18", "Ин 3:16−18", "Ин 3:16‐18", "Ин 3 : 16 - 18", "Ин 3:16 – 18"] {
            #expect(outcome(entry) == expected, "\(entry)")
        }
    }

    @Test func dashInsideTheBookNameIsNotARange() {
        #expect(outcome("1-е Коринфянам 13:4") == .reference(.verses(book("1CO"), 13, 4)))
        #expect(outcome("1–е Коринфянам 13:4-7") == .reference(.verses(book("1CO"), 13, 4, 7)))
    }

    @Test func nameAndNumbersSplit() {
        #expect(outcome("1 Кор 13:4-7") == .reference(.verses(book("1CO"), 13, 4, 7)))
        #expect(outcome("2-е Коринфянам 1:3") == .reference(.verses(book("2CO"), 1, 3)))
        #expect(outcome("Песня Песней 2:1") == .reference(.verses(book("SNG"), 2, 1)))
        #expect(outcome("Ин3:16") == .reference(.verses(john, 3, 16)))
        #expect(outcome("1Кор13:4") == .reference(.verses(book("1CO"), 13, 4)))
    }

    @Test func neverChecksExistence() {
        #expect(outcome("Ин 99:99") == .reference(.verses(john, 99, 99)))
        #expect(outcome("Иуд 7:1") == .reference(.verses(book("JUD"), 7, 1)))
    }

    // MARK: - The book

    @Test func entryWithoutBookTakesThePreviousOne() {
        #expect(parser.parse("Ин 3:16; 4:1") == [
            ParsedEntry(raw: "Ин 3:16", line: 1, outcome: .reference(.verses(john, 3, 16))),
            ParsedEntry(raw: "4:1", line: 1, outcome: .reference(.verses(john, 4, 1))),
        ])
        #expect(outcomes("Ин 3:16; 4:1; 5:2-3") == [
            .reference(.verses(john, 3, 16)), .reference(.verses(john, 4, 1)), .reference(.verses(john, 5, 2, 3)),
        ])
    }

    @Test func previousBookIsTakenEvenWhenItsNumbersFailed() {
        #expect(outcomes("Ин 3; 4:1") == [.notAReference(.unsupportedForm, at: 3), .reference(.verses(john, 4, 1))])
    }

    @Test func previousBookOutcomeIsTakenWhenItWasNotFoundOrAmbiguous() {
        #expect(outcomes("Иоан 3:16; 4:1") == [.bookNotFound(name: "Иоан"), .bookNotFound(name: "Иоан")])
        let candidates = ["JOS", "JOB", "JOL", "JON", "JHN"].map(book)
        #expect(outcomes("Jo 3:16; 4:1") == [
            .bookAmbiguous(name: "Jo", candidates: candidates), .bookAmbiguous(name: "Jo", candidates: candidates),
        ])
    }

    @Test func firstEntryWithoutBookIsNoBook() {
        #expect(parser.parse("4:1; Ин 3:16") == [
            ParsedEntry(raw: "4:1", line: 1, outcome: .notAReference(.noBook, at: 0)),
            ParsedEntry(raw: "Ин 3:16", line: 1, outcome: .reference(.verses(john, 3, 16))),
        ])
    }

    @Test func bookIsNotCarriedAcrossLines() {
        #expect(outcomes("Ин 3:16\n4:1") == [.reference(.verses(john, 3, 16)), .notAReference(.noBook, at: 0)])
    }

    @Test func unknownBook() {
        #expect(parser.parse("Иоан 3:16") == [ParsedEntry(raw: "Иоан 3:16", line: 1, outcome: .bookNotFound(name: "Иоан"))])
    }

    @Test func unknownBookIsNamedAsTyped() {
        #expect(outcome("Иоан\u{00A0}–ов 3:16") == .bookNotFound(name: "Иоан\u{00A0}–ов"))
    }

    @Test func ambiguousBookKeepsCandidates() {
        #expect(outcome("Jo 3:16") == .bookAmbiguous(name: "Jo", candidates: ["JOS", "JOB", "JOL", "JON", "JHN"].map(book)))
    }

    @Test func nameWithoutNumbers() {
        #expect(outcome("Ин") == .notAReference(.noNumbers, at: 2))
        #expect(outcome("Песня Песней") == .notAReference(.noNumbers, at: 12))
        // Numbers first, then text: no digit comes after a letter, so this too has no numbers.
        #expect(outcomes("Ин 3:16; 4:1 (чтение)")[1] == .notAReference(.noNumbers, at: 12))
    }

    /// Pasted from a numbered list: the number stays part of the name. `2) Пс` matches nothing,
    /// but `1. Ин` is a real name once `BookNames` drops the dot: 1 John. Stripping list numbers
    /// is not in this version (IN-5 territory); the review step shows the book that was read.
    @Test func leadingListNumberingIsNotStripped() {
        #expect(outcome("2) Пс 22:1") == .bookNotFound(name: "2) Пс"))
        #expect(outcome("12. Ин 3:16") == .bookNotFound(name: "12. Ин"))
        #expect(outcome("1. Ин 3:16") == .reference(.verses(book("1JN"), 3, 16)))
    }

    // MARK: - Numbers that are not read

    @Test func formsOfIN3AreUnsupportedNotMalformed() {
        #expect(outcome("Ин 3") == .notAReference(.unsupportedForm, at: 3))
        #expect(outcome("Ин 3:16,18") == .notAReference(.unsupportedForm, at: 3))
        #expect(outcome("Ин 3:16, 18-20") == .notAReference(.unsupportedForm, at: 3))
        #expect(outcome("Ин 3:16-4:2") == .notAReference(.unsupportedForm, at: 3))
        #expect(outcome("Ин 3-4") == .notAReference(.unsupportedForm, at: 3))
    }

    @Test func trailingTextIsReportedWithItsPosition() {
        // `at` is the first character of the trailing text, after the spaces.
        #expect(parser.parse("Ин 3:16 (чтение)") == [
            ParsedEntry(raw: "Ин 3:16 (чтение)", line: 1, outcome: .notAReference(.trailingText, at: 8)),
        ])
        #expect(outcome("Ин 3:16-18.") == .notAReference(.trailingText, at: 10))
        #expect(outcome("Ин 3:16 2 Кор 5:1") == .notAReference(.trailingText, at: 8))
    }

    @Test func numbersThatAreNoFormAreMalformed() {
        #expect(outcome("Ин 3:") == .notAReference(.malformedNumbers, at: 5))
        #expect(outcome("Ин 3:16-") == .notAReference(.malformedNumbers, at: 8))
        #expect(outcome("Ин 3:16:2") == .notAReference(.malformedNumbers, at: 7))
        #expect(outcome("Ин 3-4:2") == .notAReference(.malformedNumbers, at: 6))
        #expect(outcome("Ин 3:x") == .notAReference(.malformedNumbers, at: 5))
    }

    @Test func backwardsRangeAndZerosAreMalformed() {
        #expect(outcome("Ин 3:18-16") == .notAReference(.malformedNumbers, at: 8))
        #expect(outcome("Ин 3:0") == .notAReference(.malformedNumbers, at: 5))
        #expect(outcome("Ин 0:1") == .notAReference(.malformedNumbers, at: 3))
        #expect(outcome("Ин 3:1-0") == .notAReference(.malformedNumbers, at: 7))
        #expect(outcome("Ин 3:00") == .notAReference(.malformedNumbers, at: 5))
        #expect(outcome("Ин 3:16-16") == .reference(.verses(john, 3, 16)))
    }

    @Test func hugeNumbersDoNotCrash() {
        #expect(outcome("Ин 3:99999999999999999999") == .notAReference(.malformedNumbers, at: 5))
        #expect(outcome("Ин 99999999999999999999:1") == .notAReference(.malformedNumbers, at: 3))
        #expect(outcome("Ин 3:1-99999999999999999999") == .notAReference(.malformedNumbers, at: 7))
    }
}
