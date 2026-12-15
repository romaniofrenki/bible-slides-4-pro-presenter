@testable import BibleSlidesUI
import Foundation
import SlidesCore
import Testing

/// The slide grid's items and the status bar's parts (E13), without any view. Made-up
/// translations; references and book names only.
@MainActor
struct SlideGridTests {
    let harness: Harness

    init() throws {
        harness = try Harness()
    }

    private func model(_ list: String) async -> AppModel {
        let model = await harness.model()
        await model.read(list)
        return model
    }

    // MARK: - The grid's items

    /// One item per entry, in list order: a group under its header (the reference as typed, then
    /// how it was read and its slide count), or, for an entry that gives no slides, a strip with
    /// its typed text and why.
    @Test func theItemsAreTheEntriesInListOrderAGroupOrAStrip() async {
        let model = await model("Ин 3:16-18\nНечто 1:1\nИн 3:17")
        let items = model.gridItems
        #expect(items.map(\.id) == model.entries.map(\.id))
        #expect(items.map(\.text) == ["Ин 3:16-18", "Нечто 1:1", "Ин 3:17"])
        #expect(items.map(\.detail) == ["Иоанна 3:16-18 · 2 slides", "No book called \"Нечто\"", "Иоанна 3:17 · 1 slide"])
        #expect(items[0].group == model.preview.group(items[0].id))
        #expect(items[1].group == nil)
        #expect(items[2].group != nil)
        // Words beside the strip's amber: what it means.
        #expect(items.map(\.trailingText) == [nil, "No slides", nil])
    }

    /// The slides are numbered across the deck, from 1: an entry with no slides takes no number.
    @Test func theRunningNumbersGoOnPastAStrip() async {
        let model = await model("Ин 3:16-18\nНечто 1:1\nИн 3:17")
        #expect(model.gridItems.map { $0.group?.slides.map(\.number) } == [[1, 2], nil, [3]])
    }

    /// Typed as it is read: the header says only the slide count.
    @Test func theHeaderLeavesTheReadingOutWhenItIsTheTypedText() async {
        let model = await model("Иоанна 3:16")
        #expect(model.gridItems.map(\.detail) == ["1 slide"])
    }

    /// While nothing is planned the grid has no items (the pane says why instead).
    @Test func nothingPlannedGivesNoItems() async {
        let model = await harness.model(themeFile: harness.folder.appendingPathComponent("missing/Theme"))
        await model.read("Ин 3:16")
        #expect(model.gridItems.isEmpty)
    }

    // MARK: - The status bar

    /// The theme's name, the preset in use for the list's number of languages, and the counts.
    @Test func theStatusBarSaysTheThemeThePresetAndTheCounts() async {
        let model = await model("Ин 3:16-18\nНечто 1:1\nИн 3:17")
        #expect(model.statusParts == ["Basic theme", "BibleVerses Regular", "2 groups, 3 slides"])
    }

    @Test func theStatusBarCountsOneGroupAndOneSlide() async {
        let model = await model("Ин 3:16")
        #expect(model.statusParts.last == "1 group, 1 slide")
    }

    /// Two languages: the preset for two.
    @Test func theStatusBarNamesThePresetForTwoLanguages() async {
        let model = await model("Ин 3:16")
        model.setTranslations(["one", "two"], typedIn: nil)
        await model.settled()
        #expect(model.statusParts.dropLast() == ["Basic theme", "BibleVerses Double Lang"])
    }

    /// While nothing is planned there is nothing to count: the counts are left out.
    @Test func theStatusBarLeavesTheCountsOutWhileNothingIsPlanned() async {
        let model = await harness.model(themeFile: harness.folder.appendingPathComponent("missing/Theme"))
        #expect(model.statusParts == ["missing", "BibleVerses Regular"])
    }

    /// Where the bar is too narrow for all its parts, the lines to try, widest first: the preset
    /// goes first, then the theme; the counts stay.
    @Test func theStatusBarsShorterLinesLeaveOutThePresetThenTheTheme() async {
        let model = await model("Ин 3:16")
        #expect(model.statusLines == [["Basic theme", "BibleVerses Regular", "1 group, 1 slide"],
                                      ["Basic theme", "1 group, 1 slide"],
                                      ["1 group, 1 slide"]])
    }

    /// Without counts the theme stays to the last.
    @Test func withoutCountsTheStatusBarsShorterLineKeepsTheTheme() async {
        let model = await harness.model(themeFile: harness.folder.appendingPathComponent("missing/Theme"))
        #expect(model.statusLines == [["missing", "BibleVerses Regular"], ["missing"]])
    }
}
