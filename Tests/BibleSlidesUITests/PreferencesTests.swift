import BibleSlidesUI
import Foundation
import SlidesCore
import Testing

/// The last translations, mode, options, export folder and theme file are remembered; the list is
/// not; an older or broken store falls back to the defaults (review focus 4).
@MainActor
struct PreferencesTests {
    let harness: Harness

    init() throws {
        harness = try Harness()
    }

    @Test func anEmptyStoreGivesTheDefaults() async {
        // The harness remembers `one`; an empty store has no translations either.
        harness.preferences.set(nil, forKey: "translationIDs")
        let model = await harness.model()
        #expect(model.workspace.translationIDs == [BundledTranslations.ids[0]])
        #expect(model.workspace.typedInID == nil)
        #expect(model.workspace.job.mode == .joinIfFits)
        #expect(model.workspace.job.referenceMode == .slide)
        #expect(model.workspace.job.showVerseNumbers)
        #expect(!model.workspace.job.showTranslationName)
        #expect(model.workspace.job.referenceFollowsText)
        #expect(model.exportFolder == harness.exportFolder)
        #expect(model.themeFile == harness.themeFile)
    }

    @Test func settingsAreRememberedByTheNextModel() async {
        let model = await harness.model()
        let folder = harness.folder.appendingPathComponent("Elsewhere", isDirectory: true)
        model.setTranslations(["one", "other"], typedIn: "other")
        model.setMode(.onePerVerse)
        model.setReferenceMode(.passage)
        model.setShowVerseNumbers(false)
        model.setShowTranslationName(true)
        model.setReferenceFollowsText(false)
        model.setExportFolder(folder)
        await model.settled()

        let next = await harness.model()
        #expect(next.workspace.translationIDs == ["one", "other"])
        #expect(next.workspace.typedInID == "other")
        #expect(next.workspace.job.mode == .onePerVerse)
        #expect(next.workspace.job.referenceMode == .passage)
        #expect(!next.workspace.job.showVerseNumbers)
        #expect(next.workspace.job.showTranslationName)
        #expect(!next.workspace.job.referenceFollowsText)
        #expect(next.exportFolder == folder)
    }

    @Test func anUndoneSettingIsRememberedAsUndone() async {
        let model = await harness.model()
        // In the workspace: on Paste a setting is no undo step.
        await model.read("Ин 3:16")
        model.setMode(.onePerVerse)
        model.undo()
        let next = await harness.model()
        #expect(next.workspace.job.mode == .joinIfFits)
    }

    @Test func theListIsNeverStored() async throws {
        let model = await harness.model()
        await model.read("Притчи 9:1-2")
        model.add("Ин 4:1", after: nil)
        model.fix(model.entries[0].id, text: "Притчи 9:3")
        model.setMode(.onePerVerse)
        await model.settled()
        let stored = harness.preferences.values
        #expect(!stored.isEmpty)
        let written = String(describing: stored)
        for text in ["Притчи", "Ин 4", "9:1", "9:3"] {
            #expect(!written.contains(text))
        }
        let next = await harness.model()
        #expect(next.entries.isEmpty)
        #expect(next.pasteText.isEmpty)
    }

    @Test(arguments: [
        BrokenStore(name: "an unknown translation", values: ["translationIDs": ["one", "gone"]]),
        BrokenStore(name: "three translations", values: ["translationIDs": ["one", "two", "other"]]),
        BrokenStore(name: "the same translation twice", values: ["translationIDs": ["one", "one"]]),
        BrokenStore(name: "no translation", values: ["translationIDs": [String]()]),
        BrokenStore(name: "translations of the wrong type", values: ["translationIDs": "one"]),
        BrokenStore(name: "an unknown mode", values: ["splitMode": "everyOtherVerse"]),
        BrokenStore(name: "a mode of the wrong type", values: ["splitMode": 3, "referenceMode": true]),
        BrokenStore(name: "an unknown reference mode", values: ["referenceMode": "chapter"]),
        BrokenStore(name: "verse numbers of the wrong type", values: ["showVerseNumbers": "maybe"]),
        BrokenStore(name: "translation name of the wrong type", values: ["showTranslationName": "maybe"]),
        BrokenStore(name: "reference follows text of the wrong type", values: ["referenceFollowsText": "maybe"]),
        BrokenStore(name: "folders of the wrong type", values: ["exportFolder": 7, "themeFile": ["x"]]),
        BrokenStore(name: "empty folders", values: ["exportFolder": "", "themeFile": ""]),
    ])
    func aBrokenValueFallsBackToItsDefault(_ store: BrokenStore) async {
        for (key, value) in store.values { harness.preferences.set(value, forKey: key) }
        let model = await harness.model()
        // A broken translation choice falls back to the first bundled one; the harness's `one` stays otherwise.
        let translations = store.values["translationIDs"] == nil ? ["one"] : [BundledTranslations.ids[0]]
        #expect(model.workspace.translationIDs == translations)
        #expect(model.workspace.typedInID == nil)
        #expect(model.workspace.job.mode == .joinIfFits)
        #expect(model.workspace.job.referenceMode == .slide)
        #expect(model.workspace.job.showVerseNumbers)
        #expect(!model.workspace.job.showTranslationName)
        #expect(model.workspace.job.referenceFollowsText)
        #expect(model.exportFolder == harness.exportFolder)
        #expect(model.themeFile == harness.themeFile)
        #expect(model.problem == nil)
    }

    @Test func aTypedInTranslationThatIsNotChosenFallsBackToLanguageOne() async {
        harness.preferences.set(["one", "two"], forKey: "translationIDs")
        harness.preferences.set("other", forKey: "typedInTranslationID")
        let model = await harness.model()
        #expect(model.workspace.translationIDs == ["one", "two"])
        #expect(model.workspace.typedInID == nil)
    }
}

/// Values written into the store before the model reads it.
struct BrokenStore: CustomTestStringConvertible, @unchecked Sendable {
    var name: String
    var values: [String: Any]
    var testDescription: String { name }
}
