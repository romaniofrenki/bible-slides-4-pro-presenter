import BibleSlidesUI
import CoreGraphics
import SlidesCore
import Testing

/// The marks on a slide, derived from its issues and fits: each names its box. Made-up words only.
struct SlideMarksTests {
    private static let size = CGSize(width: 1000, height: 500)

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
        #expect(SlideMarks(slide: slide, layout: Self.layout(Self.box("verse")), slots: Self.oneLanguage).marks.isEmpty)
    }

    @Test func overflowCountsTheLinesBelowATopAlignedBox() throws {
        // Lines of 100 in a box of 300: lines 4 and 5 don't show.
        let slide = Self.slide(["verse": DeckBox(text: BoxText(plain: "lorem"), fit: Self.fit(lines: 5, height: 500))],
                               [(.overflow, "verse")])
        let marks = SlideMarks(slide: slide, layout: Self.layout(Self.box("verse")), slots: Self.oneLanguage)

        let mark = try #require(marks.marks.first)
        #expect(marks.marks.count == 1)
        #expect(mark.kind == .overflow(hiddenLines: 2))
        #expect(mark.issue == .overflow)
        #expect(mark.boxID == "verse")
        #expect(mark.label == "Verse box: overflow, 2 lines hidden")
        #expect(mark.badge == nil)
    }

    @Test func overflowCountsWithinTheMargins() throws {
        // 300 less margins of 50 and 50 leaves 200: two lines of 100 show, one doesn't.
        let box = Self.box("verse", margins: BoxStyle.Margins(top: 50, left: 0, bottom: 50, right: 0))
        let slide = Self.slide(["verse": DeckBox(text: BoxText(plain: "lorem"), fit: Self.fit(lines: 3, height: 300))],
                               [(.overflow, "verse")])
        let mark = try #require(SlideMarks(slide: slide, layout: Self.layout(box), slots: Self.oneLanguage).marks.first)
        #expect(mark.kind == .overflow(hiddenLines: 1))
        #expect(mark.label == "Verse box: overflow, 1 line hidden")
    }

    @Test func aCenteredBoxThatOverflowsHidesLinesAtBothEnds() throws {
        // 500 of text centered in 300: the first and the last line of 100 stick out.
        let box = Self.box("verse", vertical: .middle)
        let slide = Self.slide(["verse": DeckBox(text: BoxText(plain: "lorem"), fit: Self.fit(lines: 5, height: 500))],
                               [(.overflow, "verse")])
        let mark = try #require(SlideMarks(slide: slide, layout: Self.layout(box), slots: Self.oneLanguage).marks.first)
        #expect(mark.kind == .overflow(hiddenLines: 2))
    }

    @Test func anOverflowWithoutAFitHidesAtLeastOneLine() throws {
        let slide = Self.slide(["verse": DeckBox(text: BoxText(plain: "lorem"))], [(.overflow, "verse")])
        let mark = try #require(SlideMarks(slide: slide, layout: Self.layout(Self.box("verse")), slots: Self.oneLanguage).marks.first)
        #expect(mark.kind == .overflow(hiddenLines: 1))
    }

    @Test func tightIsACautionNamingItsBox() throws {
        let slide = Self.slide(["reference": DeckBox(text: BoxText(plain: "lorem"), fit: Self.fit(lines: 1, height: 90, fits: true, tight: true))],
                               [(.tight, "reference")])
        let mark = try #require(SlideMarks(slide: slide, layout: Self.layout(Self.box("reference")), slots: Self.oneLanguage).marks.first)
        #expect(mark.kind == .tight)
        #expect(mark.label == "Reference box: tight fit")
        #expect(mark.badge == nil)
    }

    @Test func aSplitPartSaysWhichPartItIs() throws {
        let text = BoxText([BoxText.Segment(text: "lorem ipsum", part: BoxText.Segment.Part(index: 2, count: 3)),
                            BoxText.Segment(text: "dolor", verseNumber: 2)])
        let slide = Self.slide(["verse": DeckBox(text: text)], [(.split, "verse")])
        let mark = try #require(SlideMarks(slide: slide, layout: Self.layout(Self.box("verse")), slots: Self.oneLanguage).marks.first)
        #expect(mark.kind == .split(BoxText.Segment.Part(index: 2, count: 3)))
        #expect(mark.badge == "2/3")
        #expect(mark.label == "Verse box: part 2 of 3")
    }

    @Test func aMissingCounterpartMarksTheEmptyLanguage() throws {
        let slide = Self.slide([
            "verse": DeckBox(text: BoxText(plain: "lorem")),
            "verse2": DeckBox(text: BoxText([BoxText.Segment(text: "")])),
        ], [(.noCounterpart, "verse2")])
        let layout = Self.layout(Self.box("verse"), Self.box("verse2", y: 300, height: 200))
        let mark = try #require(SlideMarks(slide: slide, layout: layout, slots: Self.twoLanguages).marks.first)
        #expect(mark.kind == .noCounterpart)
        #expect(mark.boxID == "verse2")
        #expect(mark.label == "Language 2 verse box: no counterpart")
        #expect(mark.frame == CGRect(x: 0.1, y: 0.6, width: 0.8, height: 0.4))
    }

    // MARK: - Naming and placing the box

    @Test func twoLanguagesNameEachBoxByItsLanguage() {
        let slide = Self.slide([
            "verse": DeckBox(text: BoxText(plain: "lorem"), fit: Self.fit(lines: 4, height: 400)),
            "reference2": DeckBox(text: BoxText(plain: "lorem"), fit: Self.fit(lines: 1, height: 90, fits: true, tight: true)),
        ], [(.overflow, "verse"), (.tight, "reference2")])
        let layout = Self.layout(Self.box("verse"), Self.box("reference2", y: 300, height: 100))
        #expect(SlideMarks(slide: slide, layout: layout, slots: Self.twoLanguages).marks.map(\.label) == [
            "Language 1 verse box: overflow, 1 line hidden",
            "Language 2 reference box: tight fit",
        ])
    }

    @Test func aBoxWithoutASlotIsNamedByTheLayout() throws {
        let slide = Self.slide(["other": DeckBox(text: BoxText(plain: "lorem"), fit: Self.fit(lines: 1, height: 90, fits: true, tight: true))],
                               [(.tight, "other")])
        let mark = try #require(SlideMarks(slide: slide, layout: Self.layout(Self.box("other")), slots: [:]).marks.first)
        #expect(mark.label == "otherName box: tight fit")
    }

    @Test func aMarkSitsOnItsBoxsFrameAsAFractionOfTheSlide() throws {
        let slide = Self.slide(["verse": DeckBox(text: BoxText(plain: "lorem"), fit: Self.fit(lines: 1, height: 90, fits: true, tight: true))],
                               [(.tight, "verse")])
        let mark = try #require(SlideMarks(slide: slide, layout: Self.layout(Self.box("verse", y: 50, height: 250)),
                                           slots: Self.oneLanguage).marks.first)
        #expect(mark.frame == CGRect(x: 0.1, y: 0.1, width: 0.8, height: 0.5))
    }

    @Test func aMovedBoxIsMarkedWhereItWasMoved() throws {
        let moved = CGRect(x: 100, y: 100, width: 800, height: 300)
        let slide = Self.slide(["reference": DeckBox(text: BoxText(plain: "lorem"), frame: moved,
                                                     fit: Self.fit(lines: 1, height: 90, fits: true, tight: true))],
                               [(.tight, "reference")])
        let mark = try #require(SlideMarks(slide: slide, layout: Self.layout(Self.box("reference", y: 200)),
                                           slots: Self.oneLanguage).marks.first)
        #expect(mark.frame == CGRect(x: 0.1, y: 0.2, width: 0.8, height: 0.6))
    }

    @Test func marksFollowTheIssuesOrderAndOneBoxMayHaveSeveral() {
        let text = BoxText([BoxText.Segment(text: "lorem", part: BoxText.Segment.Part(index: 1, count: 2))])
        let slide = Self.slide([
            "verse": DeckBox(text: text, fit: Self.fit(lines: 4, height: 400)),
            "verse2": DeckBox(text: BoxText([BoxText.Segment(text: "")])),
        ], [(.overflow, "verse"), (.split, "verse"), (.noCounterpart, "verse2")])
        let layout = Self.layout(Self.box("verse"), Self.box("verse2", y: 300, height: 200))
        let marks = SlideMarks(slide: slide, layout: layout, slots: Self.twoLanguages)
        #expect(marks.marks.map(\.issue) == [.overflow, .split, .noCounterpart])
        #expect(marks.kinds == [.overflow, .split, .noCounterpart])
    }
}
