import CoreGraphics
import Foundation
import SlidesCore
import TestSupport
import Testing

// Made-up notices only: no publisher's real wording.

private func source(_ id: String, short: String, attribution: String?) -> TranslationData {
    TranslationData(
        info: TranslationInfo(id: id, name: id, shortName: short, language: "ru",
                              numbering: Numbering(scheme: "rsc", corrections: []), attribution: attribution),
        books: [.init(code: "JHN", name: "John", chapters: [[nil, "made up"]])])
}

private func box(_ name: String) -> Box {
    Box(id: "id-" + name, name: name, frame: CGRect(x: 0, y: 0, width: 100, height: 100),
        style: BoxStyle(fontName: "Fake", fontSize: 10))
}

private let theme = Theme(layouts: [
    Layout(id: "regular", name: "BibleVerses Regular", size: CGSize(width: 1920, height: 1080),
           boxes: ["bibleVerse", "Reference"].map(box)),
    Layout(id: "double", name: "BibleVerses Double Lang", size: CGSize(width: 1920, height: 1080),
           boxes: ["bibleVerse_main", "reference_main", "bibleVerse_de", "reference_de"].map(box)),
])

/// Verse boxes of 2 lines of 20 characters; reference boxes hold anything.
private let measurer = FakeMeasurer(charactersPerLine: 20, linesPerBox: 2, perBoxName: [
    "Reference": (100, 1), "reference_main": (100, 1), "reference_de": (100, 1),
])

private func resources(_ sources: [TranslationData]) -> Job.Resources {
    Job.Resources(sources: sources, theme: theme, measurer: measurer)
}

private func text(_ slide: DeckSlide, _ box: String) -> String {
    slide.boxes["id-" + box]?.text.segments.map(\.text).joined(separator: " ") ?? "<none>"
}

struct AttributionGroupTests {
    @Test func isNilWhenNoSourceHasANotice() throws {
        let plain = source("a", short: "AA", attribution: nil)

        #expect(try resources([plain]).attributionGroup() == nil)
        #expect(try resources([plain, source("b", short: "BB", attribution: nil)]).attributionGroup() == nil)
    }

    @Test func oneLanguageHasItsNoticeInTheVerseBoxAndNothingElse() throws {
        let group = try #require(try resources([source("a", short: "AA", attribution: "Made-up notice")]).attributionGroup())

        #expect(group.name == "© AA")
        #expect(group.color == RGBAColor(red: 128 / 255, green: 128 / 255, blue: 128 / 255, alpha: 1))
        #expect(group.entryID == nil)
        #expect(group.layoutID == "regular")
        #expect(group.slides.count == 1)
        let slide = group.slides[0]
        #expect(slide.label == "©")
        #expect(text(slide, "bibleVerse") == "Made-up notice")
        #expect(slide.boxes["id-bibleVerse"]?.text.segments.allSatisfy { $0.verseNumber == nil } == true)
        #expect(slide.boxes["id-Reference"]?.text == .empty)
        #expect(slide.issues.isEmpty)
    }

    @Test func lineBreaksOfTheNoticeBecomeSpaces() throws {
        let group = try #require(try resources([source("a", short: "AA", attribution: "Made up\nby\r\nno one")]).attributionGroup())

        #expect(text(group.slides[0], "bibleVerse") == "Made up by no one")
    }

    @Test func twoLanguagesWithTheNoticeOnTheFirstSide() throws {
        let group = try #require(try resources([source("a", short: "AA", attribution: "First notice"),
                                                source("b", short: "BB", attribution: nil)]).attributionGroup())

        #expect(group.name == "© AA")
        #expect(group.layoutID == "double")
        #expect(group.slides.count == 1)
        #expect(text(group.slides[0], "bibleVerse_main") == "First notice")
        #expect(text(group.slides[0], "bibleVerse_de") == "")
        #expect(group.slides[0].issues.isEmpty)
    }

    @Test func twoLanguagesWithTheNoticeOnTheSecondSide() throws {
        let group = try #require(try resources([source("a", short: "AA", attribution: nil),
                                                source("b", short: "BB", attribution: "Second notice")]).attributionGroup())

        #expect(group.name == "© BB")
        #expect(text(group.slides[0], "bibleVerse_main") == "")
        #expect(text(group.slides[0], "bibleVerse_de") == "Second notice")
        #expect(group.slides[0].issues.isEmpty)
    }

    @Test func twoNoticesNameBothTranslationsInLanguageOrder() throws {
        let group = try #require(try resources([source("a", short: "AA", attribution: "First notice"),
                                                source("b", short: "BB", attribution: "Second notice")]).attributionGroup())

        #expect(group.name == "© AA, BB")
        #expect(text(group.slides[0], "bibleVerse_main") == "First notice")
        #expect(text(group.slides[0], "bibleVerse_de") == "Second notice")
        for reference in ["reference_main", "reference_de"] {
            #expect(group.slides[0].boxes["id-" + reference]?.text == .empty)
        }
    }

    @Test func aNoticeLongerThanItsBoxRunsOnOverMoreSlides() throws {
        let notice = "one two three four five six seven eight nine ten eleven twelve thirteen fourteen"
        let group = try #require(try resources([source("a", short: "AA", attribution: notice)]).attributionGroup())

        #expect(group.slides.count > 1)
        #expect(group.slides.allSatisfy { !$0.issues.contains { $0.kind == .overflow } })
        let words = group.slides.flatMap { text($0, "bibleVerse").split(separator: " ") }
        #expect(words.joined(separator: " ") == notice)
        #expect(group.slides.allSatisfy { $0.boxes["id-Reference"]?.text == .empty })
    }

    @Test func aLongNoticeAndAShortOneRunOnTogether() throws {
        let long = "one two three four five six seven eight nine ten eleven twelve thirteen fourteen"
        let group = try #require(try resources([source("a", short: "AA", attribution: long),
                                                source("b", short: "BB", attribution: "Short")]).attributionGroup())

        #expect(group.slides.count > 1)
        #expect(group.slides.allSatisfy { !$0.issues.contains { $0.kind == .overflow } })
        #expect(group.slides.map { text($0, "bibleVerse_de") }.filter { $0 == "Short" }.count == 1)
    }

    @Test func throwsWhatThePlansBuildWouldThrow() {
        let noBoxes = Theme(layouts: [Layout(id: "regular", name: "BibleVerses Regular",
                                             size: CGSize(width: 1920, height: 1080), boxes: [])])
        let resources = Job.Resources(sources: [source("a", short: "AA", attribution: "Notice")], theme: noBoxes, measurer: measurer)

        #expect(throws: (any Error).self) { try resources.attributionGroup() }
    }
}
