import Testing
import SlidesCore

/// Loaded once for the suite: each file is a few megabytes.
private let synodal = Result { try BundledTranslations.load("russyn") }
private let kjv = Result { try BundledTranslations.load("kjv") }

private func book(_ code: String) -> Book { Book(code: code)! }
private func at(_ code: String, _ chapter: Int, _ verse: Int) -> VerseLocation {
    VerseLocation(book: book(code), chapter: chapter, verse: verse)
}

/// The one reference `text` reads as.
private func reference(_ text: String, names: BookNames = .standard) throws -> Reference {
    let entries = ReferenceParser(names: names).parse(text)
    guard entries.count == 1, case .reference(let reference) = entries[0].outcome else {
        throw ReadFailure(text: text, entries: entries)
    }
    return reference
}

private struct ReadFailure: Error { var text: String; var entries: [ParsedEntry] }

/// The passage of `text`, typed in the Synodal.
private func build(_ text: String, from sources: [TranslationData]? = nil) throws -> Passage {
    let typedIn = try synodal.get()
    return try PassageBuilder.passage(for: reference(text), typedIn: typedIn, from: sources ?? [typedIn])
}

/// The typed-in verses of a passage, one per unit.
private func typedIn(_ passage: Passage) -> [VerseLocation] {
    passage.units.map { VerseLocation(book: Book(number: $0.id.book)!, chapter: $0.id.chapter, verse: $0.id.verse) }
}

/// One side's verses, in order.
private func side(_ passage: Passage, _ index: Int) -> [VerseLocation] {
    passage.units.flatMap { $0.verses[index].map(\.location) }
}

/// The passages of the new forms (IN-3) against the bundled Synodal: verse counts and numbers
/// only, never verse text.
struct PassageFormsTests {
    /// Each form: the number of units, the first and last typed-in verse, and the reference text.
    @Test(arguments: [
        ("Пс 22", 7, at("PSA", 22, 0), at("PSA", 22, 6), "Псалом 22:1-6"),
        ("Пс 22-23", 18, at("PSA", 22, 0), at("PSA", 23, 10), "Псалом 22:1-23:10"),
        ("Пс 22,23", 18, at("PSA", 22, 0), at("PSA", 23, 10), "Псалом 22:1-23:10"),
        ("Пс 22,23:1", 8, at("PSA", 22, 0), at("PSA", 23, 1), "Псалом 22:1-23:1"),
        ("Ин 3:16-4:2", 23, at("JHN", 3, 16), at("JHN", 4, 2), "Иоанна 3:16-4:2"),
        ("Ин 3:16,18,20-22", 5, at("JHN", 3, 16), at("JHN", 3, 22), "Иоанна 3:16,18,20-22"),
        ("Мф 5:3,5:5-6:2,6:4", 48, at("MAT", 5, 3), at("MAT", 6, 4), "Матфея 5:3,5:5-6:2,6:4"),
        ("Ин 3:16-18,4:1-5:2,7", 60, at("JHN", 3, 16), at("JHN", 5, 7), "Иоанна 3:16-18,4:1-5:2,5:7"),
        ("Иуд 3", 1, at("JUD", 1, 3), at("JUD", 1, 3), "Иуды 1:3"),
        ("Иуд 1", 1, at("JUD", 1, 1), at("JUD", 1, 1), "Иуды 1:1"),
        ("Иуд 3-5", 3, at("JUD", 1, 3), at("JUD", 1, 5), "Иуды 1:3-5"),
        ("Иуд 3,5", 2, at("JUD", 1, 3), at("JUD", 1, 5), "Иуды 1:3,5"),
        ("Иуд 1:3", 1, at("JUD", 1, 3), at("JUD", 1, 3), "Иуды 1:3"),
        ("2 Ин 5", 1, at("2JN", 1, 5), at("2JN", 1, 5), "2 Иоанна 1:5"),
    ])
    func eachFormGivesItsVerses(text: String, count: Int, first: VerseLocation, last: VerseLocation, written: String) throws {
        let passage = try build(text)
        #expect(passage.units.count == count)
        #expect(typedIn(passage).first == first)
        #expect(typedIn(passage).last == last)
        #expect(passage.referenceText(translation: 0) == written)
    }

    /// The reference text of each built passage reads back as the same numbered verses.
    @Test(arguments: ["Пс 22", "Пс 22-23", "Пс 22,23", "Пс 22,23:1", "Ин 3:16-4:2", "Ин 3:16,18,20-22",
                      "Мф 5:3,5:5-6:2,6:4", "Ин 3:16-18,4:1-5:2,7", "Иуд 3", "Иуд 3-5", "Иуд 3,5", "2 Ин 5"])
    func theReferenceTextReadsBack(text: String) throws {
        let source = try synodal.get()
        let passage = try build(text)
        let written = passage.referenceText(translation: 0)
        let again = try PassageBuilder.passage(for: reference(written, names: BookNames.standard.adding(source)),
                                               typedIn: source, from: [source])
        #expect(typedIn(again).filter { $0.verse != 0 } == typedIn(passage).filter { $0.verse != 0 }, "\(written)")
    }

    @Test func theVersesAreInTheOrderWritten() throws {
        let list = try build("Ин 3:20-22,16")
        #expect(typedIn(list) == [at("JHN", 3, 20), at("JHN", 3, 21), at("JHN", 3, 22), at("JHN", 3, 16)])
        let back = try build("Мф 6:1-2,5:48")
        #expect(typedIn(back) == [at("MAT", 6, 1), at("MAT", 6, 2), at("MAT", 5, 48)])
        let psalms = try build("Пс 23,22")
        #expect(typedIn(psalms) == (0...10).map { at("PSA", 23, $0) } + (0...6).map { at("PSA", 22, $0) })
    }

    /// Review focus 5: a verse named twice appears once, in its first place.
    @Test func aVerseNamedTwiceAppearsOnceInItsFirstPlace() throws {
        #expect(typedIn(try build("Ин 3:16,16")) == [at("JHN", 3, 16)])
        #expect(typedIn(try build("Ин 3:18-20,16-19")) ==
            [at("JHN", 3, 18), at("JHN", 3, 19), at("JHN", 3, 20), at("JHN", 3, 16), at("JHN", 3, 17)])
        #expect(typedIn(try build("Пс 22,22:3")) == (0...6).map { at("PSA", 22, $0) })
        #expect(try build("Мф 5:47-6:2,5:48-6:1").units.count == 4)
    }

    /// A whole chapter starts at its title where it has one; a run of whole chapters takes every title.
    @Test func aWholeChapterStartsAtItsTitle() throws {
        #expect(typedIn(try build("Пс 22")).first == at("PSA", 22, 0))
        #expect(typedIn(try build("Пс 1")).first == at("PSA", 1, 1))
        let two = typedIn(try build("Пс 22-23"))
        #expect(two.filter { $0.verse == 0 } == [at("PSA", 22, 0), at("PSA", 23, 0)])
        // A range that names its first verse leaves the title out, and reads through the next one.
        let across = typedIn(try build("Пс 22:6-23:1"))
        #expect(across == [at("PSA", 22, 6), at("PSA", 23, 0), at("PSA", 23, 1)])
    }

    /// Review focus 5: what only the translation can tell.
    @Test func whatOnlyTheTranslationCanTell() throws {
        #expect(throws: PassageError.noSuchChapter(book: "Иоанна", chapter: 22)) { try build("Ин 20-22") }
        #expect(throws: PassageError.noSuchChapter(book: "Псалом", chapter: 151)) { try build("Пс 150,151") }
        #expect(throws: PassageError.noSuchChapter(book: "Иоанна", chapter: 22)) { try build("Ин 21:25-22:1") }
        #expect(throws: PassageError.noSuchVerse(book: "Иоанна", chapter: 4, verse: 99)) { try build("Ин 3:16-4:99") }
        #expect(throws: PassageError.noSuchVerse(book: "Иуды", chapter: 1, verse: 26)) { try build("Иуд 26") }
        #expect(throws: PassageError.noSuchVerse(book: "Иоанна", chapter: 3, verse: 99)) { try build("Ин 3:16,99") }
        // A span's chapters are checked before its verses.
        #expect(throws: PassageError.noSuchChapter(book: "Иоанна", chapter: 22)) { try build("Ин 3:99-22:1") }
        // A chapter that ends before a span's named start: the parser can't see it.
        let source = try synodal.get()
        let span = Reference.Span(start: .init(chapter: 4, verse: 1), end: .init(chapter: 3, verse: nil))
        #expect(throws: PassageError.backwardsSpan) {
            try PassageBuilder.passage(for: Reference(book: book("JHN"), spans: [span]), typedIn: source, from: [source])
        }
    }

    // MARK: - Two languages

    /// `Пс 22` typed in the Synodal's numbering is the KJV's Psalm 23, title to title.
    @Test func aWholePsalmInTwoNumberings() throws {
        let passage = try build("Пс 22", from: [synodal.get(), kjv.get()])
        #expect(side(passage, 0) == (0...6).map { at("PSA", 22, $0) })
        #expect(side(passage, 1) == (0...6).map { at("PSA", 23, $0) })
        #expect(passage.numbersDiffer)
        #expect(passage.referenceText(translation: 0) == "Псалом 22:1-6")
        #expect(passage.referenceText(translation: 1) == "Psalm 23:1-6")
    }

    @Test(arguments: [
        ("Пс 22-23", "Псалом 22:1-23:10", "Psalm 23:1-24:10"),
        ("Ин 3:16-4:2", "Иоанна 3:16-4:2", "John 3:16-4:2"),
        ("Мф 5:3,5:5-6:2,6:4", "Матфея 5:3,5:5-6:2,6:4", "Matthew 5:3,5:5-6:2,6:4"),
        ("Иуд 3,5", "Иуды 1:3,5", "Jude 1:3,5"),
    ])
    func theNewFormsInTwoLanguages(text: String, russian: String, english: String) throws {
        let passage = try build(text, from: [synodal.get(), kjv.get()])
        #expect(passage.referenceText(translation: 0) == russian)
        #expect(passage.referenceText(translation: 1) == english)
        #expect(passage.units.allSatisfy { !$0.verses[1].isEmpty })
    }
}
