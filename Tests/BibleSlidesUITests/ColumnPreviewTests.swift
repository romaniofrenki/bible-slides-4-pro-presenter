@testable import BibleSlidesUI
import Foundation
import SlidesCore
import Testing

/// The right column's preview (E13): the selected slide large, with the words around it, without
/// any view. Made-up translations; references and book names only.
@MainActor
struct ColumnPreviewTests {
    let harness: Harness

    init() throws {
        harness = try Harness()
    }

    /// `Ин 3:16-18` gives 2 slides and `Ин 4:1` 1 (the fake measurer: two verses a slide).
    private func model(_ list: String = "Ин 3:16-18\nИн 4:1", measurer: any Measurer = fakeMeasurer) async -> AppModel {
        let model = await harness.model(measurer: measurer)
        await model.read(list)
        return model
    }

    // MARK: - A selected slide

    /// The slide and its group's color (for its label bar), the layout's size, its place in its
    /// group, the group's name, and that it fits.
    @Test func theSelectedSlideComesWithItsSizePlaceGroupAndFit() async throws {
        let model = await model()
        let slide = model.preview.groups[0].slides[1]
        model.preview.select(slide.id)
        let preview = try #require(model.columnPreview)
        #expect(preview.slide == slide)
        #expect(preview.color == model.preview.groups[0].color)
        #expect(preview.sizeText == "1920 × 1080")
        #expect(preview.position == "Slide 2 of 2")
        #expect(preview.groupName == "Иоанна 3:16-18")
        #expect(preview.fitText == "Fits on the slide")
        #expect(!preview.fitWarns)
    }

    /// It follows the selection: another slide, another group.
    @Test func itFollowsTheSelectedSlide() async throws {
        let model = await model()
        model.preview.select(model.preview.groups[1].slides[0].id)
        let preview = try #require(model.columnPreview)
        #expect(preview.position == "Slide 1 of 1")
        #expect(preview.groupName == "Иоанна 4:1")
    }

    /// A slide that overflows: its overflow in words, as the large slide says it, and it warns.
    @Test func anOverflowIsTheFitInWordsAndWarns() async throws {
        let model = await model()
        let entry = model.entries[0].id
        let units = model.groups[0].slides.flatMap(\.unitIDs)
        model.setOverrides(Dictionary(uniqueKeysWithValues: units.dropFirst().map { ($0, .joinPrevious) }), for: entry)
        await model.settled()
        let slide = model.preview.groups[0].slides[0]
        model.preview.select(slide.id)
        let preview = try #require(model.columnPreview)
        let overflow = try #require(slide.marks.marks.first { $0.issue == .overflow })
        #expect(preview.fitText == overflow.label)
        #expect(preview.fitText.hasPrefix("Verse box: overflow"))
        #expect(preview.fitWarns)
    }

    /// A tight fit is said, but it is a mark, not an issue: it doesn't warn.
    @Test func aTightFitIsSaidWithoutAWarning() async throws {
        let model = await model(measurer: TightMeasurer())
        let slide = model.preview.groups[0].slides[0]
        model.preview.select(slide.id)
        let preview = try #require(model.columnPreview)
        #expect(preview.fitText == "Verse box: tight fit")
        #expect(!preview.fitWarns)
    }

    // MARK: - No slide

    /// With slides but none selected, the column says so.
    @Test func withNoSlideSelectedTheColumnSaysSo() async {
        let model = await model()
        model.selection = nil
        #expect(model.preview.selectedSlide == nil)
        #expect(model.columnPreview == nil)
        #expect(model.columnPreviewEmptyText == "No slide is selected.")
    }

    /// An entry that gives no slides selected: the column names it.
    @Test func anEntryWithoutSlidesSelectedIsNamed() async {
        let model = await model("Ин 3:16\nНечто 1:1")
        model.selection = model.entries[1].id
        #expect(model.columnPreview == nil)
        #expect(model.columnPreviewEmptyText == "Нечто 1:1 gives no slides.")
    }

    /// While the preview has no slides at all, the column says why as the preview does.
    @Test func withoutSlidesTheColumnSaysWhatThePreviewSays() async {
        let model = await harness.model(themeFile: harness.folder.appendingPathComponent("missing/Theme"))
        await model.read("Ин 3:16")
        #expect(model.columnPreview == nil)
        #expect(model.columnPreviewEmptyText == model.previewEmptyText)
        #expect(model.columnPreviewEmptyText != nil)
    }

    // MARK: - The column

    /// The column (the preview over the Inspector) is open at launch; the View menu's item hides it.
    @Test func theColumnIsOpenAtLaunch() async {
        let model = await harness.model()
        #expect(model.inspectorIsOpen)
        #expect(model.inspectorMenuTitle == "Hide Inspector")
    }
}
