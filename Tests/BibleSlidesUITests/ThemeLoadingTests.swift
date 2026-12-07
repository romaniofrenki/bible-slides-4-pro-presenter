import BibleSlidesUI
import Foundation
import ProPresenterFormat
import SlidesCore
import Testing

/// The theme is read off the main actor: started from Finder, the first read of a theme under
/// Documents can wait on macOS's prompt, and the window must not wait with it. A reader that
/// blocks until released stands in for the prompt (no timing).
@MainActor
struct ThemeLoadingTests {
    let harness: Harness

    init() throws {
        harness = try Harness()
    }

    @Test func theModelIsUsableWhileTheThemeIsRead() async {
        let reader = GateThemeReader(blockingOn: "Basic theme")
        let model = AppModel(harness.dependencies(readTheme: reader))
        #expect(model.isReadingTheme)
        #expect(model.theme == nil && model.themeProblem == nil && model.problem == nil)
        #expect(model.themeReadingText == "Reading the theme file \"Theme\"…")
        model.pasteText = "Ин 3:16"
        #expect(!model.canReadList, "the list waits for the theme")
        model.setMode(.onePerVerse)
        #expect(model.workspace.job.mode == .onePerVerse)
        // The translations load meanwhile: the Paste screen can offer the typed-in choice.
        await waitUntil { !model.translations.isEmpty }
        #expect(model.isReadingTheme)

        reader.open()
        await model.settled()
        #expect(!model.isReadingTheme)
        #expect(model.themeReadingText == nil)
        #expect(model.theme != nil)
        #expect(model.canReadList)
        model.readList()
        await model.settled()
        #expect(model.groups.map(\.name) == ["Иоанна 3:16"])
    }

    @Test func choosingAFileWhileTheThemeIsReadReadsItThenPlans() async {
        let reader = GateThemeReader(blockingOn: "Chosen")
        let model = await harness.model(readTheme: reader)
        await model.read("Ин 3:16")
        let chosen = try! harness.writeTheme(as: "Chosen/Theme") { _ in }
        model.chooseThemeFile(chosen)
        #expect(model.isReadingTheme)
        #expect(model.output == nil, "no plan over a theme not yet read")
        #expect(model.previewEmptyText == "Reading the theme file \"Theme\"…")
        reader.open()
        await model.settled()
        #expect(model.themeFile == chosen)
        #expect(model.groups.map(\.name) == ["Иоанна 3:16"])
    }

    /// The newest choice wins, whichever read ends first.
    @Test func aFileChosenWhileTheFirstIsReadWins() async {
        let reader = GateThemeReader(blockingOn: "Nowhere")
        let model = AppModel(harness.dependencies(themeFile: harness.folder.appendingPathComponent("Nowhere/Theme"),
                                                  readTheme: reader))
        model.chooseThemeFile(harness.themeFile)
        await waitUntil { model.theme != nil }
        reader.open()
        await model.settled()
        #expect(model.themeFile == harness.themeFile)
        #expect(model.theme != nil)
        #expect(model.themeProblem == nil)
        #expect(model.problem == nil)
    }

    @Test func aReadThatIsNotAllowedSaysChooseThemeFileAllowsIt() async {
        var dependencies = harness.dependencies()
        dependencies.readTheme = { _, _ throws(ProThemeFileError) in throw .notAllowed }
        let model = AppModel(dependencies)
        await model.settled()
        #expect(model.themeProblem?.sentence
            == "This app isn't allowed to read the theme file \"Theme\" or its folder; choosing the file with Choose Theme File… allows it")
    }
}
