@testable import BibleSlidesUI
import CoreGraphics
import ProPresenterFixtures
import SlidesCore
import Testing

/// Where a slide's verses are, and the places between them where a new slide can start (PRV-3):
/// read from the core's layout of each verse box, never laid out again. Hand-made slides over
/// the fixture theme, made-up words only.
@Suite("Slide verses")
struct SlideVersesTests {
    typealias Segment = BoxText.Segment

    private static let theme = PreviewFixtures.theme
    private static let measurer = PreviewFixtures.measurer
    private static let regular = theme.layout(id: BasicThemeFixture.regularLayoutID)!
    private static let double = theme.layout(id: BasicThemeFixture.doubleLayoutID)!
    private static let oneLanguage: [Box.ID: Slot] = [
        BasicThemeFixture.regularVerseID: Slot(role: .verse, language: .first),
        BasicThemeFixture.regularReferenceID: Slot(role: .reference, language: .first),
    ]
    private static let twoLanguages: [Box.ID: Slot] = [
        BasicThemeFixture.doubleVerseMainID: Slot(role: .verse, language: .first),
        BasicThemeFixture.doubleReferenceMainID: Slot(role: .reference, language: .first),
        BasicThemeFixture.doubleVerseSecondID: Slot(role: .verse, language: .second),
        BasicThemeFixture.doubleReferenceSecondID: Slot(role: .reference, language: .second),
    ]

    private static func unit(_ verse: Int) -> VerseUnitID {
        VerseUnitID(translationID: "one", book: 43, chapter: 1, verse: verse)
    }

    private static func verse(_ verse: Int, _ text: String) -> Segment {
        Segment(text: text, verseNumber: verse, unitID: unit(verse))
    }

    /// A unit with no verse in the box's language: an empty segment carrying its ID.
    private static func missing(_ verse: Int) -> Segment {
        Segment(text: "", unitID: unit(verse))
    }

    private static func verses(_ slide: DeckSlide, _ layout: Layout, _ slots: [Box.ID: Slot]) -> SlideVerses {
        SlideVerses(slide: slide, layout: layout, slots: slots, measurer: measurer)
    }

    private static func slide(_ boxes: [Box.ID: [Segment]]) -> DeckSlide {
        DeckSlide(label: "Label", boxes: boxes.mapValues { DeckBox(text: BoxText($0)) })
    }

    // MARK: - One language

    @Test func aMarkSitsWhereTheNextVerseStartsInTheCoresLayout() throws {
        let segments = [Self.verse(1, "lorem ipsum dolor sit amet"), Self.verse(2, "consectetur adipiscing elit sed"),
                        Self.verse(3, "do eiusmod tempor")]
        let slide = Self.slide([BasicThemeFixture.regularVerseID: segments])
        let verses = Self.verses(slide, Self.regular, Self.oneLanguage)

        #expect(verses.verses.map(\.unit) == [1, 2, 3].map(Self.unit))
        #expect(verses.marks.map(\.unit) == [2, 3].map(Self.unit))
        #expect(verses.marks.map(\.language) == [.first, .first])
        #expect(verses.cutByBox == false)

        // The core's own places, in the slide's fractions.
        let box = try #require(Self.regular.box(id: BasicThemeFixture.regularVerseID))
        let layout = try Self.measurer.layout(BoxText(segments), in: box)
        let size = Self.regular.size
        for (mark, place) in zip(verses.marks, layout.segmentPlaces.dropFirst()) {
            let line = layout.lines[place.line].rect
            #expect(abs(mark.frame.minX - (box.frame.minX + place.start.x) / size.width) < 1e-9)
            #expect(abs(mark.frame.minY - (box.frame.minY + line.minY) / size.height) < 1e-9)
            #expect(abs(mark.frame.height - line.height / size.height) < 1e-9)
            #expect(mark.frame.width == 0)
        }
    }

    @Test func eachVerseIsOutlinedOnItsLinesInsideItsBox() throws {
        let long = Array(repeating: "lorem ipsum dolor", count: 6).joined(separator: " ")
        let slide = Self.slide([BasicThemeFixture.regularVerseID: [Self.verse(1, "sit amet"), Self.verse(2, long),
                                                                   Self.verse(3, "consectetur")]])
        let verses = Self.verses(slide, Self.regular, Self.oneLanguage)
        let box = try #require(Self.regular.box(id: BasicThemeFixture.regularVerseID))
        let frame = CGRect(x: box.frame.minX / Self.regular.size.width, y: box.frame.minY / Self.regular.size.height,
                           width: box.frame.width / Self.regular.size.width,
                           height: box.frame.height / Self.regular.size.height).insetBy(dx: -1e-9, dy: -1e-9)

        // The long verse runs over more than one line; each verse's rects lie in the box, one a line.
        #expect(verses.verses[1].rects.count > 1)
        for verse in verses.verses {
            #expect(!verse.rects.isEmpty)
            for rect in verse.rects { #expect(frame.contains(rect), "\(rect) outside \(frame)") }
            // A verse starts where its first rect starts.
            #expect(abs(verse.start.minX - verse.rects[0].minX) < 1e-9)
        }
        // The verses don't overlap on a line.
        for (earlier, later) in zip(verses.verses, verses.verses.dropFirst()) {
            #expect(earlier.rects.last!.maxX <= later.rects.first!.minX + 1e-9 || earlier.rects.last!.minY < later.rects.first!.minY)
        }
    }

    @Test func eachVerseSaysWhereItsLineBeginsForThePinsMargin() throws {
        let slide = Self.slide([BasicThemeFixture.regularVerseID: [Self.verse(1, "sit amet"), Self.verse(2, "consectetur")]])
        let verses = Self.verses(slide, Self.regular, Self.oneLanguage)
        let box = try #require(Self.regular.box(id: BasicThemeFixture.regularVerseID))
        let layout = try Self.measurer.layout(BoxText(slide.boxes[BasicThemeFixture.regularVerseID]!.text.segments), in: box)
        let left = (box.frame.minX + layout.lines[0].rect.minX) / Self.regular.size.width

        // Both verses are on the first line: the line's left edge is the same, the second verse starts after it.
        #expect(verses.verses.map(\.lineLeft).allSatisfy { abs($0 - left) < 1e-9 })
        #expect(verses.verses[1].start.minX > left)
        #expect(abs(verses.verses[0].start.minX - left) < 1e-9)
    }

    @Test func oneVerseHasNoMark() {
        let slide = Self.slide([BasicThemeFixture.regularVerseID: [Self.verse(1, "lorem ipsum")]])
        let verses = Self.verses(slide, Self.regular, Self.oneLanguage)
        #expect(verses.verses.map(\.unit) == [Self.unit(1)])
        #expect(verses.marks.isEmpty)
    }

    // MARK: - Two languages

    @Test func aMarkSitsInTheFirstLanguageThatHasBothVerses() {
        // Language 1 lacks verse 3: the marks before 3 and before 4 come from language 2.
        let slide = Self.slide([
            BasicThemeFixture.doubleVerseMainID: [Self.verse(1, "lorem"), Self.verse(2, "ipsum"), Self.missing(3),
                                                  Self.verse(4, "dolor")],
            BasicThemeFixture.doubleVerseSecondID: [Self.verse(1, "sit"), Self.verse(2, "amet"), Self.verse(3, "elit"),
                                                    Self.verse(4, "sed")],
        ])
        let verses = Self.verses(slide, Self.double, Self.twoLanguages)

        #expect(verses.marks.map(\.unit) == [2, 3, 4].map(Self.unit))
        #expect(verses.marks.map(\.language) == [.first, .second, .second])
        // Each mark sits in its language's verse box.
        let second = Self.double.box(id: BasicThemeFixture.doubleVerseSecondID)!.frame
        #expect(verses.marks[1].frame.minY >= second.minY / Self.double.size.height - 1e-9)
    }

    @Test func aUnitWithNoVerseInLanguage1StillGetsAMarkFromLanguage2() {
        let slide = Self.slide([
            BasicThemeFixture.doubleVerseMainID: [Self.missing(1), Self.missing(2)],
            BasicThemeFixture.doubleVerseSecondID: [Self.verse(1, "sit"), Self.verse(2, "amet")],
        ])
        let verses = Self.verses(slide, Self.double, Self.twoLanguages)

        #expect(verses.marks.map(\.unit) == [Self.unit(2)])
        #expect(verses.marks.map(\.language) == [.second])
        #expect(verses.verses.map(\.unit) == [1, 2].map(Self.unit))
    }

    @Test func aVerseIsOutlinedInEveryLanguageThatHasIt() {
        let slide = Self.slide([
            BasicThemeFixture.doubleVerseMainID: [Self.verse(1, "lorem"), Self.missing(2)],
            BasicThemeFixture.doubleVerseSecondID: [Self.verse(1, "sit"), Self.verse(2, "amet")],
        ])
        let verses = Self.verses(slide, Self.double, Self.twoLanguages)
        let middle = Self.double.box(id: BasicThemeFixture.doubleVerseSecondID)!.frame.minY / Self.double.size.height

        #expect(verses.verses[0].rects.count == 2)
        #expect(verses.verses[0].rects.contains { $0.minY < middle } && verses.verses[0].rects.contains { $0.minY >= middle })
        // Verse 2 only in language 2: it starts there.
        #expect(verses.verses[1].rects.allSatisfy { $0.minY >= middle - 1e-9 })
        #expect(verses.verses[1].start.minY >= middle - 1e-9)
    }

    // MARK: - A verse cut by the box

    @Test func aPartOfACutVerseSaysSoAndHasNoMarkWithinIt() {
        let part = Segment.Part(index: 3, count: 3)
        let slide = Self.slide([BasicThemeFixture.regularVerseID: [
            Segment(text: "lorem ipsum", unitID: Self.unit(2), part: part), Self.verse(3, "dolor"),
        ]])
        let verses = Self.verses(slide, Self.regular, Self.oneLanguage)

        #expect(verses.cutByBox)
        #expect(verses.verses.map(\.unit) == [2, 3].map(Self.unit))
        // The place after the part, before the next verse, is a mark; none within the part.
        #expect(verses.marks.map(\.unit) == [Self.unit(3)])
    }

    @Test func aSlideWithARestAndAHeadKeepsTheMarksBetweenWholeVerses() {
        // The fill mode (SPL-8): the rest of verse 2, whole verses 3 and 4, the head of verse 5.
        let slide = Self.slide([BasicThemeFixture.regularVerseID: [
            Segment(text: "lorem ipsum", unitID: Self.unit(2), part: .init(index: 2, count: 2)),
            Self.verse(3, "dolor sit"), Self.verse(4, "amet elit"),
            Segment(text: "sed do eiusmod", verseNumber: 5, unitID: Self.unit(5), part: .init(index: 1, count: 2)),
        ]])
        let verses = Self.verses(slide, Self.regular, Self.oneLanguage)

        #expect(verses.cutByBox)
        #expect(verses.verses.map(\.unit) == [2, 3, 4, 5].map(Self.unit))
        // None before the rest's first word; one before each verse after it, the head's too.
        #expect(verses.marks.map(\.unit) == [3, 4, 5].map(Self.unit))
    }
}
