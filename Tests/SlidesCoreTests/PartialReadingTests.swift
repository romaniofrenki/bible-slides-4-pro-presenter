import Testing
@testable import SlidesCore

private func book(_ code: String) -> Book { Book(code: code)! }
private let john = book("JHN")

struct PartialReadingTests {
    let parser = ReferenceParser()

    private func reading(_ text: String) -> PartialReading { parser.partialReading(of: text) }

    // MARK: - The design's cases

    @Test func nameBeingTypedThatIsOneBookWaitsForTheChapter() {
        let ин = reading("ин")
        #expect(ин == PartialReading(name: "ин", nameRange: 0..<2, books: .book(john), chapter: nil, verses: nil,
                                     numbersRange: nil, stage: .chapter, problem: nil))
        #expect(reading("john").books == .book(john))
        #expect(reading("john").stage == .chapter)
    }

    @Test func namePrefixIsNoBookYet() {
        let typed = reading("от иоа")
        #expect(typed.name == "от иоа")
        #expect(typed.nameRange == 0..<6)
        #expect(typed.books == .notFound)
        #expect(typed.stage == .name)
        #expect(typed.problem == nil)
    }

    @Test func listMarkerNameIsBothBooks() {
        let marked = reading("1. Ин")
        #expect(marked.name == "1. Ин")
        #expect(marked.nameRange == 0..<5)
        #expect(marked.books == .ambiguous([john, book("1JN")]))
        #expect(marked.stage == .name)
        #expect(marked.problem == nil)
        #expect(reading("1. Ин 3:16").books == .ambiguous([john, book("1JN")]))
        #expect(reading("1. Ин 3:16").stage == .name)
    }

    @Test func noBookKeepsTheNumbersItRead() {
        #expect(reading("Нечто 3:16") == PartialReading(
            name: "Нечто", nameRange: 0..<5, books: .notFound, chapter: 3, verses: 16...16,
            numbersRange: 6..<10, stage: .name, problem: nil))
    }

    @Test func typedChapterWaitsForTheVerse() {
        #expect(reading("Ин 3") == PartialReading(
            name: "Ин", nameRange: 0..<2, books: .book(john), chapter: 3, verses: nil,
            numbersRange: 3..<4, stage: .complete, problem: nil))
        let colon = reading("Ин 3:")
        #expect(colon.chapter == 3)
        #expect(colon.verses == nil)
        #expect(colon.numbersRange == 3..<5)
        #expect(colon.stage == .verse)
        #expect(colon.problem == nil)
    }

    @Test func verseAndRangeAreComplete() {
        #expect(reading("Ин 3:16") == PartialReading(
            name: "Ин", nameRange: 0..<2, books: .book(john), chapter: 3, verses: 16...16,
            numbersRange: 3..<7, stage: .complete, problem: nil))
        let range = reading("Ин 3:16–18")
        #expect(range.verses == 16...18)
        #expect(range.stage == .complete)
        #expect(range.numbersRange == 3..<10)
    }

    @Test func rangeBeingTypedKeepsItsFirstVerse() {
        let open = reading("Ин 3:16-")
        #expect(open.verses == 16...16)
        #expect(open.stage == .verse)
        #expect(open.problem == nil)
        #expect(open.numbersRange == 3..<8)
    }

    @Test func aLongerFormKeepsItsFirstItem() {
        let list = reading("Ин 3:16,18")
        #expect(list.chapter == 3)
        #expect(list.verses == 16...16)
        #expect(list.stage == .complete)
        #expect(list.problem == nil)

        let across = reading("Ин 3:16-4:2")
        #expect(across.verses == 16...16)
        #expect(across.problem == nil)

        let chapters = reading("Ин 3-4")
        #expect(chapters.chapter == 3)
        #expect(chapters.verses == nil)
        #expect(chapters.problem == nil)
    }

    @Test func malformedNumbersSayWhy() {
        let zeroVerse = reading("Ин 3:0")
        #expect(zeroVerse.stage == .verse)
        #expect(zeroVerse.verses == nil)
        #expect(zeroVerse.problem == .notAReference(.malformedNumbers, at: 5))

        let zeroChapter = reading("Ин 0:1")
        #expect(zeroChapter.stage == .chapter)
        #expect(zeroChapter.chapter == nil)
        #expect(zeroChapter.problem == .notAReference(.malformedNumbers, at: 3))

        let backwards = reading("Ин 3:18-16")
        #expect(backwards.verses == 18...18)
        #expect(backwards.problem == .notAReference(.malformedNumbers, at: 8))
    }

    @Test func trailingTextSaysWhy() {
        let trailing = reading("Ин 3:16 (чтение)")
        #expect(trailing.verses == 16...16)
        #expect(trailing.numbersRange == 3..<7)
        #expect(trailing.stage == .verse)
        #expect(trailing.problem == .notAReference(.trailingText, at: 8))
    }

    @Test func secondEntryIsTextAfterTheFirst() {
        let two = reading("Ин 3:16; 4:1")
        #expect(two.verses == 16...16)
        #expect(two.stage == .verse)
        #expect(two.problem == .notAReference(.trailingText, at: 7))
        #expect(reading("Ин 3:16;").stage == .complete)
        #expect(reading("Ин 3:16\n").stage == .complete)
    }

    @Test func emptyAndNumbersOnly() {
        #expect(reading("") == PartialReading(name: "", nameRange: 0..<0, books: .notFound, chapter: nil, verses: nil,
                                              numbersRange: nil, stage: .name, problem: nil))
        #expect(reading("  ").stage == .name)
        #expect(reading("3:16") == PartialReading(name: "", nameRange: 0..<0, books: .notFound, chapter: 3, verses: 16...16,
                                                  numbersRange: 0..<4, stage: .name, problem: nil))
    }

    /// Offsets are in the field's own text: leading spaces and invisible characters count.
    @Test func offsetsAreInTheTextAsGiven() {
        let spaced = reading("  Ин\u{200B} 3:16")
        #expect(spaced.name == "Ин")
        #expect(spaced.nameRange == 2..<4)
        #expect(spaced.numbersRange == 6..<10)
        #expect(spaced.stage == .complete)
        #expect(reading("Ин\u{200B} 3:16 x").problem == .notAReference(.trailingText, at: 9))
        #expect(reading("\u{00A0}Иоан\u{00A0}–ов 3").name == "Иоан\u{00A0}–ов")
        #expect(reading("\u{00A0}Иоан\u{00A0}–ов 3").nameRange == 1..<9)
    }

    // MARK: - Numbered books: the name ends where the parser says

    @Test func numberedBookNamesEndWhereTheParserSays() {
        let first = reading("1 Кор")
        #expect(first.name == "1 Кор")
        #expect(first.books == .book(book("1CO")))
        #expect(first.stage == .chapter)
        #expect(first.numbersRange == nil)

        let chapter = reading("1 кор 13")
        #expect(chapter.name == "1 кор")
        #expect(chapter.nameRange == 0..<5)
        #expect(chapter.chapter == 13)
        #expect(chapter.numbersRange == 6..<8)
        #expect(chapter.stage == .complete)

        let ordinal = reading("1-е Коринфянам 13:4")
        #expect(ordinal.name == "1-е Коринфянам")
        #expect(ordinal.books == .book(book("1CO")))
        #expect(ordinal.chapter == 13)
        #expect(ordinal.verses == 4...4)
        #expect(ordinal.stage == .complete)

        let kingdoms = reading("3 Царств 2:1")
        #expect(kingdoms.name == "3 Царств")
        #expect(kingdoms.books == .book(book("1KI")))
        #expect(kingdoms.stage == .complete)

        #expect(reading("1 Ин").books == .book(book("1JN")))
        #expect(reading("1 Ин").chapter == nil)
        let johnOne = reading("Ин 1")
        #expect(johnOne.books == .book(john))
        #expect(johnOne.chapter == 1)
    }

    // MARK: - One set of rules

    static let texts: [String] = [
        "", " ", "И", "Ин", "ин", "john", "от иоа", "От Иоанна", "Ин ", "Ин 3", "Ин 3:", "Ин 3:1", "Ин 3:16",
        "Ин 3:16-", "Ин 3:16-1", "Ин 3:16-18", "Ин 3:16–18", "Ин 3 : 16 - 18", "Ин 3:16,", "Ин 3:16,18",
        "Ин 3:16-4", "Ин 3:16-4:", "Ин 3:16-4:2", "Ин 3-", "Ин 3-4", "Ин 3:0", "Ин 0:1", "Ин 3:18-16",
        "Ин 3:16 (чтение)", "Ин 3.16", "Ин 3 16", "Ин 3:16:2", "Ин 3:16; 4:1", "Ин 3:16;", "Ин 3:16\nПс 22:1",
        "1 Кор", "1 кор 13", "1 Кор 13:4-7", "1-е Коринфянам 13:4", "3 Царств 2:1", "1 Ин", "1 Ин 3:16",
        "1. Ин 3:16", "1) Ин 3:16", "1. Кор 13:4", "Jo 1:1", "Иоа 3:16", "3:16", "4:1 (чтение)",
        "Песня Песней 2:1", "Ин3:16", "1Кор13:4", "\u{FEFF}Ин 3:16", "Ин\u{200B} 3:1\u{00AD}6", "  Ин 3:16  ",
        "Ин 99999999999999999999:1", "Пс 22:1", "Притчи 9:1-6", "I. John 3:16", "Нечто 3:16",
    ]

    @Test func completeExactlyWhenTheParserReadsAReference() {
        #expect(Self.texts.count == 60)
        for text in Self.texts {
            let partial = reading(text)
            let parsed = parser.parse(text)
            if parsed.count == 1, case .reference(let reference) = parsed[0].outcome {
                #expect(partial.stage == .complete, "\(text)")
                #expect(partial.problem == nil, "\(text)")
                let span = reference.spans[0]
                #expect(partial.books == .book(reference.book), "\(text)")
                #expect(partial.chapter == span.start.chapter, "\(text)")
                if let from = span.start.verse, let to = span.end.verse, span.end.chapter == span.start.chapter {
                    #expect(partial.verses == from...to, "\(text)")
                } else if span.start.verse == nil {
                    #expect(partial.verses == nil, "\(text)")
                }
            } else {
                #expect(partial.stage != .complete, "\(text)")
            }
        }
    }
}
