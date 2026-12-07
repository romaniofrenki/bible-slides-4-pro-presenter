@testable import BibleSlidesUI
import Foundation
import ProPresenterFormat
import ProPresenterSchema
import SlidesCore
import SwiftProtobuf
import Testing

/// The preview as the app's model drives it: its groups follow every plan, a slide and its entry
/// are selected together, and a group's color stays with its entry into the written file.
@MainActor
struct PreviewInTheModelTests {
    let harness: Harness

    init() throws {
        harness = try Harness()
    }

    /// `Ин 3:16-18` gives 2 slides, `Ин 4:1` 1 and `Притчи 9:1-4` 2 (the fake measurer: two verses a slide).
    private func model() async -> AppModel {
        let model = await harness.model()
        await model.read("Ин 3:16-18\nИн 4:1\nПритчи 9:1-4")
        return model
    }

    private func slide(_ model: AppModel, _ group: Int, _ index: Int) -> PreviewSlide.ID {
        model.preview.groups[group].slides[index].id
    }

    // MARK: - Groups follow the plan

    @Test func theGroupsAreTheNewestPlansInListOrder() async {
        let model = await model()
        #expect(model.preview.groups.map(\.id) == model.entries.map(\.id))
        #expect(model.preview.groups.map(\.name) == ["Иоанна 3:16-18", "Иоанна 4:1", "Притчи 9:1-4"])
        #expect(model.preview.groups.map(\.slideCount) == ["2 slides", "1 slide", "2 slides"])
        #expect(model.preview.groups.map { $0.slides.map(\.label) } == model.groups.map { $0.slides.map(\.label) })
        #expect(model.preview.groups.map(\.color) == model.groups.map(\.color))

        model.remove(model.entries[1].id)
        await model.settled()
        #expect(model.preview.groups.map(\.name) == ["Иоанна 3:16-18", "Притчи 9:1-4"])
    }

    @Test func anEntryThatGivesNoSlidesHasNoGroup() async {
        let model = await harness.model()
        await model.read("Нечто 1:1\nИн 3:16")
        #expect(model.preview.groups.map(\.id) == [model.entries[1].id])
    }

    @Test func anotherThemeFileClearsTheGroups() async {
        let model = await model()
        model.chooseThemeFile(harness.folder.appendingPathComponent("missing/Theme"))
        #expect(model.preview.groups.isEmpty)
        await model.settled()
        #expect(model.preview.groups.isEmpty)
    }

    @Test func twoLanguagesNameTheMarkedBoxesByLanguage() async throws {
        let model = await harness.model(measurer: TightMeasurer())
        model.setTranslations(["one", "two"], typedIn: nil)
        await model.read("Ин 3:16")
        let marks = try #require(model.preview.groups.first?.slides.first?.marks.marks)
        #expect(marks.map(\.label) == [
            "Language 1 verse box: tight fit", "Language 1 reference box: tight fit",
            "Language 2 verse box: tight fit", "Language 2 reference box: tight fit",
        ])
        #expect(model.preview.markCounts(for: model.entries[0].id)[.tight] == 1)
    }

    // MARK: - Selection (review focus 4)

    @Test func clickingASlideSelectsItsEntry() async {
        let model = await model()
        model.preview.select(slide(model, 2, 1))
        #expect(model.selection == model.entries[2].id)
        #expect(model.preview.selectedSlide == slide(model, 2, 1))
        #expect(model.preview.scrollTarget == nil)
    }

    @Test func selectingAnEntryScrollsToItsGroup() async {
        let model = await model()
        model.selection = model.entries[1].id
        #expect(model.preview.scrollTarget == .group(model.entries[1].id))
        #expect(model.preview.selectedSlide == slide(model, 1, 0))
        model.preview.scrolled()
        model.selection = model.entries[1].id
        #expect(model.preview.scrollTarget == nil)
    }

    @Test func theArrowsWalkAcrossGroupsAndTakeTheEntryAlong() async {
        let model = await model()
        model.preview.select(slide(model, 0, 1))
        model.preview.selectNextSlide()
        #expect(model.preview.selectedSlide == slide(model, 1, 0))
        #expect(model.selection == model.entries[1].id)
        #expect(model.preview.scrollTarget == .slide(slide(model, 1, 0)))
        model.preview.selectNextSlide()
        #expect(model.selection == model.entries[2].id)
        model.preview.selectPreviousSlide()
        model.preview.selectPreviousSlide()
        #expect(model.preview.selectedSlide == slide(model, 0, 1))
        #expect(model.selection == model.entries[0].id)
    }

    @Test func spaceShowsTheSelectedSlideLarge() async {
        let model = await model()
        model.selection = model.entries[2].id
        model.preview.toggleLargeSlide()
        #expect(model.preview.largeSlide?.id == slide(model, 2, 0))
        model.preview.selectNextSlide()
        #expect(model.preview.largeSlide?.id == slide(model, 2, 1))
    }

    @Test func removingTheSelectedEntryDropsTheSlideSelection() async {
        let model = await model()
        model.preview.select(slide(model, 1, 0))
        model.remove(model.entries[1].id)
        await model.settled()
        #expect(model.selection == nil)
        #expect(model.preview.selectedSlide == nil)
    }

    @Test func withNoSlidesNothingCrashes() async {
        let model = await harness.model()
        model.preview.selectNextSlide()
        model.preview.selectPreviousSlide()
        model.preview.toggleLargeSlide()
        model.selection = UUID()
        #expect(model.preview.selectedSlide == nil)
        #expect(model.preview.largeSlide == nil)
        await model.read("Нечто 1:1")
        model.preview.selectNextSlide()
        #expect(model.preview.selectedSlide == nil)
    }

    // MARK: - Color (review focus 3)

    @Test func aGroupsColorStaysWithItsEntryIntoTheWrittenFile() async throws {
        let model = await model()
        let entry = model.entries[1].id
        model.setColor(green, for: entry)
        await model.settled()
        #expect(model.preview.groups[1].color == green)

        model.fix(entry, text: "Ин 4:2")
        await model.settled()
        #expect(model.preview.groups[1].color == green)
        model.setMode(.onePerVerse)
        await model.settled()
        #expect(model.preview.groups[1].color == green)

        model.undo()
        model.undo()
        await model.settled()
        #expect(model.preview.groups[1].color == green)
        model.undo()
        await model.settled()
        #expect(model.preview.groups[1].color == Palette.standard.color(at: 1))
        model.redo()
        model.redo()
        model.redo()
        await model.settled()
        #expect(model.preview.groups[1].name == "Иоанна 4:2")
        #expect(model.preview.groups[1].color == green)

        let output = try #require(model.output)
        let theme = try #require(model.theme)
        let written = try RVData_Presentation(serializedBytes: ProPresentationFile.data(for: output.deck, themeFile: theme))
        let color = written.cueGroups[1].group.color
        #expect([color.red, color.green, color.blue, color.alpha] == [0, 1, 0, 1])
        #expect(written.cueGroups[1].group.name == "Иоанна 4:2")
    }

    @Test func theAppDrawsWithThePlannersOwnMeasurer() throws {
        let live = AppModel.Dependencies.live()
        let measurer = try #require(live.measurer as? TextKitMeasurer)
        #expect(live.renderer.measurer.model == measurer.model)
    }

    @Test func theWellKnowsAnEntrysOwnColorFromThePalette() async {
        let model = await model()
        #expect(model.preview.groups.map(\.colorName) == ["Automatic", "Automatic", "Automatic"])
        model.setColor(PreviewModel.colorChoices[3].color, for: model.entries[1].id)
        model.setColor(red, for: model.entries[2].id)
        await model.settled()
        #expect(model.preview.groups.map(\.colorName) == ["Automatic", "Purple", "Custom"])
    }

    @Test func aForcedJoinOverflowsAndIsUndone() async throws {
        let model = await model()
        let entry = model.entries[0].id
        let units = model.groups[0].slides.flatMap(\.unitIDs)
        model.setOverrides(Dictionary(uniqueKeysWithValues: units.dropFirst().map { ($0, .joinPrevious) }), for: entry)
        await model.settled()
        #expect(model.preview.groups[0].slides.count == 1)
        #expect(model.preview.groups[0].markCounts[.overflow] == 1)
        #expect(model.preview.markCounts(for: entry)[.overflow] == 1)
        model.undo()
        await model.settled()
        #expect(model.preview.groups[0].slides.count == 2)
    }

    @Test func markCountsReachTheEntrysRow() async {
        let model = await model()
        for entry in model.entries.map(\.id) {
            #expect(model.preview.markCounts(for: entry) == model.preview.groups.first { $0.id == entry }?.markCounts)
        }
    }
}

/// The fake measurer, with every box that fits only just fitting.
private struct TightMeasurer: Measurer {
    func measure(_ text: BoxText, in box: Box) throws(StylerError) -> Fit {
        var fit = try fakeMeasurer.measure(text, in: box)
        fit.tight = fit.fits
        return fit
    }
}
