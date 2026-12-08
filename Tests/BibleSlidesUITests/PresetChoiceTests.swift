@testable import BibleSlidesUI
import Foundation
import ProPresenterFixtures
import SlidesCore
import Testing

/// TH-4: the preset for one language and for two, as the model chooses, plans and remembers them.
/// A made-up home folder in the harness's temporary folder holds `Basic theme` where the church
/// keeps it and the second fixture theme elsewhere; the presets store is in the same folder.
@MainActor
struct PresetChoiceTests {
    let harness: Harness
    let home: URL
    let basicTheme: URL
    let secondTheme: URL
    let otherTheme: URL
    let store: PresetStore

    private typealias Second = SecondThemeFixture

    init() throws {
        harness = try Harness()
        home = harness.folder.appendingPathComponent("home", isDirectory: true)
        basicTheme = try harness.write(BasicThemeFixture.data(), as: "home/Documents/ProPresenter/Themes/Basic theme/Theme")
        secondTheme = try harness.write(SecondThemeFixture.data(), as: "home/Documents/Themes/Second/Theme")
        otherTheme = try harness.write(SecondThemeFixture.data(), as: "home/Documents/Themes/Other/Theme")
        store = try PresetStore(folder: harness.folder.appendingPathComponent("Presets", isDirectory: true), home: home)
    }

    private func model(theme: URL) async -> AppModel {
        var dependencies = harness.dependencies(themeFile: theme)
        dependencies.presets = store
        let model = AppModel(dependencies)
        await model.settled()
        return model
    }

    private var scripture: SlotPreset {
        SlotPreset(
            name: "RU only", layout: .init(name: "Scripture", id: Second.scriptureLayoutID),
            boxes: [
                Slot(role: .verse, language: .first): .init(name: "Passage", id: Second.passageID),
                Slot(role: .reference, language: .first): .init(name: "Source", id: Second.sourceID),
            ]
        )
    }

    private var scriptureTwo: SlotPreset {
        SlotPreset(
            name: "RU + EN", layout: .init(name: "Scripture Two", id: Second.scriptureTwoLayoutID),
            boxes: [
                Slot(role: .verse, language: .first): .init(name: "Upper text", id: Second.upperTextID),
                Slot(role: .reference, language: .first): .init(name: "Upper source", id: Second.upperSourceID),
                Slot(role: .verse, language: .second): .init(name: "Lower text", id: Second.lowerTextID),
                Slot(role: .reference, language: .second): .init(name: "Lower source", id: Second.lowerSourceID),
            ]
        )
    }

    private func expectInUse(_ model: AppModel, languages: Int, _ expected: StoredPreset, fellBack: Bool,
                             sourceLocation: SourceLocation = #_sourceLocation) {
        let inUse = model.presetInUse(languages: languages)
        #expect(inUse.preset == expected, sourceLocation: sourceLocation)
        #expect(inUse.fellBack == fellBack, sourceLocation: sourceLocation)
    }

    // MARK: - What is offered and in use

    @Test func presetsAreOfferedForTheThemeFileInUse() async throws {
        let one = try store.add(scripture, name: "RU only", themeFile: secondTheme, languages: 1)
        let two = try store.add(scriptureTwo, name: "RU + EN", themeFile: secondTheme, languages: 2)
        _ = try store.add(scripture, name: "Elsewhere", themeFile: otherTheme, languages: 1)

        let second = await model(theme: secondTheme)
        #expect(second.presetsOffered(languages: 1) == [one])
        #expect(second.presetsOffered(languages: 2) == [two])

        let basic = await model(theme: basicTheme)
        #expect(basic.presetsOffered(languages: 1) == [StoredPreset.builtIns[0]])
        #expect(basic.presetsOffered(languages: 2) == [StoredPreset.builtIns[1]])
    }

    @Test func withNothingChosenTheBuiltInsAreInUse() async {
        let model = await model(theme: basicTheme)

        #expect(model.workspace.presetID1 == nil && model.workspace.presetID2 == nil)
        expectInUse(model, languages: 1, StoredPreset.builtIns[0], fellBack: false)
        expectInUse(model, languages: 2, StoredPreset.builtIns[1], fellBack: false)
    }

    @Test func aChosenBuiltInIsInUseOnAnyTheme() async {
        let model = await model(theme: secondTheme)

        model.setPreset(StoredPreset.builtIns[0].id, languages: 1)

        expectInUse(model, languages: 1, StoredPreset.builtIns[0], fellBack: false)
    }

    // MARK: - Planning

    @Test func aThemeTheBuiltInDoesNotFitOffersTheMapping() async {
        let model = await model(theme: secondTheme)
        await model.read("Ин 3:16")

        #expect(model.problem != nil)
        #expect(model.problemNotice?.offersMapping == true)
        #expect(model.problemNotice?.offersThemeChoice == false)
    }

    @Test func aFittingThemeOffersNoMapping() async {
        let model = await model(theme: basicTheme)
        await model.read("Ин 3:16")

        #expect(model.problemNotice == nil)
    }

    @Test func aMissingThemeOffersTheThemeChoiceNotTheMapping() async {
        let model = await model(theme: harness.folder.appendingPathComponent("Gone/Theme"))

        #expect(model.problemNotice?.offersThemeChoice == true)
        #expect(model.problemNotice?.offersMapping == false)
    }

    @Test func theChosenPresetIsPlanned() async throws {
        let one = try store.add(scripture, name: "RU only", themeFile: secondTheme, languages: 1)
        let model = await model(theme: secondTheme)
        await model.read("Ин 3:16; Ин 4:1")

        model.setPreset(one.id, languages: 1)
        await model.settled()

        #expect(model.problem == nil)
        #expect(model.groups.map(\.layoutID) == [Second.scriptureLayoutID, Second.scriptureLayoutID])
        expectInUse(model, languages: 1, one, fellBack: false)
    }

    @Test func theChosenPresetForTwoLanguagesIsPlanned() async throws {
        let two = try store.add(scriptureTwo, name: "RU + EN", themeFile: secondTheme, languages: 2)
        let model = await model(theme: secondTheme)
        await model.read("Ин 3:16")

        model.setTranslations(["one", "two"], typedIn: nil)
        model.setPreset(two.id, languages: 2)
        await model.settled()

        #expect(model.problem == nil)
        #expect(model.groups.map(\.layoutID) == [Second.scriptureTwoLayoutID])
        #expect(model.workspace.presetID1 == nil)
    }

    // MARK: - Falling back (review focus 5)

    @Test func anIDThatIsNotInTheStoreFallsBack() async {
        let model = await model(theme: secondTheme)

        model.setPreset(UUID(), languages: 1)

        expectInUse(model, languages: 1, StoredPreset.builtIns[0], fellBack: true)
    }

    @Test func aPresetMadeForAnotherThemeFileFallsBack() async throws {
        let elsewhere = try store.add(scripture, name: "Elsewhere", themeFile: otherTheme, languages: 1)
        let model = await model(theme: secondTheme)
        await model.read("Ин 3:16")

        model.setPreset(elsewhere.id, languages: 1)
        await model.settled()

        expectInUse(model, languages: 1, StoredPreset.builtIns[0], fellBack: true)
        #expect(model.problemNotice?.offersMapping == true)
    }

    @Test func aPresetForTheOtherLanguageCountFallsBack() async throws {
        let two = try store.add(scriptureTwo, name: "RU + EN", themeFile: secondTheme, languages: 2)
        let model = await model(theme: secondTheme)

        model.setPreset(two.id, languages: 1)

        expectInUse(model, languages: 1, StoredPreset.builtIns[0], fellBack: true)
    }

    @Test func theSameThemeFileThroughALinkIsTheSameFile() async throws {
        let one = try store.add(scripture, name: "RU only", themeFile: secondTheme, languages: 1)
        let link = home.appendingPathComponent("Desktop/Themes")
        try FileManager.default.createDirectory(at: link.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: secondTheme.deletingLastPathComponent().deletingLastPathComponent())
        let model = await model(theme: link.appendingPathComponent("Second/Theme"))

        model.setPreset(one.id, languages: 1)

        expectInUse(model, languages: 1, one, fellBack: false)
        #expect(model.presetsOffered(languages: 1) == [one])
    }

    @Test func undoBackToADeletedPresetFallsBack() async throws {
        let first = try store.add(scripture, name: "First", themeFile: secondTheme, languages: 1)
        let second = try store.add(scripture, name: "Second", themeFile: secondTheme, languages: 1)
        let model = await model(theme: secondTheme)
        await model.read("Ин 3:16")
        model.setPreset(first.id, languages: 1)
        model.setPreset(second.id, languages: 1)
        await model.settled()
        try store.delete(first.id)

        model.undo()
        await model.settled()

        #expect(model.workspace.presetID1 == first.id)
        expectInUse(model, languages: 1, StoredPreset.builtIns[0], fellBack: true)
        #expect(model.problemNotice?.offersMapping == true)
        model.redo()
        await model.settled()
        expectInUse(model, languages: 1, second, fellBack: false)
        #expect(model.problem == nil)
    }

    // MARK: - Undo and settings

    @Test func choosingAPresetIsOneUndoStep() async throws {
        let one = try store.add(scripture, name: "RU only", themeFile: secondTheme, languages: 1)
        let model = await model(theme: secondTheme)
        await model.read("Ин 3:16")

        model.setPreset(one.id, languages: 1)
        await model.settled()
        #expect(model.canUndo)
        model.undo()
        await model.settled()

        #expect(model.workspace.presetID1 == nil)
        #expect(!model.canUndo)
        #expect(model.problemNotice?.offersMapping == true)
        model.redo()
        await model.settled()
        #expect(model.workspace.presetID1 == one.id)
        #expect(model.problem == nil)
    }

    @Test func choosingTheSamePresetAgainIsNoStep() async throws {
        let one = try store.add(scripture, name: "RU only", themeFile: secondTheme, languages: 1)
        let model = await model(theme: secondTheme)
        await model.read("Ин 3:16")
        model.setPreset(one.id, languages: 1)

        model.undo()
        model.setPreset(nil, languages: 1)

        #expect(!model.canUndo)
    }

    @Test func theChosenPresetsAreRemembered() async throws {
        let one = try store.add(scripture, name: "RU only", themeFile: secondTheme, languages: 1)
        let two = try store.add(scriptureTwo, name: "RU + EN", themeFile: secondTheme, languages: 2)
        let model = await model(theme: secondTheme)
        model.setPreset(one.id, languages: 1)
        model.setPreset(two.id, languages: 2)
        await model.settled()

        let next = await self.model(theme: secondTheme)

        #expect(next.workspace.presetID1 == one.id)
        #expect(next.workspace.presetID2 == two.id)
        #expect(harness.preferences.values["presetID1"] as? String == one.id.uuidString)
    }

    @Test func aBrokenRememberedPresetIDIsNone() async {
        harness.preferences.set("not a UUID", forKey: "presetID1")
        harness.preferences.set(7, forKey: "presetID2")

        let model = await model(theme: basicTheme)

        #expect(model.workspace.presetID1 == nil)
        #expect(model.workspace.presetID2 == nil)
    }

    // MARK: - After the closing review

    @Test func aProblemThatIsNotTheMappingOffersNoMapping() async {
        let model = await model(theme: secondTheme)

        // No translation: the build's own problem, not the mapping's.
        model.setTranslations([], typedIn: nil)
        await model.settled()

        #expect(model.problem != nil)
        #expect(model.problemNotice?.offersMapping == false)
    }

    @Test func anotherThemeFileFallsBackAndTheFirstBringsTheChoiceBack() async throws {
        let one = try store.add(scripture, name: "RU only", themeFile: secondTheme, languages: 1)
        let model = await model(theme: secondTheme)
        await model.read("Ин 3:16")
        model.setPreset(one.id, languages: 1)

        model.chooseThemeFile(otherTheme)
        await model.settled()
        expectInUse(model, languages: 1, StoredPreset.builtIns[0], fellBack: true)
        #expect(model.problemNotice?.offersMapping == true)

        model.chooseThemeFile(secondTheme)
        await model.settled()
        expectInUse(model, languages: 1, one, fellBack: false)
        #expect(model.problem == nil)
        #expect(model.workspace.presetID1 == one.id)
    }

    @Test func theScreenshotWalksStoreIsTemporaryAndNotTheAppsOwn() {
        let walk = ScreenshotWalk.dependencies(theme: nil).presets.folder.standardizedFileURL.path
        let temporary = FileManager.default.temporaryDirectory.standardizedFileURL.path

        #expect(walk.hasPrefix(temporary))
        #expect(walk != AppModel.Dependencies.live().presets.folder.standardizedFileURL.path)
    }

    @Test func theAppsOwnStoreIsInApplicationSupport() {
        // Only the path: building the store creates nothing.
        let live = AppModel.Dependencies.live()

        #expect(live.presets.folder.standardizedFileURL.path.hasSuffix("/Application Support/Bible Slides"))
        #expect(live.presetsProblem == nil)
    }

    @Test func aRefusedFolderGivesATemporaryStoreAndItsSentence() async {
        let refused = home.appendingPathComponent("Library/Application Support/RenewedVision/Bible Slides")
        try? FileManager.default.createDirectory(at: refused.deletingLastPathComponent(), withIntermediateDirectories: true)

        let presets = AppModel.Dependencies.presetStore(folder: refused, home: home)

        #expect(presets.problem == #"Refused: "Bible Slides" would be inside ~/Library/Application Support/RenewedVision, "#
            + "and nothing is ever written into ProPresenter's folders")
        #expect(presets.store.folder.standardizedFileURL.path.hasPrefix(FileManager.default.temporaryDirectory.standardizedFileURL.path))
        #expect(!FileManager.default.fileExists(atPath: refused.path))

        var dependencies = harness.dependencies(themeFile: basicTheme)
        dependencies.presets = presets.store
        dependencies.presetsProblem = presets.problem
        let model = AppModel(dependencies)
        await model.settled()
        #expect(model.presetsProblem == presets.problem)
    }
}
