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
            ParsedEntry(raw: "4:1", line: 1, outcome: .reference(.verses(john, 4, 1)), standaloneText: "Ин 4:1"),
        ])
        #expect(outcomes("Ин 3:16; 4:1; 5:2-3") == [
            .reference(.verses(john, 3, 16)), .reference(.verses(john, 4, 1)), .reference(.verses(john, 5, 2, 3)),
        ])
    }

    @Test func previousBookIsTakenEvenWhenItsNumbersFailed() {
        #expect(outcomes("Ин 0; 4:1") == [.notAReference(.malformedNumbers, at: 3), .reference(.verses(john, 4, 1))])
    }

    @Test func previousBookOutcomeIsTakenWhenItWasNotFoundOrAmbiguous() {
        #expect(outcomes("Иоа 3:16; 4:1") == [.bookNotFound(name: "Иоа"), .bookNotFound(name: "Иоа")])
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
        #expect(parser.parse("Иоа 3:16") == [ParsedEntry(raw: "Иоа 3:16", line: 1, outcome: .bookNotFound(name: "Иоа"))])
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
    }

    /// An entry that starts with a digit and has no digit after a letter is numbers, then text.
    @Test func numbersFirstThenTextIsTrailingTextOnTheInheritedBook() {
        #expect(outcomes("Ин 3:16; 4:1 (чтение)")[1] == .notAReference(.trailingText, at: 4))
        #expect(outcome("4:1 (чтение)") == .notAReference(.noBook, at: 0))
        #expect(outcomes("Ин 3:16; 4 : 1 x")[1] == .notAReference(.trailingText, at: 6))
    }

    /// Only `CH:` at the start makes an entry numbers first: a numbered book's name alone is a name.
    @Test func numberedBookNameAloneHasNoNumbers() {
        #expect(outcome("1 Кор") == .notAReference(.noNumbers, at: 5))
        #expect(outcome("1-е Коринфянам") == .notAReference(.noNumbers, at: 14))
        #expect(outcomes("Ин 3:16; 2 Пет")[1] == .notAReference(.noNumbers, at: 5))
    }

    @Test func nameWithoutNumbersHandsNoBookOn() {
        #expect(outcomes("Ин; 3:16") == [.notAReference(.noNumbers, at: 2), .notAReference(.noBook, at: 0)])
    }

    /// Pasted from a numbered list (`N.`, `N)`, `(N)`): the name is looked up with and without
    /// the marker, and every book either gives is a candidate.
    @Test func listMarkerThatOnlyOneReadingMakesABookGivesThatBook() {
        #expect(outcome("1) Ин 3:16") == .reference(.verses(john, 3, 16)))
        #expect(outcome("(1) Ин 3:16") == .reference(.verses(john, 3, 16)))
        #expect(outcome("12. Ин 3:16") == .reference(.verses(john, 3, 16)))
        #expect(outcome("2) Пс 22:1") == .reference(.verses(book("PSA"), 22, 1)))
        #expect(outcome("1. Иак 1:5") == .reference(.verses(book("JAS"), 1, 5)))
        #expect(outcome("1. Царств 3:1") == .reference(.verses(book("1SA"), 3, 1)))
        #expect(outcome("1. Кор 13:4") == .reference(.verses(book("1CO"), 13, 4)))
        #expect(outcome("1. Петра 1:3") == .reference(.verses(book("1PE"), 1, 3)))
        #expect(outcome("1. Тим 2:1") == .reference(.verses(book("1TI"), 2, 1)))
    }

    @Test func listMarkerThatBothReadingsMakeABookIsAmbiguous() {
        #expect(outcome("1. Ин 3:16") == .bookAmbiguous(name: "1. Ин", candidates: [john, book("1JN")]))
        #expect(outcome("1. John 3:16") == .bookAmbiguous(name: "1. John", candidates: [john, book("1JN")]))
        // The table lists `Corinthians` alone for 1 Corinthians.
        #expect(outcome("2. Corinthians 1:3") == .bookAmbiguous(name: "2. Corinthians", candidates: [book("1CO"), book("2CO")]))
    }

    @Test func listMarkerWithAnAmbiguousReadingGivesEveryCandidate() {
        let jo = ["JOS", "JOB", "JOL", "JON", "JHN"].map(book)
        #expect(outcome("5. Jo 1:1") == .bookAmbiguous(name: "5. Jo", candidates: jo))
        #expect(outcome("3. Jo 1:1") == .bookAmbiguous(name: "3. Jo", candidates: jo + [book("3JN")]))
        #expect(outcome("1. Jo 1:1") == .bookAmbiguous(name: "1. Jo", candidates: jo + [book("1JN")]))
    }

    @Test func iohanWithAListMarkerIsJohnOrFirstJohn() {
        #expect(outcome("Иоан 3:16") == .reference(.verses(john, 3, 16)))
        #expect(outcome("1. Иоан 4:8") == .bookAmbiguous(name: "1. Иоан", candidates: [book("JHN"), book("1JN")]))
    }

    @Test func listMarkerWithNoBookEitherWayIsNotFound() {
        #expect(outcome("1. Иоа 3:16") == .bookNotFound(name: "1. Иоа"))
    }

    @Test func numberWithoutMarkerAndRomanNumeralsStayPartOfTheName() {
        #expect(outcome("1 Ин 3:16") == .reference(.verses(book("1JN"), 3, 16)))
        #expect(outcome("I. John 3:16") == .reference(.verses(book("1JN"), 3, 16)))
        #expect(outcome("II. Кор 1:3") == .reference(.verses(book("2CO"), 1, 3)))
    }

    // MARK: - Invisible characters

    @Test func formatCharactersAreDropped() {
        #expect(parser.parse("\u{FEFF}Ин 3:16") == [ParsedEntry(raw: "Ин 3:16", line: 1, outcome: .reference(.verses(john, 3, 16)))])
        #expect(outcome("\u{200F}Ин 3:16") == .reference(.verses(john, 3, 16)))
        #expect(outcome("Ин 3:16 \u{200F}") == .reference(.verses(john, 3, 16)))
        #expect(parser.parse("Ин\u{200B} 3:1\u{00AD}6\u{2060}") == [ParsedEntry(raw: "Ин 3:16", line: 1, outcome: .reference(.verses(john, 3, 16)))])
        #expect(outcome("\u{200E}Ин 3:16\u{200C}\u{200D}") == .reference(.verses(john, 3, 16)))
    }

    // MARK: - Standalone text

    @Test func standaloneTextAddsTheInheritedName() {
        #expect(parser.parse("Ин 3:16; 4:1").map(\.standaloneText) == ["Ин 3:16", "Ин 4:1"])
        #expect(parser.parse("1 Кор 13:4; 14:1; 15:3-4").map(\.standaloneText) == ["1 Кор 13:4", "1 Кор 14:1", "1 Кор 15:3-4"])
        #expect(parser.parse("4:1; Ин").map(\.standaloneText) == ["4:1", "Ин"])
    }

    /// Parsing an entry's standalone text on its own gives the entry's outcome, with any offset
    /// moved by the name that was added in front.
    @Test func standaloneTextReadsAloneLikeTheEntry() {
        let list = "Ин 3:16; 4:1; 5:2-3 (x); 6\nJo 1:1; 2:3\nИоа 1:1; 2:2\n1. Ин 1:1; 2:2\n7:1; Пс 22:1; 23:1-6"
        let entries = parser.parse(list)
        #expect(entries.count == 13)
        for entry in entries {
            let alone = parser.parse(entry.standaloneText)
            #expect(alone.count == 1, "\(entry.standaloneText)")
            let added = entry.standaloneText.count - entry.raw.count
            var expected = entry.outcome
            if case .notAReference(let problem, let at) = expected { expected = .notAReference(problem, at: at + added) }
            #expect(alone.first?.outcome == expected, "\(entry.standaloneText)")
        }
    }

    // MARK: - Numbers that are not read

    /// The forms of IN-3 are references; `ReferenceFormsTests` has the rest.
    @Test func formsOfIN3AreReferences() {
        #expect(outcome("Ин 3") == .reference(Reference(book: john, spans: [.init(start: .init(chapter: 3, verse: nil), end: .init(chapter: 3, verse: nil))])))
        #expect(outcome("Ин 3:16,18") == .reference(Reference(book: john, spans: [.verse(3, 16, 16), .verse(3, 18, 18)])))
        #expect(outcome("Ин 3:16, 18-20") == .reference(Reference(book: john, spans: [.verse(3, 16, 16), .verse(3, 18, 20)])))
        #expect(outcome("Ин 3:16-4:2") == .reference(Reference(book: john, spans: [.init(start: .init(chapter: 3, verse: 16), end: .init(chapter: 4, verse: 2))])))
        #expect(outcome("Ин 3-4") == .reference(Reference(book: john, spans: [.init(start: .init(chapter: 3, verse: nil), end: .init(chapter: 4, verse: nil))])))
    }

    @Test func junkAfterAChapterIsTrailingTextNotALaterForm() {
        #expect(outcome("Ин 3.16") == .notAReference(.trailingText, at: 4))
        #expect(outcome("Ин 3 16") == .notAReference(.trailingText, at: 5))
        #expect(outcome("Ин 3-4 x") == .notAReference(.trailingText, at: 7))
        #expect(outcome("Ин 3 : 16 , 18") == .reference(Reference(book: john, spans: [.verse(3, 16, 16), .verse(3, 18, 18)])))
        #expect(outcome("Ин 3 - 4") == .reference(Reference(book: john, spans: [.init(start: .init(chapter: 3, verse: nil), end: .init(chapter: 4, verse: nil))])))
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

private extension Reference.Span {
    /// `CH:V-V` within one chapter.
    static func verse(_ chapter: Int, _ from: Int, _ to: Int) -> Self {
        .init(start: .init(chapter: chapter, verse: from), end: .init(chapter: chapter, verse: to))
    }
}
