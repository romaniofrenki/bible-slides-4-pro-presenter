@testable import BibleSlidesUI
import CoreGraphics
import SlidesCore
import Testing

/// The marks on a slide, derived from its issues; an overflow's hidden lines from the core's
/// layout, as the renderer dims them. Each mark names its box. Made-up words only.
struct SlideMarksTests {
    private static let size = CGSize(width: 1000, height: 500)
    private static let renderer = PreviewFixtures.renderer

    private static func marks(_ slide: DeckSlide, _ layout: Layout, _ slots: [Box.ID: Slot]) -> SlideMarks {
        SlideMarks(slide: slide, layout: layout, slots: slots, renderer: renderer)
    }

    private static func box(_ id: Box.ID, y: Double = 0, height: Double = 300,
                            vertical: BoxStyle.VerticalAlignment = .top,
                            margins: BoxStyle.Margins = .zero) -> Box {
        Box(id: id, name: id + "Name", frame: CGRect(x: 100, y: y, width: 800, height: height),
            style: BoxStyle(fontName: "HelveticaNeue", fontSize: 50, verticalAlignment: vertical, margins: margins))
    }

    private static func layout(_ boxes: Box...) -> Layout {
        Layout(id: "layout", name: "Layout", size: size, boxes: boxes)
    }

    private static let oneLanguage: [Box.ID: Slot] = [
        "verse": Slot(role: .verse, language: .first), "reference": Slot(role: .reference, language: .first),
    ]
    private static let twoLanguages: [Box.ID: Slot] = [
        "verse": Slot(role: .verse, language: .first), "reference": Slot(role: .reference, language: .first),
        "verse2": Slot(role: .verse, language: .second), "reference2": Slot(role: .reference, language: .second),
    ]

    private static func slide(_ boxes: [Box.ID: DeckBox], _ issues: [(SlideIssue.Kind, Box.ID)]) -> DeckSlide {
        DeckSlide(label: "label", boxes: boxes, issues: issues.map { SlideIssue(kind: $0.0, boxID: $0.1) })
    }

    private static func fit(lines: Int, height: Double, fits: Bool = false, tight: Bool = false) -> Fit {
        Fit(height: height, lines: lines, fits: fits, tight: tight)
    }

    // MARK: - Each kind

    @Test func aSlideWithoutIssuesHasNoMarks() {
        let slide = Self.slide(["verse": DeckBox(text: BoxText(plain: "lorem"))], [])
        #expect(Self.marks(slide, Self.layout(Self.box("verse")), Self.oneLanguage).marks.isEmpty)
    }

    /// A verse box of the regular layout's size, its text at 90 pt.
    private static func realBox(vertical: BoxStyle.VerticalAlignment = .top, margins: BoxStyle.Margins = .zero) -> Box {
        Box(id: "verse", name: "bibleVerse", frame: CGRect(x: 46.8, y: 54.8, width: 1826.44, height: 676.33),
            style: BoxStyle(fontName: "HelveticaNeue", fontSize: 90, verticalAlignment: vertical, margins: margins,
                            defaultTabInterval: 84))
    }

    /// The slide with `text` in `box`, flagged as overflowing, and its one mark.
    private static func overflow(_ text: BoxText, in box: Box) throws -> SlideMarks.Mark {
        let layout = Layout(id: "layout", name: "Layout", size: CGSize(width: 1920, height: 1080), boxes: [box])
        let slide = Self.slide(["verse": DeckBox(text: text)], [(.overflow, "verse")])
        let marks = Self.marks(slide, layout, Self.oneLanguage)
        #expect(marks.marks.count == 1)
        return try #require(marks.marks.first)
    }

    /// The lines of the measurer's own layout that don't show whole between the box's margins:
    /// worked out here, apart from the preview's code.
    private static func linesOutside(_ text: BoxText, in box: Box) throws -> [Int] {
        let lines = try PreviewFixtures.measurer.layout(text, in: box).lines
        let top = box.style.margins.top, bottom = box.frame.height - box.style.margins.bottom
        return lines.indices.filter { lines[$0].rect.minY < top - 0.5 || lines[$0].rect.maxY > bottom + 0.5 }
    }

    @Test func overflowCountsTheLinesBelowATopAlignedBox() throws {
        let text = PreviewFixtures.lorem(5)
        let mark = try Self.overflow(text, in: Self.realBox())
        let outside = try Self.linesOutside(text, in: Self.realBox())
        #expect(outside.count >= 2)
        #expect(mark.kind == .overflow(hiddenLines: outside.count))
        #expect(mark.issue == .overflow)
        #expect(mark.boxID == "verse")
        #expect(mark.label == "Verse box: overflow, \(outside.count) lines hidden")
        #expect(mark.badge == nil)
    }

    @Test func overflowCountsWithinTheMargins() throws {
        let text = PreviewFixtures.lorem(3)
        let box = Self.realBox(margins: BoxStyle.Margins(top: 150, left: 0, bottom: 150, right: 0))
        let outside = try Self.linesOutside(text, in: box)
        #expect(outside.count > (try Self.linesOutside(text, in: Self.realBox())).count)
        #expect(try Self.overflow(text, in: box).kind == .overflow(hiddenLines: outside.count))
    }

    @Test func aCenteredBoxThatOverflowsHidesLinesAtBothEnds() throws {
        let text = PreviewFixtures.lorem(5)
        let box = Self.realBox(vertical: .middle)
        let outside = try Self.linesOutside(text, in: box)
        let count = try PreviewFixtures.measurer.layout(text, in: box).lines.count
        #expect(outside.contains(0) && outside.contains(count - 1))
        #expect(try Self.overflow(text, in: box).kind == .overflow(hiddenLines: outside.count))
    }

    @Test func linesOfUnequalHeightAreCountedAsTheyAreDrawn() throws {
        // A letter the box's font lacks is drawn in a fallback font, whose lines are taller.
        let text = BoxText(plain: (0..<9).map { $0 % 3 == 0 ? "lorem ipsum \u{1F600}" : "dolor sit" }.joined(separator: "\n"))
        let box = Self.realBox()
        let lines = try PreviewFixtures.measurer.layout(text, in: box).lines
        #expect(Set(lines.map { ($0.rect.height * 100).rounded() }).count > 1)

        let slide = Self.slide(["verse": DeckBox(text: text)], [(.overflow, "verse")])
        let layout = Layout(id: "layout", name: "Layout", size: CGSize(width: 1920, height: 1080), boxes: [box])
        let dimmed = try #require(Self.renderer.drawing(of: slide, layout: layout, size: Self.size).boxes.first).hiddenLines
        let outside = try Self.linesOutside(text, in: box)
        #expect(dimmed == outside)
        #expect(try Self.overflow(text, in: box).label == "Verse box: overflow, \(outside.count) lines hidden")
    }

    @Test func tightIsACautionNamingItsBox() throws {
        let slide = Self.slide(["reference": DeckBox(text: BoxText(plain: "lorem"), fit: Self.fit(lines: 1, height: 90, fits: true, tight: true))],
                               [(.tight, "reference")])
        let mark = try #require(Self.marks(slide, Self.layout(Self.box("reference")), Self.oneLanguage).marks.first)
        #expect(mark.kind == .tight)
        #expect(mark.label == "Reference box: tight fit")
        #expect(mark.badge == nil)
    }

    @Test func aSplitPartSaysWhichPartItIs() throws {
        let text = BoxText([BoxText.Segment(text: "lorem ipsum", part: BoxText.Segment.Part(index: 2, count: 3)),
                            BoxText.Segment(text: "dolor", verseNumber: 2)])
        let slide = Self.slide(["verse": DeckBox(text: text)], [(.split, "verse")])
        let mark = try #require(Self.marks(slide, Self.layout(Self.box("verse")), Self.oneLanguage).marks.first)
        #expect(mark.kind == .split([.init(verse: nil, part: .init(index: 2, count: 3))]))
        #expect(mark.badge == "2/3")
        #expect(mark.label == "Verse box: part 2 of 3", "a part without a unit can't name its verse")
    }

    // The fill mode (SPL-8): a slide may begin with a rest and end with a head, two different units.
    private static func unit(_ verse: Int) -> VerseUnitID {
        VerseUnitID(translationID: "one", book: 43, chapter: 1, verse: verse)
    }

    @Test func aSlideWithARestAndAHeadSaysBothPlaces() throws {
        let text = BoxText([
            BoxText.Segment(text: "lorem", verseNumber: nil, unitID: Self.unit(2), part: .init(index: 2, count: 2)),
            BoxText.Segment(text: "ipsum", verseNumber: 3, unitID: Self.unit(3)),
            BoxText.Segment(text: "dolor", verseNumber: 4, unitID: Self.unit(4), part: .init(index: 1, count: 3)),
        ])
        let slide = Self.slide(["verse": DeckBox(text: text)], [(.split, "verse")])
        let mark = try #require(Self.marks(slide, Self.layout(Self.box("verse")), Self.oneLanguage).marks.first)
        #expect(mark.kind == .split([.init(verse: 2, part: .init(index: 2, count: 2)),
                                     .init(verse: 4, part: .init(index: 1, count: 3))]))
        #expect(mark.badge == "2/2 · 1/3")
        #expect(mark.label == "Verse box: verse 2 part 2 of 2, verse 4 part 1 of 3")
    }

    @Test func aUnitOfSeveralVersesCutIntoPartsCountsOnceOnASlide() throws {
        let part = BoxText.Segment.Part(index: 2, count: 3)
        let text = BoxText([
            BoxText.Segment(text: "lorem", unitID: Self.unit(2), part: part),
            BoxText.Segment(text: "ipsum", verseNumber: 3, unitID: Self.unit(2), part: part),
        ])
        let slide = Self.slide(["verse": DeckBox(text: text)], [(.split, "verse")])
        let mark = try #require(Self.marks(slide, Self.layout(Self.box("verse")), Self.oneLanguage).marks.first)
        #expect(mark.kind == .split([.init(verse: 2, part: part)]))
        #expect(mark.badge == "2/3")
        #expect(mark.label == "Verse box: verse 2 part 2 of 3", "a unit of two verses is named by its first")
    }

    @Test func aMissingCounterpartMarksTheEmptyLanguage() throws {
        let slide = Self.slide([
            "verse": DeckBox(text: BoxText(plain: "lorem")),
            "verse2": DeckBox(text: BoxText([BoxText.Segment(text: "")])),
        ], [(.noCounterpart, "verse2")])
        let layout = Self.layout(Self.box("verse"), Self.box("verse2", y: 300, height: 200))
        let mark = try #require(Self.marks(slide, layout, Self.twoLanguages).marks.first)
        #expect(mark.kind == .noCounterpart)
        #expect(mark.boxID == "verse2")
        #expect(mark.label == "Language 2 verse box: no counterpart")
        #expect(mark.frame == CGRect(x: 0.1, y: 0.6, width: 0.8, height: 0.4))
    }

    // MARK: - Naming and placing the box

    @Test func twoLanguagesNameEachBoxByItsLanguage() {
        let slide = Self.slide([
            "verse": DeckBox(text: PreviewFixtures.lorem(5)),
            "reference2": DeckBox(text: BoxText(plain: "lorem"), fit: Self.fit(lines: 1, height: 90, fits: true, tight: true)),
        ], [(.overflow, "verse"), (.tight, "reference2")])
        let layout = Self.layout(Self.box("verse"), Self.box("reference2", y: 300, height: 100))
        let labels = Self.marks(slide, layout, Self.twoLanguages).marks.map(\.label)
        #expect(labels.first?.hasPrefix("Language 1 verse box: overflow, ") == true)
        #expect(labels.dropFirst() == [
            "Language 2 reference box: tight fit",
        ])
    }

    @Test func aBoxWithoutASlotIsNamedByTheLayout() throws {
        let slide = Self.slide(["other": DeckBox(text: BoxText(plain: "lorem"), fit: Self.fit(lines: 1, height: 90, fits: true, tight: true))],
                               [(.tight, "other")])
        let mark = try #require(Self.marks(slide, Self.layout(Self.box("other")), [:]).marks.first)
        #expect(mark.label == "otherName box: tight fit")
    }

    @Test func aMarkSitsOnItsBoxsFrameAsAFractionOfTheSlide() throws {
        let slide = Self.slide(["verse": DeckBox(text: BoxText(plain: "lorem"), fit: Self.fit(lines: 1, height: 90, fits: true, tight: true))],
                               [(.tight, "verse")])
        let mark = try #require(Self.marks(slide, Self.layout(Self.box("verse", y: 50, height: 250)),
                                           Self.oneLanguage).marks.first)
        #expect(mark.frame == CGRect(x: 0.1, y: 0.1, width: 0.8, height: 0.5))
    }

    @Test func aMovedBoxIsMarkedWhereItWasMoved() throws {
        let moved = CGRect(x: 100, y: 100, width: 800, height: 300)
        let slide = Self.slide(["reference": DeckBox(text: BoxText(plain: "lorem"), frame: moved,
                                                     fit: Self.fit(lines: 1, height: 90, fits: true, tight: true))],
                               [(.tight, "reference")])
        let mark = try #require(Self.marks(slide, Self.layout(Self.box("reference", y: 200)),
                                           Self.oneLanguage).marks.first)
        #expect(mark.frame == CGRect(x: 0.1, y: 0.2, width: 0.8, height: 0.6))
    }

    @Test func underTheSlideEachKindShowsOnceInTheCountsOrderAPartAsItsPlace() {
        let part = BoxText([BoxText.Segment(text: "lorem", part: BoxText.Segment.Part(index: 2, count: 3))])
        let slide = Self.slide([
            "verse": DeckBox(text: part),
            "verse2": DeckBox(text: part),
            "reference": DeckBox(text: BoxText(plain: "lorem")),
        ], [(.split, "verse"), (.tight, "reference"), (.noCounterpart, "verse2"), (.split, "verse2"), (.tight, "verse")])
        let layout = Self.layout(Self.box("verse"), Self.box("verse2", y: 300, height: 100), Self.box("reference", y: 400, height: 100))
        let line = Self.marks(slide, layout, Self.twoLanguages).line
        #expect(line.map(\.kind) == [.tight, .split, .noCounterpart])
        #expect(line.map(\.badge) == [nil, "2/3", nil])
        #expect(Self.marks(Self.slide([:], []), layout, Self.twoLanguages).line.isEmpty)
    }

    @Test func marksFollowTheIssuesOrderAndOneBoxMayHaveSeveral() {
        let text = BoxText([BoxText.Segment(text: "lorem", part: BoxText.Segment.Part(index: 1, count: 2))])
        let slide = Self.slide([
            "verse": DeckBox(text: text),
            "verse2": DeckBox(text: BoxText([BoxText.Segment(text: "")])),
        ], [(.overflow, "verse"), (.split, "verse"), (.noCounterpart, "verse2")])
        let layout = Self.layout(Self.box("verse"), Self.box("verse2", y: 300, height: 200))
        let marks = Self.marks(slide, layout, Self.twoLanguages)
        #expect(marks.marks.map(\.issue) == [.overflow, .split, .noCounterpart])
        #expect(marks.kinds == [.overflow, .split, .noCounterpart])
        #expect(marks.label == marks.marks.map(\.label).joined(separator: "; "))
        #expect(Self.marks(Self.slide([:], []), layout, Self.twoLanguages).label == nil)
    }
}
