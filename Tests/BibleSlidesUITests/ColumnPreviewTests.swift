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

    /// A slide that overflows and lacks a counterpart: the overflow is said, and it warns.
    @Test func anOverflowWinsOverAMissingCounterpart() async throws {
        try harness.importTranslation(Self.translation("full", verses: ["aaaaaa", "bbbbbb", "cccccc", "dddddd"]))
        try harness.importTranslation(Self.translation("gap", verses: ["aaaaaa", "bbbbbb", "cccccc", nil]))
        let model = await harness.model()
        model.setTranslations(["full", "gap"], typedIn: nil)
        await model.read("Ин 1:2-4")
        let units = model.groups[0].slides.flatMap(\.unitIDs)
        model.setOverrides(Dictionary(uniqueKeysWithValues: units[1...2].map { ($0, .joinPrevious) }),
                           for: model.entries[0].id)
        await model.settled()
        let slide = try #require(model.preview.groups[0].slides.first { $0.marks.kinds.contains(.noCounterpart) })
        #expect(slide.marks.kinds.isSuperset(of: [.overflow, .noCounterpart]))
        model.preview.select(slide.id)
        let preview = try #require(model.columnPreview)
        #expect(preview.fitText.contains("overflow"))
        #expect(!preview.fitText.contains("no counterpart"))
        #expect(preview.fitWarns)
    }

    /// A part of a verse cut by the box fits: the column says so, without a warning.
    @Test func aCutVersesPartFitsOnTheSlide() async throws {
        try harness.importTranslation(Self.translation("long", verses: ["aaa bbb ccc ddd eee fff ggg hhh", "short"]))
        let model = await harness.model()
        model.setTranslations(["long"], typedIn: nil)
        await model.read("Ин 1:1-2")
        let slide = try #require(model.preview.groups[0].slides.first { $0.marks.kinds == [.split] })
        model.preview.select(slide.id)
        let preview = try #require(model.columnPreview)
        #expect(preview.fitText == "Fits on the slide")
        #expect(!preview.fitWarns)
    }

    /// What VoiceOver says after the slide's label: its place, its group and its fit.
    @Test func theSpokenValueIsThePlaceTheGroupAndTheFit() async throws {
        let model = await model()
        model.preview.select(model.preview.groups[0].slides[1].id)
        let preview = try #require(model.columnPreview)
        #expect(preview.spokenValue == "Slide 2 of 2, Иоанна 3:16-18, Fits on the slide")
    }

    /// John 1 of the given verses (`nil`: the verse is missing), Synodal numbering.
    private static func translation(_ id: String, verses: [String?]) -> TranslationData {
        TranslationData(
            info: TranslationInfo(id: id, name: id, shortName: id, language: "ru",
                                  numbering: Numbering(scheme: "rsc", corrections: [])),
            books: [.init(code: "JHN", name: "Иоанна", chapters: [[nil] + verses])])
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
