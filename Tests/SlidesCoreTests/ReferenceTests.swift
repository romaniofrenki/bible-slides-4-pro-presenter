import Testing
@testable import SlidesCore

private let john = Book(code: "JHN")!
private let psalms = Book(code: "PSA")!

struct ReferenceTests {
    @Test func singleVerseIsOneSpanFromTheVerseToItself() {
        let point = Reference.Point(chapter: 3, verse: 16)
        #expect(Reference.verses(john, 3, 16) == Reference(book: john, spans: [.init(start: point, end: point)]))
    }

    @Test func verseRangeIsOneSpanInOneChapter() {
        let reference = Reference.verses(john, 3, 16, 18)
        #expect(reference.book == john)
        #expect(reference.spans == [.init(start: .init(chapter: 3, verse: 16), end: .init(chapter: 3, verse: 18))])
    }

    /// The forms IN-3 will read fit the model as it is.
    @Test func modelHoldsCrossChapterRangesWholeChaptersAndVerseLists() {
        let crossChapter = Reference(book: john, spans: [.init(start: .init(chapter: 3, verse: 16), end: .init(chapter: 4, verse: 2))])
        #expect(crossChapter.spans[0].end.chapter == 4)

        let wholeChapter = Reference(book: psalms, spans: [.init(start: .init(chapter: 22, verse: nil), end: .init(chapter: 22, verse: nil))])
        #expect(wholeChapter.spans[0].start.verse == nil)

        let list = Reference(book: john, spans: [
            .init(start: .init(chapter: 3, verse: 16), end: .init(chapter: 3, verse: 16)),
            .init(start: .init(chapter: 3, verse: 18), end: .init(chapter: 3, verse: 18)),
        ])
        #expect(list.spans.count == 2)
    }

    @Test func parsedEntryKeepsRawTextLineAndOutcome() {
        let entry = ParsedEntry(raw: "Ин 3:16", line: 2, outcome: .reference(.verses(john, 3, 16)))
        #expect(entry.raw == "Ин 3:16")
        #expect(entry.line == 2)
        #expect(entry.outcome == .reference(.verses(john, 3, 16)))
        #expect(entry != ParsedEntry(raw: "Ин 3:16", line: 2, outcome: .notAReference(.trailingText, at: 7)))
    }
}
