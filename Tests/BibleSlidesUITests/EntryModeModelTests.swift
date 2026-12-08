@testable import BibleSlidesUI
import Foundation
import SlidesCore
import Testing

/// A splitting mode of one entry (SPL-7), through the model and without any view: setting it,
/// clearing it, undoing it, what the inspector and the row read, and the list's mode picker's
/// third choice. Made-up texts only.
@MainActor
struct EntryModeModelTests {
    let harness: Harness

    init() throws {
        harness = try Harness()
    }

    /// Two passages of six verses; the fake measurer fits three verses to a slide.
    private func model() async -> AppModel {
        let model = await harness.model()
        await model.read("Ин 1:1-6\nИн 2:1-6")
        return model
    }

    private static let joined: [[Int]] = [[1, 2, 3], [4, 5, 6]]
    private static let single: [[Int]] = [[1], [2], [3], [4], [5], [6]]

    // MARK: - Setting and clearing (Review focus 5)

    @Test func aModeSetOnOneEntryChangesOnlyThatEntrysGroup() async {
        let model = await model()
        model.setMode(.onePerVerse, for: model.entries[0].id)
        await model.settled()
        #expect(model.entries[0].mode == .onePerVerse)
        #expect(model.entries[1].mode == nil)
        #expect(model.runs == [Self.single, Self.joined])
        #expect(model.workspace.job.mode == .joinIfFits)
    }

    @Test func clearingTheModeGivesTheListsBack() async {
        let model = await model()
        model.setMode(.onePerVerse, for: model.entries[0].id)
        model.setMode(nil, for: model.entries[0].id)
        await model.settled()
        #expect(model.entries[0].mode == nil)
        #expect(model.runs == [Self.joined, Self.joined])

        // The list's mode now reaches it again; an entry with a mode of its own keeps it.
        model.setMode(.onePerVerse, for: model.entries[1].id)
        model.setMode(.onePerVerse)
        await model.settled()
        model.setMode(.joinIfFits)
        await model.settled()
        #expect(model.runs == [Self.joined, Self.single])
    }

    @Test func theSameModeAgainIsNoStep() async {
        let model = await model()
        model.setMode(nil, for: model.entries[0].id)
        #expect(!model.canUndo)
        model.setMode(.joinIfFits, for: model.entries[0].id)
        #expect(model.canUndo, "an own mode equal to the list's is still the entry's own")
        model.undo()
        #expect(!model.canUndo)
    }

    @Test func eachChangeIsOneUndoStep() async {
        let model = await model()
        model.setMode(.onePerVerse, for: model.entries[0].id)
        model.setMode(.fillSlides, for: model.entries[0].id)
        await model.settled()
        #expect(model.entries[0].mode == .fillSlides)

        model.undo()
        await model.settled()
        #expect(model.entries[0].mode == .onePerVerse)
        #expect(model.runs == [Self.single, Self.joined])
        model.undo()
        await model.settled()
        #expect(model.entries[0].mode == nil)
        #expect(!model.canUndo)
        model.redo()
        await model.settled()
        #expect(model.entries[0].mode == .onePerVerse)
    }

    @Test func theModeStaysThroughAFixOfTheEntrysText() async {
        let model = await model()
        let id = model.entries[0].id
        model.setMode(.onePerVerse, for: id)
        model.fix(id, text: "Ин 1:1-4")
        await model.settled()
        #expect(model.entries[0].mode == .onePerVerse)
        #expect(model.runs[0] == [[1], [2], [3], [4]])
    }

    @Test func theModeStaysWithTheEntryWhenTheListChangesAroundIt() async {
        let model = await model()
        let id = model.entries[1].id
        model.setMode(.onePerVerse, for: id)
        // Another entry added before it and the first one removed: its place changes, not its mode.
        model.add("Притчи 9:1-2", after: nil)
        model.remove(model.entries[0].id)
        await model.settled()
        #expect(model.entries.first { $0.id == id }?.mode == .onePerVerse)
        #expect(model.entries.map(\.mode) == [.onePerVerse, nil])
    }

    @Test func preferencesStoreTheListsModeAndNeverAnEntrys() async {
        let model = await model()
        model.setMode(.onePerVerse, for: model.entries[0].id)
        model.setMode(.fillSlides)
        await model.settled()
        let stored = harness.preferences.values
        #expect(stored["splitMode"] as? String == "fillSlides")
        #expect(!String(describing: stored).contains("onePerVerse"))
        let next = await harness.model()
        #expect(next.workspace.job.mode == .fillSlides)
        #expect(next.entries.isEmpty)
    }

    @Test func nothingChangesWhileASheetIsOpen() async {
        let model = await model()
        model.openExport()
        model.setMode(.onePerVerse, for: model.entries[0].id)
        #expect(model.entries[0].mode == nil)
        #expect(!model.canSetMode(entry: model.entries[0].id))
        model.closeExport()
        #expect(model.canSetMode(entry: model.entries[0].id))
        #expect(!model.canSetMode(entry: nil))
        #expect(!model.canSetMode(entry: UUID()))
    }

    @Test func anEntryTheListDoesNotHaveIsLeftAlone() async {
        let model = await model()
        model.setMode(.onePerVerse, for: UUID())
        #expect(!model.canUndo)
    }

    // MARK: - The selected entry (the inspector, the Entry menu)

    @Test func theInspectorsEntryIsTheSelectedOne() async {
        let model = await model()
        #expect(model.selectedEntrySettings == nil)

        model.selection = model.entries[1].id
        let settings = model.selectedEntrySettings
        #expect(settings?.id == model.entries[1].id)
        #expect(settings?.title == "Иоанна 2:1-6")
        #expect(settings?.mode == nil)
        #expect(settings?.group?.id == model.entries[1].id)

        model.setMode(.fillSlides, for: model.entries[1].id)
        await model.settled()
        #expect(model.entries[1].mode == .fillSlides)
        #expect(model.entries[0].mode == nil)
        #expect(model.selectedEntrySettings?.mode == .fillSlides)

        #expect(model.ownMode(of: model.entries[1].id) == .fillSlides)
        model.setMode(nil, for: model.entries[1].id)
        #expect(model.selectedEntrySettings?.mode == nil)
        #expect(model.ownMode(of: model.entries[1].id) == nil)
        model.remove(model.entries[1].id)
        #expect(model.selectedEntrySettings == nil)
    }

    @Test func anEntryThatGivesNoSlidesHasASettingsSectionToo() async {
        let model = await harness.model()
        await model.read("Нечто 1:1")
        model.selection = model.entries[0].id
        let settings = model.selectedEntrySettings
        #expect(settings?.title == "Нечто 1:1")
        #expect(settings?.group == nil)
        model.setMode(.onePerVerse, for: model.entries[0].id)
        #expect(model.selectedEntrySettings?.mode == .onePerVerse)
    }

    // MARK: - The row says so

    @Test func aRowWhoseModeDiffersFromTheListsSaysSo() async {
        let model = await model()
        #expect(model.reviewRows.map(\.modeText) == [nil, nil])

        model.setMode(.onePerVerse, for: model.entries[0].id)
        #expect(model.reviewRows.map(\.modeText) == ["one verse per slide", nil])

        // An own mode equal to the list's says nothing, until the list's changes.
        model.setMode(.joinIfFits, for: model.entries[1].id)
        #expect(model.reviewRows.map(\.modeText) == ["one verse per slide", nil])
        model.setMode(.onePerVerse)
        #expect(model.reviewRows.map(\.modeText) == [nil, "as many verses as fit"])

        model.setMode(.fillSlides)
        model.setMode(.fillSlides, for: model.entries[0].id)
        #expect(model.reviewRows.map(\.modeText) == [nil, "as many verses as fit"])
    }

    // MARK: - The choices (the list's picker and the entry's)

    @Test func eachModeHasATitleInTitleCase() {
        #expect(SplitMode.allCases.map(\.title) == ["One", "As Many as Fit", "Fill Slides"])
        #expect(SplitMode.allCases == [.onePerVerse, .joinIfFits, .fillSlides])
    }

    @Test func theChoicesAreInTheDesignsOrder() {
        #expect(SplitMode.choices.map(\.title) == ["As Many as Fit", "Fill Slides", "One"])
        #expect(Set(SplitMode.choices) == Set(SplitMode.allCases), "every mode is a choice")
    }

    @Test func aRowWithItsOwnFillModeSaysSlidesFilled() async {
        let model = await model()
        model.setMode(.fillSlides, for: model.entries[0].id)
        #expect(model.reviewRows.map(\.modeText) == ["slides filled, verses run on", nil])
        #expect(model.reviewRows[0].modeText == SplitMode.fillSlides.sentence)
    }

    @Test func theFillModeIsTheListsModeAndRemembered() async {
        let model = await model()
        model.setMode(.fillSlides)
        await model.settled()
        #expect(model.workspace.job.mode == .fillSlides)
        #expect(harness.preferences.values["splitMode"] as? String == "fillSlides")
        let next = await harness.model()
        #expect(next.workspace.job.mode == .fillSlides)
        model.undo()
        #expect(model.workspace.job.mode == .joinIfFits)
    }

    /// SPL-3 was removed: a list mode stored by an older version opens as the default.
    @Test func aStoredOneLineModeOpensAsAsManyAsFit() async {
        harness.preferences.set("joinOneLiners", forKey: "splitMode")
        let model = await harness.model()
        #expect(model.workspace.job.mode == .joinIfFits)
        await model.read("Ин 1:1-6")
        #expect(model.runs == [Self.joined])
    }
}
