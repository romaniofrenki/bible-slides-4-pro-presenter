import Testing
import SlidesCore

private func book(_ code: String) -> Book { Book(code: code)! }

/// A span from `CH:V` (or a whole chapter, `verse` nil) to `CH:V`.
private func span(_ chapter: Int, _ verse: Int?, _ endChapter: Int? = nil, _ endVerse: Int? = nil) -> Reference.Span {
    let start = Reference.Point(chapter: chapter, verse: verse)
    let end = Reference.Point(chapter: endChapter ?? chapter, verse: endChapter == nil ? (endVerse ?? verse) : endVerse)
    return Reference.Span(start: start, end: end)
}

/// The whole chapter.
private func chapter(_ number: Int) -> Reference.Span { span(number, nil) }

/// The whole chapters, `first` to `last`.
private func chapters(_ first: Int, _ last: Int) -> Reference.Span { span(first, nil, last, nil) }

/// `CH:V` or `CH:V-V` within one chapter.
private func verses(_ chapter: Int, _ from: Int, _ to: Int? = nil) -> Reference.Span { span(chapter, from, chapter, to ?? from) }

/// The other number forms (IN-3): items separated by commas; a number before any `:` is a
/// chapter; after one, a bare number is a verse of the chapter the item before it ended in; a
/// one-chapter book reads every bare number as a verse.
struct ReferenceFormsTests {
    let parser = ReferenceParser()

    private func outcome(_ entry: String) -> ParsedEntry.Outcome? { parser.parse(entry).first?.outcome }
    private func reads(_ entry: String, _ code: String, _ spans: [Reference.Span]) -> Bool {
        outcome(entry) == .reference(Reference(book: book(code), spans: spans))
    }

    // MARK: - The ticket's list

    @Test func wholeChaptersAndChapterLists() {
        #expect(reads("Пс 22", "PSA", [chapter(22)]))
        #expect(reads("Пс 22-23", "PSA", [chapters(22, 23)]))
        #expect(reads("Пс 22,23", "PSA", [chapter(22), chapter(23)]))
        #expect(reads("Пс 22,23:1", "PSA", [chapter(22), verses(23, 1)]))
    }

    @Test func rangeAcrossChapters() {
        #expect(reads("Ин 3:16-4:2", "JHN", [span(3, 16, 4, 2)]))
        #expect(reads("Ин 3:16-3:18", "JHN", [verses(3, 16, 18)]))
    }

    @Test func verseLists() {
        #expect(reads("Ин 3:16,18,20-22", "JHN", [verses(3, 16), verses(3, 18), verses(3, 20, 22)]))
        #expect(reads("Мф 5:3,5:5-6:2,6:4", "MAT", [verses(5, 3), span(5, 5, 6, 2), verses(6, 4)]))
    }

    /// Review focus 1: after an item that crosses chapters, a bare number is a verse of the
    /// chapter the item ended in.
    @Test func aBareVerseIsInTheChapterTheItemBeforeEndedIn() {
        #expect(reads("Ин 3:16-18,4:1-5:2,7", "JHN", [verses(3, 16, 18), span(4, 1, 5, 2), verses(5, 7)]))
        #expect(reads("Мф 5:3,5:5-6:2,4", "MAT", [verses(5, 3), span(5, 5, 6, 2), verses(6, 4)]))
        #expect(reads("Мф 5:3,5:5-6:2,6:4", "MAT", [verses(5, 3), span(5, 5, 6, 2), verses(6, 4)]))
        // A whole chapter sets no chapter for the verses after it: only a `:` does.
        #expect(reads("Пс 22,23:1,3-4", "PSA", [chapter(22), verses(23, 1), verses(23, 3, 4)]))
    }

    /// Review focus 2: a one-chapter book has no chapter to name.
    @Test func aOneChapterBookReadsEveryBareNumberAsAVerse() {
        #expect(reads("Иуд 3", "JUD", [verses(1, 3)]))
        #expect(reads("Иуд 1", "JUD", [verses(1, 1)]))
        #expect(reads("Иуд 3-5", "JUD", [verses(1, 3, 5)]))
        #expect(reads("Иуд 3,5", "JUD", [verses(1, 3), verses(1, 5)]))
        #expect(reads("Иуд 1:3", "JUD", [verses(1, 3)]))
        #expect(reads("Иуд 1:3,5", "JUD", [verses(1, 3), verses(1, 5)]))
        #expect(reads("Флм 4-7", "PHM", [verses(1, 4, 7)]))
        #expect(reads("Авд 1", "OBA", [verses(1, 1)]))
        #expect(reads("3 Ин 2", "3JN", [verses(1, 2)]))
    }

    /// A numbered book's leading number is part of its name, never a chapter.
    @Test func aNumberedBooksLeadingNumberIsNeverAChapter() {
        #expect(reads("2 Ин 5", "2JN", [verses(1, 5)]))
        #expect(reads("2Ин 5", "2JN", [verses(1, 5)]))
        #expect(reads("1 Ин 3", "1JN", [chapter(3)]))
        #expect(reads("1 Кор 13", "1CO", [chapter(13)]))
    }

    @Test func anInheritedOneChapterBookReadsBareNumbersAsVerses() {
        #expect(parser.parse("Иуд 3; 5").map(\.outcome) == [
            .reference(Reference(book: book("JUD"), spans: [verses(1, 3)])),
            .reference(Reference(book: book("JUD"), spans: [verses(1, 5)])),
        ])
        #expect(parser.parse("Пс 22; 23").map(\.outcome) == [
            .reference(Reference(book: book("PSA"), spans: [chapter(22)])),
            .reference(Reference(book: book("PSA"), spans: [chapter(23)])),
        ])
    }

    @Test func spacesAroundTheSeparatorsAreFine() {
        #expect(reads("Мф 5 : 3 , 5 : 5 - 6 : 2 , 6 : 4", "MAT", [verses(5, 3), span(5, 5, 6, 2), verses(6, 4)]))
        #expect(reads("Пс 22 - 23", "PSA", [chapters(22, 23)]))
        #expect(reads("Пс 22 , 23", "PSA", [chapter(22), chapter(23)]))
        #expect(reads("Ин 3:16 – 4:2", "JHN", [span(3, 16, 4, 2)]))
    }

    /// Whether a chapter or verse exists is the passage builder's question.
    @Test func neverChecksExistence() {
        #expect(reads("Иуд 99", "JUD", [verses(1, 99)]))
        #expect(reads("Пс 151-200", "PSA", [chapters(151, 200)]))
    }

    // MARK: - What stays malformed (review focus 3)

    @Test func whatStaysMalformed() {
        // A range whose start names no verse and whose end does: at the `:`.
        #expect(outcome("Ин 3-4:2") == .notAReference(.malformedNumbers, at: 6))
        // A number left unfinished: at the end.
        #expect(outcome("Ин 3:16-") == .notAReference(.malformedNumbers, at: 8))
        #expect(outcome("Ин 3:16,") == .notAReference(.malformedNumbers, at: 8))
        #expect(outcome("Пс 22,") == .notAReference(.malformedNumbers, at: 6))
        #expect(outcome("Пс 22-") == .notAReference(.malformedNumbers, at: 6))
        #expect(outcome("Ин 3:16-4:") == .notAReference(.malformedNumbers, at: 10))
        // A stray separator.
        #expect(outcome("Ин 3:16,,18") == .notAReference(.malformedNumbers, at: 8))
        #expect(outcome("Ин 3:16-4:2:1") == .notAReference(.malformedNumbers, at: 11))
    }

    /// Backwards within what the parser can see: at the end's first number.
    @Test func backwardsRangesStayMalformed() {
        #expect(outcome("Ин 3:18-16") == .notAReference(.malformedNumbers, at: 8))
        #expect(outcome("Ин 9-8") == .notAReference(.malformedNumbers, at: 5))
        #expect(outcome("Ин 9:1-8:5") == .notAReference(.malformedNumbers, at: 7))
        #expect(outcome("Ин 3:16-3:2") == .notAReference(.malformedNumbers, at: 8))
        #expect(outcome("Ин 3:16,20-18") == .notAReference(.malformedNumbers, at: 11))
        #expect(outcome("Иуд 5-3") == .notAReference(.malformedNumbers, at: 6))
    }

    @Test func aZeroAnywhereIsMalformed() {
        #expect(outcome("Пс 0") == .notAReference(.malformedNumbers, at: 3))
        #expect(outcome("Пс 22-0") == .notAReference(.malformedNumbers, at: 6))
        #expect(outcome("Пс 22,0") == .notAReference(.malformedNumbers, at: 6))
        #expect(outcome("Ин 3:16,0") == .notAReference(.malformedNumbers, at: 8))
        #expect(outcome("Ин 3:16-0:2") == .notAReference(.malformedNumbers, at: 8))
        #expect(outcome("Ин 3:16-4:0") == .notAReference(.malformedNumbers, at: 10))
        #expect(outcome("Иуд 0") == .notAReference(.malformedNumbers, at: 4))
    }

    /// Numbers that are no form first, then a backwards range, then text after the numbers.
    @Test func problemsInOrderOfImportance() {
        // Trailing text without a letter: after a comma, text with one is another entry (E07-T05).
        #expect(outcome("Ин 3:16,20-18 (?)") == .notAReference(.malformedNumbers, at: 11))
        #expect(outcome("Ин 3:18-16,0") == .notAReference(.malformedNumbers, at: 11))
        #expect(outcome("Пс 22 (x)") == .notAReference(.trailingText, at: 6))
        #expect(outcome("Ин 3:16,18 !") == .notAReference(.trailingText, at: 11))
        #expect(outcome("Ин 3:16-4:2.") == .notAReference(.trailingText, at: 11))
    }

    /// A comma followed by text with a letter ends the entry (E07-T05): the numbers before it
    /// read alone. `ReferenceListTests` has the rest.
    @Test func aCommaBeforeAnotherBooksNameEndsTheEntry() {
        #expect(reads("Ин 3:16, Рим 8:28", "JHN", [verses(3, 16)]))
        #expect(reads("Ин 3:16, 1 Кор 13:4", "JHN", [verses(3, 16)]))
        #expect(parser.parse("Ин 3:16, 1 Кор 13:4").count == 2)
    }
}
