@testable import BibleSlidesUI
import CoreGraphics
import Foundation
import ProPresenterFixtures
import SlidesCore
import Testing

/// The preview's state on its own, over decks built by hand: groups, marks and their counts, the
/// thumbnails' size, the slide selection and where to scroll. Made-up words only.
@MainActor
struct PreviewModelTests {
    private let settings = MemorySettings()
    private let entries = (0..<3).map { _ in UUID() }

    private func model() -> PreviewModel {
        PreviewModel(preferences: Preferences(store: settings), renderer: PreviewFixtures.renderer)
    }

    private static let verse = BasicThemeFixture.regularVerseID
    private static let reference = BasicThemeFixture.regularReferenceID
    private static let slots: [Box.ID: Slot] = [
        verse: Slot(role: .verse, language: .first), reference: Slot(role: .reference, language: .first),
    ]

    private static func slide(_ label: String, _ issues: [SlideIssue.Kind] = []) -> DeckSlide {
        let part = issues.contains(.split) ? BoxText.Segment.Part(index: 1, count: 2) : nil
        // An overflowing verse holds enough words to overflow when it is laid out.
        let words = issues.contains(.overflow) ? PreviewFixtures.lorem(5).segments[0].text : "lorem"
        return DeckSlide(label: label, boxes: [
            verse: DeckBox(text: BoxText([BoxText.Segment(text: words, part: part)]),
                           fit: Fit(height: 1000, lines: 10, fits: !issues.contains(.overflow), tight: issues.contains(.tight))),
            reference: DeckBox(text: BoxText(plain: label)),
        ], issues: issues.map { SlideIssue(kind: $0, boxID: verse) })
    }

    /// Groups of 2, 1 and 3 slides; the first slide of the first group overflows and is a part,
    /// the third group's slides are tight, tight and fine.
    private func deck() -> Deck {
        let layout = BasicThemeFixture.regularLayoutID
        return Deck(name: "Deck", groups: [
            DeckGroup(name: "Lorem 1:1-2", color: red, layoutID: layout,
                      slides: [Self.slide("A1", [.overflow, .split]), Self.slide("A2", [.split])], entryID: entries[0]),
            DeckGroup(name: "Lorem 2:1", color: nil, layoutID: layout, slides: [Self.slide("B1")], entryID: entries[1]),
            DeckGroup(name: "Lorem 3:1-3", color: green, layoutID: layout,
                      slides: [Self.slide("C1", [.tight]), Self.slide("C2", [.tight]), Self.slide("C3")], entryID: entries[2]),
        ])
    }

    private func shown() -> PreviewModel {
        let model = model()
        model.show(deck(), theme: PreviewFixtures.theme, slots: Self.slots)
        return model
    }

    private func id(_ group: Int, _ slide: Int) -> PreviewSlide.ID {
        PreviewSlide.ID(entry: entries[group], index: slide)
    }

    // MARK: - Groups

    @Test func groupsFollowTheDeckWithTheirEntryNameColorCountAndSlides() {
        let model = shown()
        #expect(model.groups.map(\.id) == entries)
        #expect(model.groups.map(\.name) == ["Lorem 1:1-2", "Lorem 2:1", "Lorem 3:1-3"])
        #expect(model.groups.map(\.color) == [red, nil, green])
        #expect(model.groups.map(\.slideCount) == ["2 slides", "1 slide", "3 slides"])
        #expect(model.groups.map { $0.slides.map(\.label) } == [["A1", "A2"], ["B1"], ["C1", "C2", "C3"]])
        #expect(model.groups[2].slides.map(\.id) == [id(2, 0), id(2, 1), id(2, 2)])
        #expect(model.groups[0].slides[0].slide == deck().groups[0].slides[0])
        #expect(model.groups[0].slides[0].layout.id == BasicThemeFixture.regularLayoutID)
        #expect(model.groups[0].slides[0].aspectRatio == 1920.0 / 1080.0)
    }

    @Test func slidesAreNumberedAcrossTheDeckAndSpokenByNumberAndLabel() {
        let model = shown()
        #expect(model.groups.map { $0.slides.map(\.number) } == [[1, 2], [3], [4, 5, 6]])
        #expect(model.groups[2].slides[1].spokenLabel == "Slide 5, C2")
    }

    @Test func aSlideSaysWhereItIsInItsGroup() {
        let model = shown()
        #expect(model.position(of: id(2, 1)) == "Slide 2 of 3")
        #expect(model.position(of: id(1, 0)) == "Slide 1 of 1")
        #expect(model.position(of: PreviewSlide.ID(entry: UUID(), index: 0)) == nil)
    }

    @Test func aGroupIsFoundByItsEntry() {
        let model = shown()
        #expect(model.group(entries[1])?.name == "Lorem 2:1")
        #expect(model.group(UUID()) == nil)
    }

    @Test func eachGroupNamesItsColorAsTheWellOffersIt() {
        var deck = deck()
        deck.groups[1].color = Palette.standard.colors[5]
        let model = model()
        // The first entry chose red, the second the palette's teal; the third has none of its own.
        model.show(deck, theme: PreviewFixtures.theme, slots: Self.slots,
                   ownColors: [entries[0]: red, entries[1]: Palette.standard.colors[5]])
        #expect(model.groups.map(\.colorName) == ["Custom", "Teal", "Automatic"])
        model.show(deck, theme: PreviewFixtures.theme, slots: Self.slots)
        #expect(model.groups.map(\.colorName) == ["Automatic", "Automatic", "Automatic"])
    }

    @Test func theColorChoicesAreThePalettesEightByName() {
        #expect(PreviewModel.colorChoices.map(\.name) == ["Red", "Blue", "Green", "Purple", "Orange", "Teal", "Magenta", "Olive"])
        #expect(PreviewModel.colorChoices.map(\.color) == Palette.standard.colors)
    }

    @Test func theLargeSlideFillsTheRoomAtItsProportions() {
        let slide = shown().groups[0].slides[0]
        #expect(slide.size(fitting: CGSize(width: 1600, height: 450)) == CGSize(width: 800, height: 450))
        #expect(slide.size(fitting: CGSize(width: 320, height: 900)) == CGSize(width: 320, height: 180))
        #expect(slide.size(fitting: CGSize(width: -5, height: 100)) == .zero)
    }

    @Test func eachSlideCarriesItsMarks() {
        let model = shown()
        let first = model.groups[0].slides[0]
        #expect(first.marks == SlideMarks(slide: deck().groups[0].slides[0], layout: first.layout, slots: Self.slots,
                                          renderer: PreviewFixtures.renderer))
        let hidden = PreviewFixtures.renderer.drawing(of: first.slide, layout: first.layout, size: CGSize(width: 192, height: 108))
            .boxes.first { $0.box.id == Self.verse }?.hiddenLines.count ?? 0
        #expect(hidden > 0)
        #expect(first.marks.marks.map(\.label) == ["Verse box: overflow, \(hidden) lines hidden", "Verse box: part 1 of 2"])
    }

    @Test func marksAreCountedBySlidesPerKindForEachGroupAndEntry() {
        let model = shown()
        #expect(model.groups[0].markCounts[.overflow] == 1)
        #expect(model.groups[0].markCounts[.split] == 2)
        #expect(model.groups[0].markCounts[.tight] == 0)
        #expect(model.groups[0].markCounts.total == 3)
        #expect(model.groups[0].markCounts.shown.map(\.kind) == [.overflow, .split])
        #expect(model.groups[0].markCounts.shown.map(\.count) == [1, 2])
        #expect(model.groups[0].markCounts.shown.map(\.label) == ["1 slide overflows", "2 slides hold a part of a verse"])
        #expect(model.groups[2].markCounts.shown.map(\.label) == ["2 slides are a tight fit"])
        #expect(model.groups[1].markCounts.total == 0)
        #expect(model.groups[1].markCounts.shown.isEmpty)
        #expect(model.groups[2].markCounts[.tight] == 2)

        #expect(model.markCounts(for: entries[0]) == model.groups[0].markCounts)
        #expect(model.markCounts(for: entries[2])[.tight] == 2)
        #expect(model.markCounts(for: UUID()).total == 0)
    }

    @Test func eachKindIsCountedInWords() {
        var counts = MarkCounts()
        let kinds: [SlideIssue.Kind] = [.overflow, .tight, .split, .noCounterpart]
        let marks = SlideMarks(slide: DeckSlide(label: "", boxes: [:], issues: []),
                               layout: PreviewFixtures.theme.layouts[0], slots: [:], renderer: PreviewFixtures.renderer)
        #expect(marks.marks.isEmpty)
        for (index, kind) in kinds.enumerated() {
            for _ in 0...index { counts.add(kind) }
        }
        #expect(counts.shown.map(\.label) == [
            "1 slide overflows", "2 slides are a tight fit", "3 slides hold a part of a verse",
            "4 slides have a verse without a counterpart",
        ])
        var one = MarkCounts()
        for kind in kinds { one.add(kind) }
        #expect(one.shown.map(\.label) == [
            "1 slide overflows", "1 slide is a tight fit", "1 slide holds a part of a verse",
            "1 slide has a verse without a counterpart",
        ])
        #expect(one.label == "1 slide overflows, 1 slide is a tight fit, 1 slide holds a part of a verse, "
            + "1 slide has a verse without a counterpart")
        #expect(MarkCounts().label == nil)
    }

    @Test func twoMarksOfAKindOnOneSlideCountOnce() {
        var deck = deck()
        deck.groups[1].slides[0].issues = [SlideIssue(kind: .tight, boxID: Self.verse),
                                           SlideIssue(kind: .tight, boxID: Self.reference)]
        let model = model()
        model.show(deck, theme: PreviewFixtures.theme, slots: Self.slots)
        #expect(model.groups[1].markCounts[.tight] == 1)
        #expect(model.groups[1].slides[0].marks.marks.count == 2)
    }

    @Test func nothingToShowGivesNoGroups() {
        let model = shown()
        model.show(nil)
        #expect(model.groups.isEmpty)
        #expect(model.markCounts(for: entries[0]).total == 0)
    }

    // MARK: - Thumbnail size

    @Test func thumbnailsStartAtTheDefaultWidth() {
        #expect(model().thumbnailWidth == PreviewModel.defaultThumbnailWidth)
        #expect(PreviewModel.thumbnailWidths.contains(PreviewModel.defaultThumbnailWidth))
    }

    @Test func theThumbnailWidthIsBoundedAndRemembered() {
        let model = model()
        model.setThumbnailWidth(10_000)
        #expect(model.thumbnailWidth == PreviewModel.thumbnailWidths.upperBound)
        model.setThumbnailWidth(1)
        #expect(model.thumbnailWidth == PreviewModel.thumbnailWidths.lowerBound)
        model.setThumbnailWidth(260)
        #expect(model.thumbnailWidth == 260)
        #expect(settings.values["thumbnailWidth"] as? Double == 260)
        #expect(self.model().thumbnailWidth == 260)
    }

    @Test func aStoredWidthOutOfBoundsOrOfTheWrongTypeIsMadeRight() {
        settings.set("wide", forKey: "thumbnailWidth")
        #expect(model().thumbnailWidth == PreviewModel.defaultThumbnailWidth)
        settings.set(5_000.0, forKey: "thumbnailWidth")
        #expect(model().thumbnailWidth == PreviewModel.thumbnailWidths.upperBound)
    }

    @Test func largerAndSmallerStepWithinTheBounds() {
        let model = shown()
        let width = model.thumbnailWidth
        model.enlargeThumbnails()
        #expect(model.thumbnailWidth == width + PreviewModel.thumbnailStep)
        model.shrinkThumbnails()
        #expect(model.thumbnailWidth == width)

        model.setThumbnailWidth(PreviewModel.thumbnailWidths.upperBound - 1)
        #expect(model.canEnlargeThumbnails)
        model.enlargeThumbnails()
        #expect(model.thumbnailWidth == PreviewModel.thumbnailWidths.upperBound)
        #expect(!model.canEnlargeThumbnails)
        model.setThumbnailWidth(PreviewModel.thumbnailWidths.lowerBound)
        #expect(!model.canShrinkThumbnails)
        model.shrinkThumbnails()
        #expect(model.thumbnailWidth == PreviewModel.thumbnailWidths.lowerBound)
    }

    @Test func theSizeItemsAreOnOnlyWhileTheGridShowsSlides() {
        let empty = model()
        #expect(!empty.canEnlargeThumbnails && !empty.canShrinkThumbnails)
        let model = shown()
        #expect(model.canEnlargeThumbnails && model.canShrinkThumbnails)
        model.toggleLargeSlide()
        #expect(!model.canEnlargeThumbnails && !model.canShrinkThumbnails)
    }

    @Test func aThumbnailIsNeverWiderThanThePaneLessItsEdges() {
        let model = shown()
        model.setThumbnailWidth(300)
        #expect(model.thumbnailWidth(inPane: 1000) == 300)
        #expect(model.thumbnailWidth(inPane: 300) == 260)
        // However narrow the pane, a thumbnail keeps a width.
        #expect(model.thumbnailWidth(inPane: 20) == 1)
    }

    // MARK: - Walking the slides

    @Test func nextAndPreviousWalkAcrossGroupEnds() {
        let model = shown()
        model.select(id(0, 1))
        model.selectNextSlide()
        #expect(model.selectedSlide == id(1, 0))
        model.selectNextSlide()
        #expect(model.selectedSlide == id(2, 0))
        model.selectPreviousSlide()
        model.selectPreviousSlide()
        #expect(model.selectedSlide == id(0, 1))
    }

    @Test func theWalkStopsAtTheEnds() {
        let model = shown()
        model.select(id(2, 2))
        model.selectNextSlide()
        #expect(model.selectedSlide == id(2, 2))
        model.select(id(0, 0))
        model.selectPreviousSlide()
        #expect(model.selectedSlide == id(0, 0))
    }

    @Test func withoutASelectionNextTakesTheFirstAndPreviousTheLast() {
        let model = shown()
        model.selectNextSlide()
        #expect(model.selectedSlide == id(0, 0))
        let other = shown()
        other.selectPreviousSlide()
        #expect(other.selectedSlide == id(2, 2))
    }

    // MARK: - Walking by rows (↑ ↓ in the grid)

    @Test func aRowHoldsAsManyThumbnailsAsFitBetweenTheEdges() {
        let model = shown()
        model.setThumbnailWidth(200)
        // 20 pt edges, 20 pt between thumbnails.
        #expect(model.columns(inPane: 1000) == 4)
        #expect(model.columns(inPane: 460) == 2)
        #expect(model.columns(inPane: 440) == 1)
        // A pane narrower than a thumbnail still holds one.
        #expect(model.columns(inPane: 100) == 1)
    }

    @Test func downAndUpMoveByARowInTheSameColumn() {
        // Two to a row: A1 A2 / B1 / C1 C2 / C3.
        let model = shown()
        model.select(id(2, 0))
        model.selectSlide(rowsDown: 1, columns: 2)
        #expect(model.selectedSlide == id(2, 2))
        model.selectSlide(rowsDown: -1, columns: 2)
        #expect(model.selectedSlide == id(2, 0))
    }

    @Test func downFromALongerRowEndsOnTheLastSlideOfAShorterOne() {
        let model = shown()
        model.select(id(2, 1))
        model.selectSlide(rowsDown: 1, columns: 2)
        #expect(model.selectedSlide == id(2, 2))
    }

    @Test func downAndUpCrossGroupsKeepingTheColumnWhereThereIsOne() {
        let model = shown()
        model.select(id(0, 1))
        model.selectSlide(rowsDown: 1, columns: 2)
        // The next group's first row has one slide: the column gives way.
        #expect(model.selectedSlide == id(1, 0))
        model.selectSlide(rowsDown: 1, columns: 2)
        #expect(model.selectedSlide == id(2, 0))
        model.select(id(2, 1))
        model.selectSlide(rowsDown: -1, columns: 2)
        #expect(model.selectedSlide == id(1, 0))
        model.selectSlide(rowsDown: -1, columns: 2)
        #expect(model.selectedSlide == id(0, 0))
    }

    @Test func upIntoAGroupLandsOnTheColumnOfItsLastRow() {
        let model = shown()
        // Three to a row: C1 C2 C3 is one row; up from C2 goes into B, whose only slide is column 0.
        model.select(id(2, 1))
        model.selectSlide(rowsDown: -1, columns: 3)
        #expect(model.selectedSlide == id(1, 0))
        // Down from B1 to C1: the next group's first row, column 0.
        model.select(id(1, 0))
        model.selectSlide(rowsDown: 1, columns: 3)
        #expect(model.selectedSlide == id(2, 0))
    }

    @Test func rowsStopAtTheDecksEnds() {
        let model = shown()
        model.select(id(2, 2))
        model.selectSlide(rowsDown: 1, columns: 2)
        #expect(model.selectedSlide == id(2, 2))
        model.select(id(0, 1))
        model.selectSlide(rowsDown: -1, columns: 2)
        #expect(model.selectedSlide == id(0, 1))
    }

    @Test func withoutASelectionDownTakesTheFirstAndUpTheLast() {
        let model = shown()
        model.selectSlide(rowsDown: 1, columns: 2)
        #expect(model.selectedSlide == id(0, 0))
        let other = shown()
        other.selectSlide(rowsDown: -1, columns: 2)
        #expect(other.selectedSlide == id(2, 2))
    }

    @Test func aWalkScrollsToTheSlide() {
        let model = shown()
        model.select(id(0, 1))
        #expect(model.scrollTarget == nil)
        model.selectNextSlide()
        #expect(model.scrollTarget == .slide(id(1, 0)))
        model.scrolled()
        #expect(model.scrollTarget == nil)
    }

    @Test func withNoSlidesNothingHappens() {
        let model = model()
        model.selectNextSlide()
        model.selectPreviousSlide()
        model.toggleLargeSlide()
        model.entrySelected(UUID())
        #expect(model.selectedSlide == nil)
        #expect(model.largeSlide == nil)
        #expect(model.scrollTarget == nil)
    }

    // MARK: - The large slide

    @Test func spaceShowsTheSelectedSlideLargeAndTheArrowsMoveOn() {
        let model = shown()
        model.select(id(0, 1))
        model.toggleLargeSlide()
        #expect(model.largeSlide?.id == id(0, 1))
        model.selectNextSlide()
        #expect(model.largeSlide?.id == id(1, 0))
        model.toggleLargeSlide()
        #expect(model.largeSlide == nil)
        #expect(model.selectedSlide == id(1, 0))
    }

    @Test func spaceWithoutASelectionShowsTheFirstSlide() {
        let model = shown()
        model.toggleLargeSlide()
        #expect(model.largeSlide?.id == id(0, 0))
        #expect(model.selectedSlide == id(0, 0))
    }

    @Test func escapeClosesTheLargeSlideAndTheGridScrollsToIt() {
        let model = shown()
        model.select(id(2, 1))
        model.toggleLargeSlide()
        model.closeLargeSlide()
        #expect(model.largeSlide == nil)
        #expect(model.scrollTarget == .slide(id(2, 1)))
        model.scrolled()
        model.closeLargeSlide()
        #expect(model.largeSlide == nil)
        #expect(model.scrollTarget == nil)
    }

    @Test func aSlideIsShownLargeAtOnce() {
        let model = shown()
        var selected: [ListEntry.ID?] = []
        model.selectEntry = { selected.append($0) }
        model.showLarge(id(1, 0))
        #expect(model.largeSlide?.id == id(1, 0))
        #expect(selected == [entries[1]])
        model.showLarge(PreviewSlide.ID(entry: UUID(), index: 0))
        #expect(model.largeSlide?.id == id(1, 0))
    }

    @Test func theMenuItemNamesWhatItDoesAndIsOffWithoutSlides() {
        #expect(!model().canToggleLargeSlide)
        #expect(model().largeSlideMenuTitle == "Show Slide Large")
        let model = shown()
        #expect(model.canToggleLargeSlide)
        model.toggleLargeSlide()
        #expect(model.largeSlideMenuTitle == "Show All Slides")
    }

    @Test func thePaneTakingTheFocusSelectsTheFirstSlideWhenNoneIs() {
        let model = shown()
        var selected: [ListEntry.ID?] = []
        model.selectEntry = { selected.append($0) }
        model.focused()
        #expect(model.selectedSlide == id(0, 0))
        #expect(selected == [entries[0]])
        model.select(id(2, 1))
        model.focused()
        #expect(model.selectedSlide == id(2, 1))
        let empty = self.model()
        empty.focused()
        #expect(empty.selectedSlide == nil)
    }

    // MARK: - Slides and entries

    @Test func selectingASlideSelectsItsEntry() {
        let model = shown()
        var selected: [ListEntry.ID?] = []
        model.selectEntry = { selected.append($0) }
        model.select(id(2, 1))
        #expect(model.selectedSlide == id(2, 1))
        #expect(selected == [entries[2]])
        #expect(model.scrollTarget == nil)
    }

    @Test func selectingAnEntrySelectsItsFirstSlideAndScrollsToItsGroup() {
        let model = shown()
        model.entrySelected(entries[2])
        #expect(model.selectedSlide == id(2, 0))
        #expect(model.scrollTarget == .group(entries[2]))
    }

    @Test func selectingTheEntryOfTheSelectedSlideKeepsItAndDoesntScroll() {
        let model = shown()
        model.select(id(2, 1))
        model.entrySelected(entries[2])
        #expect(model.selectedSlide == id(2, 1))
        #expect(model.scrollTarget == nil)
    }

    @Test func anEntryWithoutSlidesSelectsNoSlide() {
        let model = shown()
        model.select(id(0, 0))
        model.toggleLargeSlide()
        let unplanned = UUID()
        model.entrySelected(unplanned)
        #expect(model.selectedSlide == nil)
        #expect(model.largeSlide == nil)
        #expect(model.scrollTarget == nil)
        model.entrySelected(nil)
        #expect(model.selectedSlide == nil)
    }

    @Test func aNewPlanKeepsTheSelectedSlideOrTheNearestOfItsEntry() {
        let model = shown()
        model.select(id(2, 2))
        model.show(deck(), theme: PreviewFixtures.theme, slots: Self.slots)
        #expect(model.selectedSlide == id(2, 2))

        var shorter = deck()
        shorter.groups[2].slides.removeLast(2)
        model.show(shorter, theme: PreviewFixtures.theme, slots: Self.slots)
        #expect(model.selectedSlide == id(2, 0))

        shorter.groups.remove(at: 2)
        model.toggleLargeSlide()
        model.show(shorter, theme: PreviewFixtures.theme, slots: Self.slots)
        #expect(model.selectedSlide == nil)
        #expect(model.largeSlide == nil)
    }

    @Test func aNewPlanSelectsTheFirstSlideOfASelectedEntryThatHadNone() {
        let model = model()
        model.entrySelected(entries[1])
        #expect(model.selectedSlide == nil)
        model.show(deck(), theme: PreviewFixtures.theme, slots: Self.slots)
        #expect(model.selectedSlide == id(1, 0))
        #expect(model.scrollTarget == .group(entries[1]))
    }

    @Test func aNewPlanThatKeepsTheSelectedSlideDoesntScroll() {
        let model = shown()
        model.select(id(2, 1))
        model.show(deck(), theme: PreviewFixtures.theme, slots: Self.slots)
        #expect(model.scrollTarget == nil)
    }

    // MARK: - Pictures

    @Test func aPictureAskedForByATaskSinceCancelledIsNone() async {
        let model = shown()
        let slide = model.groups[0].slides[0]
        let task = Task { await model.picture(of: slide, width: 191, scale: 2) }
        task.cancel()
        #expect(await task.value == nil)
    }

    @Test func aSlidesPictureIsDrawnAtTheGivenSize() async throws {
        let model = shown()
        let slide = model.groups[0].slides[0]
        let image = try #require(await model.picture(of: slide, width: 192, scale: 2))
        #expect(image.width == 384)
        #expect(image.height == 216)
    }
}
