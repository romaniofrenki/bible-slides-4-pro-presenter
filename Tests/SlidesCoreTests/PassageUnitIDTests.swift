import SlidesCore
import Testing

private let matthew = Book(code: "MAT")!

/// A made-up translation, not Bible text: Matthew 5 (48 verses) and 6 (34 verses).
private let source = TranslationData(
    info: TranslationInfo(id: "one", name: "one", shortName: "one", language: "ru",
                          numbering: Numbering(scheme: "rsc", corrections: [])),
    books: [.init(code: "MAT", name: "Мф", chapters: Array(repeating: [nil], count: 4) + [
        [nil] + (1...48).map { "м5 \($0)" },
        [nil] + (1...34).map { "м6 \($0)" },
    ])])

private func passage(_ start: (Int, Int), _ end: (Int, Int)) throws -> Passage {
    let reference = Reference(book: matthew, spans: [Reference.Span(
        start: Reference.Point(chapter: start.0, verse: start.1), end: Reference.Point(chapter: end.0, verse: end.1))])
    return try PassageBuilder.passage(for: reference, typedIn: source, from: [source])
}

private func id(_ chapter: Int, _ verse: Int) -> VerseUnitID {
    VerseUnitID(translationID: "one", book: matthew.number, chapter: chapter, verse: verse)
}

struct PassageUnitIDTests {
    @Test func unitIDFindsAVerseInOneChapter() throws {
        let passage = try passage((5, 3), (5, 9))
        #expect(passage.unitID(chapter: nil, verse: 4) == id(5, 4))
        #expect(passage.unitID(chapter: 5, verse: 9) == id(5, 9))
    }

    @Test func unitIDNeedsTheChapterAcrossChapters() throws {
        let passage = try passage((5, 47), (6, 2))
        #expect(passage.unitID(chapter: nil, verse: 1) == nil)
        #expect(passage.unitID(chapter: nil, verse: 47) == nil)
        #expect(passage.unitID(chapter: 6, verse: 1) == id(6, 1))
        #expect(passage.unitID(chapter: 5, verse: 48) == id(5, 48))
    }

    @Test func unitIDOfAVerseNotInThePassageIsNil() throws {
        let passage = try passage((5, 3), (5, 9))
        #expect(passage.unitID(chapter: nil, verse: 10) == nil)
        #expect(passage.unitID(chapter: 6, verse: 4) == nil)
        #expect(passage.unitID(chapter: 5, verse: 2) == nil)
    }
}
