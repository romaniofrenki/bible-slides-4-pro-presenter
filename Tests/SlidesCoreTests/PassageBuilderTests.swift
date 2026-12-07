import Testing
import SlidesCore

private func book(_ code: String) -> Book { Book(code: code)! }
private func at(_ code: String, _ chapter: Int, _ verse: Int) -> VerseLocation {
    VerseLocation(book: book(code), chapter: chapter, verse: verse)
}
private func point(_ chapter: Int, _ verse: Int?) -> Reference.Point {
    Reference.Point(chapter: chapter, verse: verse)
}
private func span(_ start: Reference.Point, _ end: Reference.Point) -> Reference.Span {
    Reference.Span(start: start, end: end)
}

/// A chapter of made-up texts: `"<tag> c:v"` for verses 1...last, nil at verse 0 unless a title
/// is given, and nil at every verse listed in `gaps`.
private func chapter(_ tag: String, _ number: Int, last: Int, title: String? = nil, gaps: Set<Int> = []) -> [String?] {
    [title] + (1...last).map { gaps.contains($0) ? nil : "\(tag) \(number):\($0)" }
}

private let rsc = Numbering(scheme: "rsc", corrections: [])

private func info(_ id: String, numbering: Numbering = rsc) -> TranslationInfo {
    TranslationInfo(id: id, name: id, shortName: id, language: "ru", numbering: numbering)
}

/// A made-up translation, not Bible text: Proverbs 9 (18 verses), John 3 (36 verses, 17 a gap),
/// Matthew 5–6 (48 and 34 verses), Psalms 1 (6 verses, no title) and 22–23 (titled).
private let first = TranslationData(info: info("one"), books: [
    .init(code: "PRO", name: "Притчи", chapters: (1...9).map { chapter("П", $0, last: 18) }),
    .init(code: "JHN", name: "Иоанна", chapters: (1...3).map { chapter("И", $0, last: 36, gaps: $0 == 3 ? [17] : []) }),
    .init(code: "MAT", name: "Матфея", chapters: [chapter("М", 1, last: 25)] + (2...4).map { chapter("М", $0, last: 20) }
        + [chapter("М", 5, last: 48), chapter("М", 6, last: 34)]),
    .init(code: "PSA", name: "Псалом", chapters: [chapter("Пс", 1, last: 6)] + (2...21).map { chapter("Пс", $0, last: 10) }
        + [chapter("Пс", 22, last: 6, title: "Песнь 22."), chapter("Пс", 23, last: 6, title: "Песнь 23.")]),
])

/// A second made-up translation in the same numbering: its own book names, John 3 without
/// verse 18, and no Matthew.
private let second = TranslationData(info: info("two"), books: [
    .init(code: "PRO", name: "Proverbs", chapters: (1...9).map { chapter("P", $0, last: 18) }),
    .init(code: "JHN", name: "John", chapters: (1...3).map { chapter("J", $0, last: 36, gaps: $0 == 3 ? [18] : []) }),
])

private func build(_ reference: Reference, from sources: [any VerseSource] = [first]) throws(PassageError) -> Passage {
    try PassageBuilder.passage(for: reference, typedIn: first, from: sources)
}

private func locations(_ passage: Passage, _ index: Int = 0) -> [VerseLocation] {
    passage.units.flatMap { $0.verses[index].map(\.location) }
}

struct PassageBuilderTests {
    @Test func singleVerseAndRange() throws {
        let one = try build(.verses(book("PRO"), 9, 1))
        #expect(one.reference == .verses(book("PRO"), 9, 1))
        #expect(one.translations == [first.info])
        #expect(one.bookNames == ["Притчи"])
        #expect(one.units.count == 1)
        #expect(one.units[0].verses == [[VerseUnit.Verse(location: at("PRO", 9, 1), text: "П 9:1")]])

        let run = try build(.verses(book("PRO"), 9, 1, 6))
        #expect(locations(run) == (1...6).map { at("PRO", 9, $0) })
        #expect(run.units.map { $0.verses[0][0].text } == (1...6).map { "П 9:\($0)" })
    }

    @Test func unitIDIsTheVerseLocation() throws {
        let passage = try build(.verses(book("PRO"), 9, 5, 6))
        #expect(passage.units.map(\.id) == [
            VerseUnitID(translationID: "one", book: 20, chapter: 9, verse: 5),
            VerseUnitID(translationID: "one", book: 20, chapter: 9, verse: 6),
        ])
        #expect(VerseUnitID(translationID: "one", location: at("PRO", 9, 5)) == passage.units[0].id)
    }

    @Test func chapterAndVerseErrorsUseTheTranslationsBookName() {
        #expect(throws: PassageError.noSuchChapter(book: "Притчи", chapter: 32)) {
            try build(.verses(book("PRO"), 32, 1))
        }
        #expect(throws: PassageError.noSuchVerse(book: "Притчи", chapter: 9, verse: 19)) {
            try build(.verses(book("PRO"), 9, 19))
        }
        // A named verse that is a gap in the data doesn't exist either.
        #expect(throws: PassageError.noSuchVerse(book: "Иоанна", chapter: 3, verse: 17)) {
            try build(.verses(book("JHN"), 3, 17))
        }
        // The typed-in translation lacks the book.
        #expect(throws: PassageError.bookMissing(book("GEN"), translation: "one")) {
            try build(.verses(book("GEN"), 1, 1))
        }
    }

    @Test func rangePastChapterEndIsAnError() {
        #expect(throws: PassageError.noSuchVerse(book: "Притчи", chapter: 9, verse: 40)) {
            try build(.verses(book("PRO"), 9, 1, 40))
        }
        // The end's chapter is checked too.
        #expect(throws: PassageError.noSuchChapter(book: "Притчи", chapter: 10)) {
            try build(Reference(book: book("PRO"), spans: [span(point(9, 1), point(10, 2))]))
        }
    }

    @Test func gapInsideARangeIsSkipped() throws {
        let passage = try build(.verses(book("JHN"), 3, 16, 18))
        #expect(locations(passage) == [at("JHN", 3, 16), at("JHN", 3, 18)])
    }

    @Test func wholeChapterStartsAtTheTitle() throws {
        let passage = try build(Reference(book: book("PSA"), spans: [span(point(22, nil), point(22, nil))]))
        #expect(locations(passage) == (0...6).map { at("PSA", 22, $0) })
        #expect(passage.units[0].verses[0][0].text == "Песнь 22.")
    }

    @Test func wholeChapterWithoutTitleStartsAtOne() throws {
        let passage = try build(Reference(book: book("PSA"), spans: [span(point(1, nil), point(1, nil))]))
        #expect(locations(passage) == (1...6).map { at("PSA", 1, $0) })
    }

    @Test func namedVerseOneExcludesTheTitle() throws {
        let passage = try build(.verses(book("PSA"), 22, 1, 3))
        #expect(locations(passage) == (1...3).map { at("PSA", 22, $0) })
    }

    @Test func spanAcrossAChapterEnd() throws {
        let passage = try build(Reference(book: book("MAT"), spans: [span(point(5, 47), point(6, 2))]))
        #expect(locations(passage) == [at("MAT", 5, 47), at("MAT", 5, 48), at("MAT", 6, 1), at("MAT", 6, 2)])

        // A run into a titled chapter reads through its title.
        let psalms = try build(Reference(book: book("PSA"), spans: [span(point(22, 6), point(23, 1))]))
        #expect(locations(psalms) == [at("PSA", 22, 6), at("PSA", 23, 0), at("PSA", 23, 1)])

        // Whole chapters across a chapter end: the first title, all verses, through the last.
        let chapters = try build(Reference(book: book("PSA"), spans: [span(point(22, nil), point(23, nil))]))
        #expect(locations(chapters) == (0...6).map { at("PSA", 22, $0) } + (0...6).map { at("PSA", 23, $0) })
    }

    @Test func severalSpansKeepTheirOrder() throws {
        let passage = try build(Reference(book: book("JHN"), spans: [
            span(point(3, 20), point(3, 21)),
            span(point(3, 16), point(3, 16)),
        ]))
        #expect(locations(passage) == [at("JHN", 3, 20), at("JHN", 3, 21), at("JHN", 3, 16)])
    }

    @Test func aVerseListedTwiceGivesOneUnit() throws {
        let passage = try build(Reference(book: book("JHN"), spans: [
            span(point(3, 16), point(3, 19)),
            span(point(3, 18), point(3, 20)),
        ]))
        #expect(locations(passage) == [at("JHN", 3, 16), at("JHN", 3, 18), at("JHN", 3, 19), at("JHN", 3, 20)])
    }

    @Test func twoTranslationsPairByLocation() throws {
        let passage = try build(.verses(book("PRO"), 9, 1, 2), from: [first, second])
        #expect(passage.translations == [first.info, second.info])
        #expect(passage.bookNames == ["Притчи", "Proverbs"])
        #expect(passage.verseCounts == [first.verseCounts(in: book("PRO")), second.verseCounts(in: book("PRO"))])
        #expect(passage.units.map(\.verses) == [1, 2].map { verse in
            [[VerseUnit.Verse(location: at("PRO", 9, verse), text: "П 9:\(verse)")],
             [VerseUnit.Verse(location: at("PRO", 9, verse), text: "P 9:\(verse)")]]
        })
    }

    @Test func secondTranslationMissingAVerseLeavesItsSideEmpty() throws {
        let passage = try build(.verses(book("JHN"), 3, 16, 18), from: [first, second])
        // 17 is a gap in the typed-in translation: no unit. 18 is missing only in the second.
        #expect(locations(passage, 0) == [at("JHN", 3, 16), at("JHN", 3, 18)])
        #expect(passage.units[1].verses[1] == [])
        #expect(passage.units[1].id == VerseUnitID(translationID: "one", location: at("JHN", 3, 18)))

        // The unit's ID comes from the first translation that has a verse in it.
        let swapped = try build(.verses(book("JHN"), 3, 16, 18), from: [second, first])
        #expect(swapped.units.map(\.id) == [
            VerseUnitID(translationID: "two", location: at("JHN", 3, 16)),
            VerseUnitID(translationID: "one", location: at("JHN", 3, 18)),
        ])
    }

    @Test func secondTranslationMissingTheBook() {
        #expect(throws: PassageError.bookMissing(book("MAT"), translation: "two")) {
            try build(.verses(book("MAT"), 5, 1), from: [first, second])
        }
    }

    @Test func differentNumberingIsRefusedForNow() {
        let other = TranslationData(info: info("kjv", numbering: Numbering(scheme: "eng", corrections: [])), books: second.books)
        #expect(throws: PassageError.numberingDiffers("one", "kjv")) {
            try build(.verses(book("PRO"), 9, 1), from: [first, other])
        }
        // The same scheme with other corrections differs too.
        let corrected = TranslationData(
            info: info("fix", numbering: Numbering(scheme: "rsc", corrections: [.init(from: "PRO 4:28", to: nil)])),
            books: second.books)
        #expect(throws: PassageError.numberingDiffers("one", "fix")) {
            try build(.verses(book("PRO"), 9, 1), from: [first, corrected])
        }
    }

    @Test func backwardsSpanIsAnError() {
        #expect(throws: PassageError.backwardsSpan) {
            try build(Reference(book: book("PRO"), spans: [span(point(9, 6), point(9, 1))]))
        }
        #expect(throws: PassageError.backwardsSpan) {
            try build(Reference(book: book("PRO"), spans: [span(point(9, 1), point(8, 5))]))
        }
        #expect(throws: PassageError.backwardsSpan) {
            try build(Reference(book: book("PRO"), spans: [span(point(9, nil), point(8, nil))]))
        }
    }

    @Test func noUnitForAVerseNoSourceHas() throws {
        // Typed in the first translation, shown only in the second, which lacks John 3:18.
        let passage = try PassageBuilder.passage(for: .verses(book("JHN"), 3, 16, 18), typedIn: first, from: [second])
        #expect(passage.units.map(\.id) == [VerseUnitID(translationID: "two", location: at("JHN", 3, 16))])
    }

    @Test func noSourceHasAnyVerseOfTheReference() {
        #expect(throws: PassageError.noSuchVerse(book: "Иоанна", chapter: 3, verse: 18)) {
            try PassageBuilder.passage(for: .verses(book("JHN"), 3, 18), typedIn: first, from: [second])
        }
    }

    @Test func noSources() {
        #expect(throws: PassageError.noTranslation) {
            try build(.verses(book("PRO"), 9, 1), from: [])
        }
    }
}
