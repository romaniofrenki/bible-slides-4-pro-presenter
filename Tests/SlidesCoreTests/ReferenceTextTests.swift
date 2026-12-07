import Testing
import SlidesCore

private func book(_ code: String) -> Book { Book(code: code)! }
private func at(_ code: String, _ chapter: Int, _ verse: Int) -> VerseLocation {
    VerseLocation(book: book(code), chapter: chapter, verse: verse)
}
private func run(_ code: String, _ chapter: Int, _ verses: ClosedRange<Int>) -> [VerseLocation] {
    verses.map { at(code, chapter, $0) }
}

private let numbering = Numbering(scheme: "rsc", corrections: [])
private func info(_ id: String) -> TranslationInfo {
    TranslationInfo(id: id, name: id, shortName: id, language: "ru", numbering: numbering)
}

/// A unit with one side per translation; each side holds its verses' locations (texts don't matter).
private func unit(_ sides: [VerseLocation]...) -> VerseUnit {
    let owner = sides.firstIndex { !$0.isEmpty }!
    return VerseUnit(
        id: VerseUnitID(translationID: "t\(owner)", location: sides[owner][0]),
        verses: sides.map { $0.map { VerseUnit.Verse(location: $0, text: "текст") } })
}

/// A one-translation passage, one unit per location.
private func passage(_ name: String, _ locations: [VerseLocation]) -> Passage {
    Passage(reference: .verses(locations[0].book, 1, 1), translations: [info("t0")],
            bookNames: [name], units: locations.map { unit([$0]) })
}

struct ReferenceTextTests {
    @Test func oneVerse() {
        #expect(passage("Притчи", [at("PRO", 9, 1)]).referenceText(translation: 0) == "Притчи 9:1")
    }

    @Test func versesInARow() {
        #expect(passage("Притчи", run("PRO", 9, 1...6)).referenceText(translation: 0) == "Притчи 9:1-6")
    }

    @Test func withAVerseSkipped() {
        let john = passage("Иоанна", [at("JHN", 3, 16), at("JHN", 3, 18)])
        #expect(john.referenceText(translation: 0) == "Иоанна 3:16,18")
    }

    @Test func acrossAChapterEnd() {
        let matthew = passage("Матфея", [at("MAT", 5, 48)] + run("MAT", 6, 1...4))
        #expect(matthew.referenceText(translation: 0) == "Матфея 5:48-6:4")
        // A title between the chapters keeps the run whole.
        let psalms = passage("Псалом", [at("PSA", 22, 6), at("PSA", 23, 0), at("PSA", 23, 1)])
        #expect(psalms.referenceText(translation: 0) == "Псалом 22:6-23:1")
    }

    @Test func aWholeChapterShowsItsVerses() {
        #expect(passage("Псалом", run("PSA", 22, 0...6)).referenceText(translation: 0) == "Псалом 22:1-6")
    }

    @Test func aRunThatStartsWithATitleShowsItsFirstNumberedVerse() {
        let psalm = passage("Псалом", run("PSA", 22, 0...6))
        #expect(psalm.referenceText(forUnits: 0..<3, translation: 0) == "Псалом 22:1-2")
        #expect(psalm.referenceText(forUnits: 3..<7, translation: 0) == "Псалом 22:3-6")
    }

    @Test func aTitleAlone() {
        let psalm = passage("Псалом", run("PSA", 22, 0...6))
        #expect(psalm.referenceText(forUnits: 0..<1, translation: 0) == "Псалом 22")
    }

    @Test func emptyWhenTheTranslationHasNoVerseInTheRun() {
        let both = Passage(reference: .verses(book("JHN"), 3, 16, 18), translations: [info("t0"), info("t1")],
                           bookNames: ["Иоанна", "John"],
                           units: [unit([at("JHN", 3, 16)], [at("JHN", 3, 16)]), unit([at("JHN", 3, 18)], [])])
        #expect(both.referenceText(forUnits: 1..<2, translation: 1) == "")
        #expect(both.referenceText(forUnits: 1..<2, translation: 0) == "Иоанна 3:18")
        #expect(both.referenceText(forUnits: 0..<0, translation: 0) == "")
    }

    @Test func collapsesConsecutiveRunsInAList() {
        let john = passage("Иоанна", run("JHN", 3, 16...18) + [at("JHN", 3, 20)] + run("JHN", 3, 22...23))
        #expect(john.referenceText(translation: 0) == "Иоанна 3:16-18,20,22-23")
    }

    /// The form for a list that crosses chapters: runs are joined by a comma; a run that starts in
    /// the chapter named last gives only its verse, one that starts in another chapter names it.
    @Test func severalChaptersWithGaps() {
        let matthew = passage("Матфея", [at("MAT", 5, 3)] + run("MAT", 5, 5...48) + run("MAT", 6, 1...2) + [at("MAT", 6, 4)])
        #expect(matthew.referenceText(translation: 0) == "Матфея 5:3,5-6:2,4")

        let apart = passage("Матфея", [at("MAT", 5, 3), at("MAT", 7, 1), at("MAT", 7, 2)])
        #expect(apart.referenceText(translation: 0) == "Матфея 5:3,7:1-2")
    }

    @Test func aMissingVerseAtAChapterEndBreaksTheRun() {
        // The second translation lacks 5:48: its side of that unit is empty, so 5:47 and 6:1
        // are not a run in its numbers.
        let both = Passage(reference: .verses(book("MAT"), 5, 47), translations: [info("t0"), info("t1")],
                           bookNames: ["Матфея", "Matthew"],
                           units: [unit([at("MAT", 5, 47)], [at("MAT", 5, 47)]),
                                   unit([at("MAT", 5, 48)], []),
                                   unit([at("MAT", 6, 1)], [at("MAT", 6, 1)])])
        #expect(both.referenceText(translation: 0) == "Матфея 5:47-6:1")
        #expect(both.referenceText(translation: 1) == "Matthew 5:47,6:1")
    }

    @Test func secondTranslationUsesItsOwnNameAndNumbers() {
        // Pairs as the numbering mapping will make them: Synodal Psalm 22 is Psalm 23 in the other.
        let both = Passage(reference: .verses(book("PSA"), 22, 1, 2), translations: [info("t0"), info("t1")],
                           bookNames: ["Псалом", "Psalms"],
                           units: [unit([at("PSA", 22, 1)], [at("PSA", 23, 1)]),
                                   unit([at("PSA", 22, 2)], [at("PSA", 23, 2), at("PSA", 23, 3)])])
        #expect(both.referenceText(translation: 0) == "Псалом 22:1-2")
        #expect(both.referenceText(translation: 1) == "Psalms 23:1-3")
    }
}
