@testable import BibleSlidesUI
import Foundation
import ProPresenterFixtures
import ProPresenterSchema
import SlidesCore
import Testing

/// TH-3: the theme sheet's model, without any view. A made-up home folder in the harness's
/// temporary folder holds `Basic theme` where the church keeps it and the second fixture theme
/// elsewhere; the presets store is in the same folder, never the app's own.
@MainActor
struct ThemeSheetTests {
    let harness: Harness
    let home: URL
    let basicTheme: URL
    let secondTheme: URL
    let store: PresetStore

    private typealias Basic = BasicThemeFixture
    private typealias Second = SecondThemeFixture
    private let verse1 = Slot(role: .verse, language: .first)
    private let reference1 = Slot(role: .reference, language: .first)
    private let verse2 = Slot(role: .verse, language: .second)
    private let reference2 = Slot(role: .reference, language: .second)

    init() throws {
        harness = try Harness()
        home = harness.folder.appendingPathComponent("home", isDirectory: true)
        basicTheme = try harness.write(Basic.data(), as: "home/Documents/ProPresenter/Themes/Basic theme/Theme")
        secondTheme = try harness.write(Second.data(), as: "home/Documents/Themes/Second/Theme")
        store = try PresetStore(folder: harness.folder.appendingPathComponent("Presets", isDirectory: true), home: home)
    }

    /// A model over `theme` with the test store; the sample's bundled translations load as in the
    /// app, the list's are the made-up ones.
    private func model(theme: URL, presetsProblem: String? = nil) async -> AppModel {
        var dependencies = harness.dependencies(themeFile: theme)
        dependencies.presets = store
        dependencies.presetsProblem = presetsProblem
        dependencies.loadTranslation = { id in
            if let made = testTranslations[id] { return made }
            return try BundledTranslations.load(id)
        }
        let model = AppModel(dependencies)
        await model.settled()
        return model
    }

    private func openSheet(_ model: AppModel) async -> ThemeSheet {
        model.openThemeSheet()
        let sheet = model.themeSheet!
        await sheet.settled()
        return sheet
    }

    private var scripture: SlotPreset {
        SlotPreset(
            name: "RU only", layout: .init(name: "Scripture", id: Second.scriptureLayoutID),
            boxes: [verse1: .init(name: "Passage", id: Second.passageID), reference1: .init(name: "Source", id: Second.sourceID)]
        )
    }

    private var scriptureTwo: SlotPreset {
        SlotPreset(
            name: "RU + EN", layout: .init(name: "Scripture Two", id: Second.scriptureTwoLayoutID),
            boxes: [
                verse1: .init(name: "Upper text", id: Second.upperTextID),
                reference1: .init(name: "Upper source", id: Second.upperSourceID),
                verse2: .init(name: "Lower text", id: Second.lowerTextID),
                reference2: .init(name: "Lower source", id: Second.lowerSourceID),
            ]
        )
    }

    private func row(_ sheet: ThemeSheet, _ slot: Slot) -> ThemeSheet.SlotRow? {
        sheet.slotRows.first { $0.slot == slot }
    }

    // MARK: - Opening and what it shows

    @Test func itOpensOnTheListsLanguageCountWithThePresetInUse() async {
        let model = await model(theme: basicTheme)
        let sheet = await openSheet(model)

        #expect(model.themeSheet === sheet)
        model.openThemeSheet()
        #expect(model.themeSheet === sheet)

        #expect(sheet.themeName == "Basic theme")
        #expect(sheet.themePath.hasSuffix("Documents/ProPresenter/Themes/Basic theme/Theme"))
        #expect(sheet.languages == 1)
        #expect(sheet.presets == [StoredPreset.builtIns[0]])
        #expect(sheet.selectedPresetID == StoredPreset.builtIns[0].id)
        #expect(sheet.unsavedTitle == nil)
        #expect(!sheet.isGuess)
        #expect(sheet.guessText == nil)
        #expect(sheet.layouts.map(\.name) == ["BibleVerses Regular", "BibleVerses Double Lang"])
        #expect(sheet.layoutID == Basic.regularLayoutID)
        #expect(sheet.layoutName == "BibleVerses Regular")
        #expect(sheet.layoutProblem == nil)
        #expect(sheet.slotRows.map(\.title) == ["Verse", "Reference"])
        #expect(sheet.slotRows.map(\.boxID) == [Basic.regularVerseID, Basic.regularReferenceID])
        #expect(sheet.slotRows.map(\.problem) == [nil, nil])
        // Each box by its name, font size and frame, in the layout's order.
        #expect(row(sheet, verse1)?.boxes.map(\.title) == [
            "Reference · 80 pt · 1826 × 144 at 47, 696",
            "bibleVerse · 90 pt · 1826 × 676 at 47, 55",
        ])
        #expect(sheet.check?.isUsable == true)
        #expect(sheet.problem == nil)
        #expect(!sheet.canSave)
        #expect(sheet.canSaveAs)
        #expect(!sheet.canDelete)

        model.closeThemeSheet()
        #expect(model.themeSheet == nil)
    }

    @Test func itOpensOnTwoLanguagesWhenTheListHasTwo() async {
        let model = await model(theme: basicTheme)
        model.setTranslations(["one", "two"], typedIn: nil)
        await model.settled()
        let sheet = await openSheet(model)
        #expect(sheet.languages == 2)
        #expect(sheet.selectedPresetID == StoredPreset.builtIns[1].id)
        #expect(sheet.slotRows.map(\.title) == ["Language 1 verse", "Language 1 reference", "Language 2 verse", "Language 2 reference"])
    }

    @Test func theInspectorRowNamesTheThemeAndThePresetInUse() async throws {
        let model = await model(theme: secondTheme)
        #expect(model.themeName == "Second")
        let saved = try store.add(scripture, name: "RU only", themeFile: secondTheme, languages: 1)
        model.setPreset(saved.id, languages: 1)
        #expect(model.presetsInUseText == "One language: RU only\nTwo languages: BibleVerses Double Lang")
        try store.delete(saved.id)
        model.setTranslations(["one", "two"], typedIn: nil)
        #expect(model.presetsInUseText
            == "One language: BibleVerses Regular (the chosen preset isn't saved for this theme)\nTwo languages: BibleVerses Double Lang")
    }

    @Test func theStoresProblemIsShown() async {
        let model = await model(theme: basicTheme, presetsProblem: "The folder is refused")
        let sheet = await openSheet(model)
        #expect(sheet.storeProblem == "The folder is refused")
    }

    // MARK: - Review focus 1: a guess, and the two cases

    @Test func aThemeTheBuiltInDoesntFitOpensOnAGuess() async {
        let model = await model(theme: secondTheme)
        let sheet = await openSheet(model)
        #expect(sheet.presets == [])
        #expect(sheet.selectedPresetID == nil)
        #expect(sheet.unsavedTitle == "Unsaved Mapping")
        #expect(sheet.isGuess)
        #expect(sheet.guessText == "Guessed from the theme. Check the boxes.")
        #expect(sheet.layoutName == "Scripture")
        #expect(sheet.slotRows.map(\.boxID) == [Second.passageID, Second.sourceID])
        #expect(sheet.canSave)
        #expect(!sheet.canDelete)
    }

    @Test func aGuessStaysAGuessUntilASlotChanges() async {
        let model = await model(theme: secondTheme)
        let sheet = await openSheet(model)
        sheet.setLanguages(2)
        sheet.setLanguages(1)
        #expect(sheet.isGuess)

        sheet.setBox(Second.headingID, for: reference1)
        #expect(!sheet.isGuess)
        #expect(sheet.guessText == nil)
        #expect(row(sheet, reference1)?.boxID == Second.headingID)

        // Another layout is guessed afresh.
        sheet.setLayout(Second.scriptureTwoLayoutID)
        #expect(sheet.isGuess)
        #expect(sheet.layoutName == "Scripture Two")
        #expect(row(sheet, verse1)?.boxID == Second.upperTextID)
    }

    @Test func saveOnAGuessAsksForANameAndTheGuessEndsWhenSaved() async throws {
        let model = await model(theme: secondTheme)
        let sheet = await openSheet(model)
        sheet.save()
        #expect(sheet.pendingName == "Scripture")
        sheet.cancelSaveAs()
        #expect(sheet.isGuess)
        sheet.save()
        #expect(sheet.isGuess)
        #expect(sheet.pendingName == "Scripture")
        #expect(store.load().presets.count == 2)

        sheet.saveAs(name: "RU only")
        #expect(!sheet.isGuess)
        let saved = try #require(store.presets(for: secondTheme, languages: 1).first)
        #expect(saved.name == "RU only")
        #expect(saved.preset.boxes[verse1]?.id == Second.passageID)
        #expect(sheet.pendingName == nil)
        #expect(sheet.selectedPresetID == saved.id)
        #expect(sheet.presets == [saved])
        #expect(sheet.unsavedTitle == nil)
        #expect(!sheet.canSave)
        #expect(sheet.canDelete)
    }

    @Test func eachLanguageCaseKeepsItsEditsWhileTheSheetIsOpen() async {
        let model = await model(theme: secondTheme)
        let sheet = await openSheet(model)
        sheet.setBox(Second.headingID, for: reference1)
        sheet.setLanguages(2)
        #expect(sheet.languages == 2)
        #expect(sheet.isGuess)
        #expect(sheet.layoutName == "Scripture Two")
        sheet.setBox(Second.upperSourceID, for: reference2)

        sheet.setLanguages(1)
        #expect(!sheet.isGuess)
        #expect(row(sheet, reference1)?.boxID == Second.headingID)
        sheet.setLanguages(2)
        #expect(!sheet.isGuess)
        #expect(row(sheet, reference2)?.boxID == Second.upperSourceID)
    }

    // MARK: - Review focus 2: saving and deleting

    @Test func aBuiltInPresetIsSavedOnlyUnderANewName() async throws {
        let model = await model(theme: basicTheme)
        let sheet = await openSheet(model)
        sheet.setBox(Basic.regularVerseID, for: reference1)
        sheet.setBox(Basic.regularReferenceID, for: reference1)
        #expect(!sheet.canSave)
        #expect(sheet.saveHelp == "A built-in preset can't be changed: save it under a new name")
        sheet.save()
        #expect(sheet.pendingName == nil)

        sheet.requestSaveAs()
        #expect(sheet.pendingName == "")
        sheet.saveAs(name: "  ")
        #expect(sheet.problem == "A preset needs a name")
        #expect(sheet.pendingName == "  ")
        sheet.saveAs(name: "bibleverses regular")
        #expect(sheet.problem == "A preset named \"bibleverses regular\" already exists for this theme")
        #expect(store.load().presets == StoredPreset.builtIns)

        sheet.cancelSaveAs()
        #expect(sheet.pendingName == nil)
        #expect(sheet.problem == nil)
        sheet.requestSaveAs()
        sheet.saveAs(name: "Mine")
        #expect(sheet.problem == nil)
        #expect(store.presets(for: basicTheme, languages: 1).map(\.name) == ["BibleVerses Regular", "Mine"])
        #expect(sheet.presets.map(\.name) == ["BibleVerses Regular", "Mine"])
    }

    @Test func saveKeepsTheChangesToASavedPreset() async throws {
        let saved = try store.add(scripture, name: "RU only", themeFile: secondTheme, languages: 1)
        let model = await model(theme: secondTheme)
        model.setPreset(saved.id, languages: 1)
        let sheet = await openSheet(model)
        #expect(sheet.selectedPresetID == saved.id)
        #expect(!sheet.canSave)
        #expect(sheet.saveHelp == "Nothing to save")

        sheet.setBox(Second.headingID, for: reference1)
        #expect(sheet.canSave)
        sheet.save()
        #expect(sheet.problem == nil)
        #expect(store.presets(for: secondTheme, languages: 1).first?.preset.boxes[reference1]?.id == Second.headingID)
        #expect(store.presets(for: secondTheme, languages: 1).first?.name == "RU only")
        #expect(!sheet.canSave)
    }

    @Test func deleteAsksFirstAndTheListFallsBackAtOnce() async throws {
        let saved = try store.add(scripture, name: "RU only", themeFile: secondTheme, languages: 1)
        let model = await model(theme: secondTheme)
        await model.read("Ин 3:16")
        model.setPreset(saved.id, languages: 1)
        await model.settled()
        #expect(model.problem == nil)
        let sheet = await openSheet(model)

        sheet.requestDelete()
        #expect(sheet.pendingDelete)
        #expect(sheet.deleteQuestion == "Delete the preset \"RU only\"?")
        #expect(sheet.deleteMessage == "The list uses it. Without it, no preset fits this theme.")
        sheet.cancelDelete()
        #expect(!sheet.pendingDelete)
        #expect(store.presets(for: secondTheme, languages: 1) == [saved])

        sheet.requestDelete()
        sheet.confirmDelete()
        #expect(!sheet.pendingDelete)
        #expect(store.presets(for: secondTheme, languages: 1) == [])
        #expect(sheet.presets == [])
        #expect(sheet.selectedPresetID == nil)
        #expect(sheet.isGuess)
        // The list falls back while the sheet is still open: the built-in doesn't fit here.
        #expect(model.isPlanning)
        await model.settled()
        #expect(model.presetInUse(languages: 1).fellBack)
        #expect(model.problemNotice?.offersMapping == true)
        #expect(model.themeSheet === sheet)
    }

    @Test func aPresetTheListDoesntUseIsDeletedWithoutAWord() async throws {
        _ = try store.add(scripture, name: "RU only", themeFile: secondTheme, languages: 1)
        let model = await model(theme: secondTheme)
        let sheet = await openSheet(model)
        sheet.choosePreset(store.presets(for: secondTheme, languages: 1)[0].id)
        sheet.requestDelete()
        #expect(sheet.deleteMessage == "This can't be undone.")
        sheet.confirmDelete()
        #expect(store.presets(for: secondTheme, languages: 1) == [])
    }

    // MARK: - Review focus 3: the states

    @Test func aFileThatIsntAThemeLeavesTheSheetOnTheOldTheme() async throws {
        let notATheme = try harness.write(Data("not a theme".utf8), as: "Notes/Notes.txt")
        let model = await model(theme: basicTheme)
        let sheet = await openSheet(model)
        #expect(sheet.readingText == nil)
        sheet.chooseThemeFile(notATheme)
        #expect(sheet.isReadingTheme)
        #expect(sheet.readingText == "Reading the theme file \"Notes.txt\"…")
        await sheet.settled()
        #expect(!sheet.isReadingTheme)
        #expect(sheet.readingText == nil)
        #expect(sheet.problem?.contains("\"Notes.txt\"") == true)
        #expect(sheet.problem?.hasSuffix(".") == false)
        #expect(sheet.themeName == "Basic theme")
        #expect(model.themeFile == basicTheme)
        #expect(model.theme != nil)
        #expect(sheet.slotRows.map(\.boxID) == [Basic.regularVerseID, Basic.regularReferenceID])
    }

    @Test func anotherThemeFileIsUsedAndNotUndone() async throws {
        let model = await model(theme: basicTheme)
        await model.read("Ин 3:16")
        let sheet = await openSheet(model)
        let reads = harness.themeCopies.count
        sheet.chooseThemeFile(secondTheme)
        await sheet.settled()
        await model.settled()
        // One read, handed from the sheet to the model.
        #expect(harness.themeCopies.count == reads + 1)
        #expect(model.theme?.theme.layout(id: Second.scriptureLayoutID) != nil)
        // The model plans over the theme handed to it: the built-in preset doesn't fit it.
        #expect(model.problemNotice?.offersMapping == true)
        #expect(sheet.problem == nil)
        #expect(sheet.themeName == "Second")
        #expect(model.themeFile == secondTheme)
        #expect(!model.canUndo)
        #expect(sheet.isGuess)
        #expect(sheet.layoutName == "Scripture")
        #expect(sheet.presets == [])
    }

    @Test func aLayoutWithoutTextBoxesIsSaid() async throws {
        let file = try harness.writeTheme(as: "home/Documents/Themes/Empty/Theme") { document in
            var empty = document.slides[0]
            empty.name = "Title"
            empty.baseSlide.uuid.string = "0E070008-0000-4000-8000-000000000001"
            empty.baseSlide.elements = []
            document.slides.append(empty)
        }
        let model = await model(theme: file)
        let sheet = await openSheet(model)
        sheet.setLayout("0E070008-0000-4000-8000-000000000001")
        #expect(sheet.layoutName == "Title")
        #expect(sheet.layoutProblem == "The layout \"Title\" has no text boxes")
        #expect(sheet.slotRows.map(\.boxes) == [[], []])
        #expect(row(sheet, verse1)?.problem == "The mapping has no box for the verse of language 1")
        #expect(!sheet.canSave)
        #expect(!sheet.canSaveAs)
        #expect(sheet.layoutPicture?.outlines == [])
    }

    @Test func aMissingSlotOrABoxUsedTwiceTurnsSaveOff() async {
        let model = await model(theme: secondTheme)
        let sheet = await openSheet(model)
        sheet.setBox(nil, for: reference1)
        #expect(row(sheet, reference1)?.boxID == nil)
        #expect(row(sheet, reference1)?.problem == "The mapping has no box for the reference of language 1")
        #expect(row(sheet, verse1)?.problem == nil)
        #expect(!sheet.canSave)
        #expect(!sheet.canSaveAs)
        #expect(sheet.saveHelp == "Give every slot its own box first")

        sheet.setBox(Second.passageID, for: reference1)
        let twice = "The box \"Passage\" is used more than once: for the verse of language 1 and the reference of language 1"
        #expect(row(sheet, verse1)?.problem == twice)
        #expect(row(sheet, reference1)?.problem == twice)
        #expect(!sheet.canSave)
    }

    @Test func aThemeFileThatIsGoneIsNamedAndCanBeChosen() async {
        let gone = home.appendingPathComponent("Documents/Themes/Gone/Theme")
        let model = await model(theme: gone)
        let sheet = await openSheet(model)
        #expect(sheet.fileProblem == "Can't find the theme file \"Theme\"")
        #expect(sheet.lookedFor?.hasPrefix("Looked for ") == true)
        #expect(sheet.lookedFor?.hasSuffix("Documents/Themes/Gone/Theme") == true)
        #expect(sheet.slotRows == [])
        #expect(sheet.layoutPicture == nil)
        #expect(!sheet.canSaveAs)

        sheet.chooseThemeFile(basicTheme)
        await sheet.settled()
        #expect(sheet.fileProblem == nil)
        #expect(sheet.lookedFor == nil)
        #expect(sheet.selectedPresetID == StoredPreset.builtIns[0].id)
    }

    @Test func theCheckSaysItsNotes() async throws {
        let model = await model(theme: secondTheme)
        let sheet = await openSheet(model)
        sheet.setLayout(Second.announcementLayoutID)
        sheet.setBox(Second.announcementTextID, for: verse1)
        #expect(sheet.notes == ["The verse box of language 1 isn't top-aligned, so the reference box won't follow the text"])
    }

    // MARK: - Review focus 4: closing

    @Test func closingReplansOnceWithTheChosenPresets() async throws {
        let one = try store.add(scripture, name: "RU only", themeFile: secondTheme, languages: 1)
        let two = try store.add(scriptureTwo, name: "RU + EN", themeFile: secondTheme, languages: 2)
        let model = await model(theme: secondTheme)
        await model.read("Ин 3:16")
        #expect(model.problemNotice?.offersMapping == true)
        let sheet = await openSheet(model)
        sheet.choosePreset(one.id)
        sheet.setLanguages(2)
        sheet.choosePreset(two.id)
        // Nothing is planned before the sheet closes.
        #expect(model.workspace.presetID1 == nil)

        model.closeThemeSheet()
        #expect(model.themeSheet == nil)
        #expect(model.workspace.presetID1 == one.id)
        #expect(model.workspace.presetID2 == two.id)
        await model.settled()
        #expect(model.problem == nil)
        #expect(model.groups.first?.layoutID == Second.scriptureLayoutID)

        // One undo step for both.
        model.undo()
        #expect(model.workspace.presetID1 == nil)
        #expect(model.workspace.presetID2 == nil)
        #expect(!model.canUndo)
    }

    @Test func closingReplansWithASavedChangeToThePresetInUse() async throws {
        let saved = try store.add(scripture, name: "RU only", themeFile: secondTheme, languages: 1)
        let model = await model(theme: secondTheme)
        await model.read("Ин 3:16")
        model.setPreset(saved.id, languages: 1)
        await model.settled()
        let sheet = await openSheet(model)
        sheet.setBox(Second.headingID, for: reference1)
        sheet.save()
        await model.settled()
        #expect(model.groups.first?.slides.first?.boxes[Second.headingID] == nil)

        let steps = model.canUndo
        model.closeThemeSheet()
        await model.settled()
        #expect(model.groups.first?.slides.first?.boxes[Second.headingID] != nil)
        #expect(model.canUndo == steps)
        model.undo()
        #expect(model.workspace.presetID1 == nil)
    }

    @Test func closingWithAnUnsavedEditChangesNothing() async throws {
        let saved = try store.add(scripture, name: "RU only", themeFile: secondTheme, languages: 1)
        let model = await model(theme: secondTheme)
        await model.read("Ин 3:16")
        model.setPreset(saved.id, languages: 1)
        await model.settled()
        let workspace = model.workspace
        let stored = store.load().presets
        let sheet = await openSheet(model)
        sheet.setBox(Second.headingID, for: reference1)
        sheet.setLanguages(2)
        sheet.newPreset()
        sheet.setBox(Second.upperSourceID, for: verse2)

        model.closeThemeSheet()
        await model.settled()
        #expect(model.workspace == workspace)
        #expect(store.load().presets == stored)
        #expect(model.groups.first?.slides.first?.boxes[Second.headingID] == nil)
        model.undo()
        #expect(model.workspace.presetID1 == nil)
        #expect(!model.canUndo)
    }

    // MARK: - Review focus 5: many boxes

    @Test func aLayoutOfTwentyBoxesListsThemAllAndThePictureOutlinesTheMappedOnes() async throws {
        let gridID = "0E070008-0000-4000-8000-000000000002"
        let file = try harness.writeTheme(as: "home/Documents/Themes/Grid/Theme") { document in
            var grid = document.slides[0]
            grid.name = "Grid"
            grid.baseSlide.uuid.string = gridID
            let model = grid.baseSlide.elements[1]
            grid.baseSlide.elements = (0..<20).map { index in
                var element = model
                element.element.uuid.string = String(format: "0E070008-0000-4000-8000-0000000001%02d", index)
                element.element.name = "Box \(index + 1)"
                element.element.bounds.origin.x = Double(index % 5) * 380 + 10
                element.element.bounds.origin.y = Double(index / 5) * 260 + 20
                element.element.bounds.size.width = 360
                element.element.bounds.size.height = index == 7 ? 240 : 200
                return element
            }
            document.slides.append(grid)
        }
        let model = await model(theme: file)
        let sheet = await openSheet(model)
        sheet.setLayout(gridID)

        let titles = try #require(row(sheet, verse1)?.boxes.map(\.title))
        #expect(titles.count == 20)
        #expect(titles[0] == "Box 1 · 90 pt · 360 × 200 at 10, 20")
        #expect(titles[19] == "Box 20 · 90 pt · 360 × 200 at 1530, 800")
        #expect(sheet.slotRows.allSatisfy { $0.boxes.map(\.title) == titles })

        let picture = try #require(sheet.layoutPicture)
        #expect(picture.size == CGSize(width: 1920, height: 1080))
        #expect(picture.outlines.count == 20)
        let mapped = picture.outlines.filter { $0.slots != nil }
        #expect(mapped.map(\.name) == ["Box 8", "Box 13"])
        #expect(mapped.map(\.slots) == ["Verse", "Reference"])
        #expect(picture.outlines[7].frame == CGRect(x: 770, y: 280, width: 360, height: 240))
        #expect(picture.spokenMapping == "Verse: Box 8, Reference: Box 13")

        sheet.setBox(nil, for: reference1)
        #expect(sheet.layoutPicture?.outlines.filter { $0.slots != nil }.map(\.name) == ["Box 8"])
        #expect(sheet.layoutPicture?.spokenMapping == "Verse: Box 8, Reference: no box")
    }

    // MARK: - The sample slide

    @Test func theSampleSlideIsPlannedThroughTheMappingBeingEdited() async throws {
        let model = await model(theme: secondTheme)
        let sheet = await openSheet(model)
        let one = try #require(sheet.sampleSlide)
        #expect(one.layout.id == Second.scriptureLayoutID)
        #expect(one.slide.boxes[Second.passageID]?.text.isEmpty == false)
        #expect(one.slide.boxes[Second.sourceID]?.text.isEmpty == false)

        sheet.setBox(Second.headingID, for: reference1)
        await sheet.settled()
        #expect(sheet.sampleSlide?.slide.boxes[Second.headingID]?.text.isEmpty == false)
        #expect(sheet.sampleSlide?.slide.boxes[Second.sourceID] == nil)

        sheet.setLanguages(2)
        await sheet.settled()
        let two = try #require(sheet.sampleSlide)
        #expect(two.layout.id == Second.scriptureTwoLayoutID)
        #expect(two.slide.boxes[Second.upperTextID]?.text.isEmpty == false)
        #expect(two.slide.boxes[Second.lowerTextID]?.text.isEmpty == false)

        // A mapping that can't be used has no sample.
        sheet.setBox(nil, for: verse2)
        await sheet.settled()
        #expect(sheet.sampleSlide == nil)
    }

    @Test func theSampleIsAFixedBundledVerse() {
        #expect(ThemeSheet.sampleReference == "Ин 3:16")
        #expect(ThemeSheet.sampleTranslationIDs == ["russyn", "kjv"])
        #expect(ThemeSheet.sampleTranslationIDs.allSatisfy(BundledTranslations.ids.contains))
    }

    // MARK: - One sheet at a time, and what the views show

    @Test func oneSheetAtATime() async {
        let model = await model(theme: basicTheme)
        await model.read("Ин 3:16")
        #expect(model.canOpenThemeSheet)
        model.openExport()
        #expect(!model.canOpenThemeSheet)
        model.openThemeSheet()
        #expect(model.themeSheet == nil)
        model.closeExport()

        model.openThemeSheet()
        #expect(model.themeSheet != nil)
        #expect(!model.canOpenThemeSheet)
        #expect(!model.canOpenExport)
        #expect(!model.canStartNewList)
        model.openExport()
        #expect(model.exportSheet == nil)
        model.requestNewList()
        #expect(model.entries.count == 1)
        model.closeThemeSheet()
        #expect(model.canOpenExport && model.canStartNewList && model.canOpenThemeSheet)

        model.newList()
        #expect(model.canOpenList)
        model.openThemeSheet()
        #expect(!model.canOpenList)
        model.closeThemeSheet()
        #expect(model.canOpenList)
    }

    @Test func theHoldLineSaysWhatHoldsSaveButNotThatNothingChanged() async throws {
        let saved = try store.add(scripture, name: "RU only", themeFile: secondTheme, languages: 1)
        let model = await model(theme: secondTheme)
        model.setPreset(saved.id, languages: 1)
        let sheet = await openSheet(model)
        #expect(sheet.saveHold == "Nothing to save")
        #expect(sheet.holdLine == nil)
        sheet.setBox(nil, for: reference1)
        #expect(sheet.holdLine == "Give every slot its own box first")
        #expect(sheet.saveHold == sheet.holdLine)

        sheet.choosePreset(saved.id)
        model.closeThemeSheet()
        let basic = await self.model(theme: basicTheme)
        let builtIn = await openSheet(basic)
        // An untouched built-in preset: no news.
        #expect(builtIn.holdLine == nil)
        builtIn.setBox(Basic.regularVerseID, for: reference1)
        builtIn.setBox(Basic.regularReferenceID, for: reference1)
        #expect(builtIn.holdLine == "A built-in preset can't be changed: save it under a new name")
        basic.closeThemeSheet()

        // Without a theme the file row says why; the hold line says nothing.
        let gone = await self.model(theme: home.appendingPathComponent("Documents/Themes/Gone/Theme"))
        let noTheme = await openSheet(gone)
        #expect(noTheme.holdLine == nil)
        #expect(!noTheme.canSave)
    }

    @Test func eachProblemIsAnnouncedEvenTheSameAgain() async throws {
        let model = await model(theme: basicTheme)
        let sheet = await openSheet(model)
        #expect(sheet.announcementCount == 0)
        sheet.requestSaveAs()
        sheet.saveAs(name: "")
        #expect(sheet.announcement == "A preset needs a name")
        #expect(sheet.announcementCount == 1)
        sheet.saveAs(name: "")
        #expect(sheet.announcementCount == 2)
    }

    @Test func withoutASampleTheSheetSaysWhy() async {
        let model = await model(theme: secondTheme)
        let sheet = await openSheet(model)
        #expect(sheet.sampleEmptyText == nil)
        sheet.setBox(nil, for: reference1)
        #expect(sheet.sampleEmptyText == "No sample until every slot has its own box.")
    }

    // MARK: - After the reviews

    @Test func theSampleIsPlannedWhenTheThemeArrives() async throws {
        let reader = GateThemeReader(blockingOn: "Second")
        var dependencies = harness.dependencies(themeFile: secondTheme, readTheme: reader)
        dependencies.presets = store
        dependencies.loadTranslation = { id in
            if let made = testTranslations[id] { return made }
            return try BundledTranslations.load(id)
        }
        let model = AppModel(dependencies)
        model.openThemeSheet()
        let sheet = try #require(model.themeSheet)
        #expect(sheet.isReadingTheme)
        #expect(sheet.sampleSlide == nil)
        #expect(sheet.slotRows == [])
        reader.open()
        await model.settled()
        await sheet.settled()
        #expect(sheet.isGuess)
        #expect(sheet.sampleSlide?.layout.id == Second.scriptureLayoutID)
        #expect(sheet.announcement == "Guessed from the theme. Check the boxes.")
    }

    @Test func aSampleThatCantBePlannedSaysWhy() async {
        // The harness's translations don't include the bundled sample's.
        let model = await harness.model(themeFile: secondTheme)
        let sheet = await openSheet(model)
        #expect(sheet.check?.isUsable == true)
        #expect(sheet.sampleSlide == nil)
        let why = sheet.sampleEmptyText
        #expect(why?.hasPrefix("No sample: ") == true)
        #expect(why?.hasSuffix(".") == false)
    }

    @Test func theStoreIsReadWhenTheSheetOpensNotOnEveryLook() async throws {
        let model = await model(theme: basicTheme)
        let sheet = await openSheet(model)
        #expect(sheet.storeProblem == nil)
        try FileManager.default.createDirectory(at: store.folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: store.folder.appendingPathComponent("presets.json"))
        #expect(sheet.storeProblem == nil)
        model.closeThemeSheet()
        let again = await openSheet(model)
        #expect(again.storeProblem?.hasPrefix("The saved presets in \"presets.json\" can't be read") == true)
    }

    @Test func choosingTheBuiltInOnAFallenBackCaseSetsItsID() async throws {
        let saved = try store.add(scripture, name: "RU only", themeFile: secondTheme, languages: 1)
        let model = await model(theme: basicTheme)
        model.setPreset(saved.id, languages: 1)
        #expect(model.presetInUse(languages: 1).fellBack)
        let sheet = await openSheet(model)
        #expect(sheet.selectedPresetID == StoredPreset.builtIns[0].id)
        sheet.choosePreset(StoredPreset.builtIns[0].id)
        model.closeThemeSheet()
        #expect(model.workspace.presetID1 == StoredPreset.builtIns[0].id)
        #expect(!model.presetInUse(languages: 1).fellBack)
    }

    @Test func doneWaitsForAChosenFileBeingRead() async throws {
        let reader = GateThemeReader(blockingOn: "Second")
        var dependencies = harness.dependencies(themeFile: basicTheme, readTheme: reader)
        dependencies.presets = store
        let model = AppModel(dependencies)
        await model.settled()
        model.openThemeSheet()
        let sheet = try #require(model.themeSheet)
        sheet.chooseThemeFile(secondTheme)
        #expect(!sheet.canClose)
        #expect(sheet.holdLine == "Wait until the theme file is read")
        sheet.requestClose()
        #expect(model.themeSheet === sheet)
        reader.open()
        await sheet.settled()
        #expect(sheet.canClose)
        #expect(model.themeFile == secondTheme)
    }

    @Test func readTheListIsOffWhileTheSheetIsOpen() async {
        let model = await model(theme: basicTheme)
        model.pasteText = "Ин 3:16"
        #expect(model.canReadList)
        model.openThemeSheet()
        #expect(!model.canReadList)
        model.readList()
        #expect(model.screen == .paste)
        model.closeThemeSheet()
        #expect(model.canReadList)
    }

    // MARK: Closing with unsaved changes (UI review 1)

    @Test func closingWithNothingUnsavedClosesAtOnce() async {
        let model = await model(theme: basicTheme)
        let sheet = await openSheet(model)
        sheet.setLanguages(2)
        sheet.requestClose()
        #expect(model.themeSheet == nil)
        #expect(!sheet.pendingClose)
    }

    @Test func closingWithAnEditedPresetAsksFirst() async throws {
        let saved = try store.add(scripture, name: "RU only", themeFile: secondTheme, languages: 1)
        let two = try store.add(scriptureTwo, name: "RU + EN", themeFile: secondTheme, languages: 2)
        let model = await model(theme: secondTheme)
        model.setPreset(saved.id, languages: 1)
        let sheet = await openSheet(model)
        sheet.setBox(Second.headingID, for: reference1)
        sheet.setLanguages(2)
        sheet.choosePreset(two.id)
        sheet.requestClose()
        // Asked about the case with the changes, shown.
        #expect(model.themeSheet === sheet)
        #expect(sheet.pendingClose)
        #expect(sheet.languages == 1)
        #expect(sheet.closeQuestion == "Save the mapping before closing?")
        #expect(sheet.closeMessage == "Your changes to the preset \"RU only\" are lost if you don't save them.")

        sheet.cancelClose()
        #expect(!sheet.pendingClose)
        #expect(model.themeSheet === sheet)

        sheet.requestClose()
        sheet.saveBeforeClosing()
        #expect(model.themeSheet == nil)
        #expect(store.presets(for: secondTheme, languages: 1).first?.preset.boxes[reference1]?.id == Second.headingID)
    }

    @Test func closingWithANewMappingAsksForItsNameThenCloses() async throws {
        let model = await model(theme: secondTheme)
        let sheet = await openSheet(model)
        sheet.requestClose()
        #expect(sheet.pendingClose)
        #expect(sheet.closeMessage == "The new mapping is lost if you don't save it.")
        sheet.saveBeforeClosing()
        #expect(sheet.pendingName == "Scripture")
        #expect(model.themeSheet === sheet)
        sheet.saveAs(name: "RU only")
        #expect(model.themeSheet == nil)
        let saved = try #require(store.presets(for: secondTheme, languages: 1).first)
        #expect(model.workspace.presetID1 == saved.id)
    }

    @Test func closingWithoutSavingDropsTheChanges() async throws {
        let model = await model(theme: secondTheme)
        let sheet = await openSheet(model)
        sheet.requestClose()
        sheet.closeWithoutSaving()
        #expect(model.themeSheet == nil)
        #expect(store.presets(for: secondTheme, languages: 1) == [])
    }

    @Test func savingBeforeClosingAMappingThatCantBeUsedSaysWhy() async {
        let model = await model(theme: secondTheme)
        let sheet = await openSheet(model)
        sheet.setBox(nil, for: reference1)
        sheet.requestClose()
        sheet.saveBeforeClosing()
        #expect(!sheet.pendingClose)
        #expect(model.themeSheet === sheet)
        #expect(sheet.problem == "Give every slot its own box first")
    }

    // MARK: Words and VoiceOver (UI review 5, 6, 9, 14, 15)

    @Test func aSaveAndANewGuessAreAnnounced() async throws {
        let saved = try store.add(scripture, name: "RU only", themeFile: secondTheme, languages: 1)
        let model = await model(theme: secondTheme)
        model.setPreset(saved.id, languages: 1)
        let sheet = await openSheet(model)
        let count = sheet.announcementCount
        sheet.setBox(Second.headingID, for: reference1)
        sheet.save()
        #expect(sheet.announcement == "The preset \"RU only\" is saved")
        #expect(sheet.announcementCount == count + 1)
        sheet.newPreset()
        #expect(sheet.announcement == "Guessed from the theme. Check the boxes.")
        #expect(sheet.announcementCount == count + 2)
        sheet.requestSaveAs()
        sheet.saveAs(name: "Mine")
        #expect(sheet.announcement == "The preset \"Mine\" is saved")
    }

    @Test func theSampleIsSaidInWords() async throws {
        let model = await model(theme: secondTheme)
        let sheet = await openSheet(model)
        let sample = try #require(sheet.sampleSlide)
        #expect(sheet.sampleSpoken == ([sample.label] + (sample.marks.label.map { [$0] } ?? [])).joined(separator: ", "))
        #expect(sheet.sampleSpoken?.hasPrefix("Иоанна 3:16") == true)
    }

    @Test func anUnsavedMappingHasOneSaveButton() async throws {
        let saved = try store.add(scripture, name: "RU only", themeFile: secondTheme, languages: 1)
        let model = await model(theme: secondTheme)
        let sheet = await openSheet(model)
        #expect(!sheet.offersSaveAs)
        #expect(sheet.saveTitle == "Save…")
        sheet.choosePreset(saved.id)
        #expect(sheet.offersSaveAs)
        #expect(sheet.saveTitle == "Save")
    }

    @Test func aPresetTheListUsesIsDeletedWithAWordOnTheBuiltIn() async throws {
        let saved = try store.add(StoredPreset.builtIns[0].preset, name: "Mine", themeFile: basicTheme, languages: 1)
        let model = await model(theme: basicTheme)
        model.setPreset(saved.id, languages: 1)
        let sheet = await openSheet(model)
        sheet.requestDelete()
        #expect(sheet.deleteMessage == "The list uses it, so it will use the built-in preset instead.")
    }

    @Test func eachBoxIsSaidInWords() async {
        let model = await model(theme: basicTheme)
        let sheet = await openSheet(model)
        #expect(row(sheet, verse1)?.boxes.map(\.spokenTitle) == [
            "Reference, 80 points, 1826 by 144, at 47, 696",
            "bibleVerse, 90 points, 1826 by 676, at 47, 55",
        ])
    }

    @Test func longNamesAreGivenWhole() async throws {
        let long = "Verse text for the first language, large"
        #expect(long.count == 40)
        let file = try harness.writeTheme(as: "home/Documents/Themes/Long/Theme") { document in
            document.slides[0].name = "A layout with a rather long name, really"
            document.slides[0].baseSlide.elements[1].element.name = long
        }
        let model = await model(theme: file)
        let sheet = await openSheet(model)
        sheet.setLayout(Basic.regularLayoutID)
        #expect(sheet.layouts.first?.name == "A layout with a rather long name, really")
        #expect(row(sheet, verse1)?.boxes.last?.title.hasPrefix(long + " · 90 pt") == true)
    }

    @Test func aNameTheSheetOffersAlreadyIsRefusedOnAnyThemeFile() async throws {
        // `Basic theme`'s look-alike at another path: the built-in is offered because it fits,
        // so its name is in use there too, though the store doesn't know it.
        let copy = try harness.write(Basic.data(), as: "home/Documents/Themes/Copy/Theme")
        let model = await model(theme: copy)
        let sheet = await openSheet(model)
        #expect(sheet.presets == [StoredPreset.builtIns[0]])
        sheet.requestSaveAs()
        sheet.saveAs(name: " bibleverses regular ")
        #expect(sheet.problem == "A preset named \"bibleverses regular\" already exists for this theme")
        #expect(sheet.pendingName == " bibleverses regular ")
        #expect(store.presets(for: copy, languages: 1).isEmpty)
    }

    /// Nothing changes the list behind the open theme sheet, as behind the Export sheet:
    /// `Add Reference`, `Remove`, `Next Issue` and the list's keys are off, and an edit in
    /// progress is read when the sheet opens.
    @Test func whileTheThemeSheetIsOpenTheReviewListStaysAsItIs() async {
        let model = await model(theme: basicTheme)
        await model.read("Ин 3:16\nНечто 1:1")
        model.selection = model.entries[0].id
        model.beginEditing(model.entries[0].id)
        model.editText = "Ин 3:17"
        model.openThemeSheet()
        #expect(model.editingEntry == nil)
        #expect(model.entries[0].text == "Ин 3:17")
        #expect(model.themeSheet != nil)
        #expect(!model.canAddReference)
        #expect(!model.canRemoveSelection)
        #expect(!model.canGoToNextIssue)
        model.reviewFocus = .list
        model.removeSelection()
        model.nextIssue()
        for key in [ListKey.delete, .return, .digit(1)] {
            #expect(!model.handleListKey(key))
        }
        #expect(model.entries.count == 2)
        #expect(model.editingEntry == nil)
        model.closeThemeSheet()
        #expect(model.canAddReference && model.canRemoveSelection && model.canGoToNextIssue)
    }
}
