import SlidesCore
import Testing

/// The verse units of a run of planned slides in order, for the planner tests' order checks.
/// A unit cut into parts (SPL-5) counts once over its consecutive part slides: a unit may repeat
/// from one slide to the next only when both slides carry `split` and hold a part of it. Any
/// other repeat stays in the list, so comparing it with the passage's units fails.
func unitsInOrder(_ slides: [DeckSlide]) -> [VerseUnitID] {
    func holdsAPart(of unit: VerseUnitID, _ slide: DeckSlide) -> Bool {
        slide.issues.contains { $0.kind == .split }
            && slide.boxes.values.contains { $0.text.segments.contains { $0.unitID == unit && $0.part != nil } }
    }
    var ids: [VerseUnitID] = []
    for (index, slide) in slides.enumerated() {
        var units = slide.unitIDs
        if index > 0, let first = units.first, first == slides[index - 1].unitIDs.last,
           holdsAPart(of: first, slides[index - 1]), holdsAPart(of: first, slide) {
            units.removeFirst()
        }
        ids += units
    }
    return ids
}

/// The order check itself, on slides made by hand (made-up words).
@Suite("Unit order check")
struct UnitOrderTests {
    private let a = VerseUnitID(translationID: "t", book: 20, chapter: 9, verse: 1)
    private let b = VerseUnitID(translationID: "t", book: 20, chapter: 9, verse: 2)

    private func slide(_ segments: [BoxText.Segment], split: Bool = false) -> DeckSlide {
        DeckSlide(label: "x", boxes: ["v1": DeckBox(text: BoxText(segments))],
                  issues: split ? [SlideIssue(kind: .split, boxID: "v1")] : [])
    }

    private func part(_ index: Int, of unit: VerseUnitID) -> BoxText.Segment {
        BoxText.Segment(text: "aa", unitID: unit, part: .init(index: index, count: 2))
    }

    @Test func acceptsACutUnitOnConsecutivePartSlides() {
        let slides = [slide([part(1, of: a)], split: true),
                      slide([part(2, of: a), BoxText.Segment(text: "bb", verseNumber: 2, unitID: b)], split: true)]
        #expect(unitsInOrder(slides) == [a, b])
    }

    @Test func acceptsAHeadAtASlidesEndAndItsRestOnTheNext() {
        // The fill mode (SPL-8): slide 1 ends with unit b's head, slide 2 begins with its rest.
        let whole = BoxText.Segment(text: "aa", verseNumber: 1, unitID: a)
        let slides = [slide([whole, part(1, of: b)], split: true), slide([part(2, of: b)], split: true)]
        #expect(unitsInOrder(slides) == [a, b])
        // A whole unit at the end of slide 1 isn't a head: its part on slide 2 is a repeat.
        let wholeB = BoxText.Segment(text: "bb", verseNumber: 2, unitID: b)
        #expect(unitsInOrder([slide([whole, wholeB], split: true), slide([part(2, of: b)], split: true)]) == [a, b, b])
    }

    @Test func rejectsAnOrdinaryVerseOnTwoSlidesInARow() {
        let whole = BoxText.Segment(text: "aa", verseNumber: 1, unitID: a)
        #expect(unitsInOrder([slide([whole]), slide([whole])]) == [a, a])
        // `split` on both slides isn't enough: the repeated unit must be the cut one.
        #expect(unitsInOrder([slide([whole], split: true), slide([whole], split: true)]) == [a, a])
    }
}
