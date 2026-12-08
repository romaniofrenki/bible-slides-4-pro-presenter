@testable import BibleSlidesUI
import BibleSources
import Foundation
import SlidesCore
import TestSupport
import Testing

/// The Translations sheet's model (SRC-4, SRC-5), without any view: its sections and states, the
/// import step, `Remove…` and the numbering choice. Everything is written in the harness's
/// temporary folder; the Bibles and files are made up.
@MainActor
struct TranslationsSheetTests {
    let harness: Harness
    /// The models of the open sheets, kept for the test's length: a sheet holds its model weakly.
    let models = Recorder<AppModel>()

    init() throws {
        harness = try Harness()
    }

    func keep(_ model: AppModel) -> AppModel {
        models.record(model)
        return model
    }

    /// A made-up home, so the folders' shown paths are the same on every Mac.
    nonisolated static let home = URL(fileURLWithPath: "/Users/madeup", isDirectory: true)

    func model() async -> AppModel {
        keep(await harness.model())
    }

    func opened(_ model: AppModel) async throws -> TranslationsSheet {
        model.openTranslationsSheet()
        await model.settled()
        return try #require(model.translationsSheet)
    }

    func section(_ sheet: TranslationsSheet, _ title: String) throws -> TranslationsSheet.Section {
        try #require(sheet.sections.first { $0.title == title })
    }

    func row(_ sheet: TranslationsSheet, _ id: String) throws -> TranslationsSheet.Row {
        try #require(sheet.sections.flatMap(\.rows).first { $0.id == id })
    }

    /// A made-up installed Bible whose John 3 has the given texts.
    func installBible(_ name: String, as file: String, verses: Int = 20) throws {
        var bible = RVBibleFixture(books: [.init(43, "Иоанна", [.init(3, texts: (1...verses).map { "П 3:\($0)" })])])
        bible.metadata = (name, "MUI")
        try harness.install(bible, as: file)
    }

    /// A made-up translation file `new.json` outside the store, to import.
    @discardableResult
    func fileToImport(id: String = "new", as name: String = "new.json") throws -> URL {
        let data = madeUpTranslation(id, john: "John", proverbs: "Proverbs", tag: "N")
        return try harness.write(data.encoded(), as: "import/" + name)
    }

    // MARK: - Opening

    @Test func itOpensOverTheWindowAndListsAgain() async throws {
        let model = await model()
        #expect(model.canOpenTranslationsSheet)
        model.openTranslationsSheet()
        #expect(model.translationsSheet != nil)
        #expect(model.isListingTranslations, "the notes of a loaded Bible are read afresh")
        #expect(!model.canOpenTranslationsSheet, "one sheet at a time")
        #expect(!model.canOpenExport)
        await model.settled()
        model.closeTranslationsSheet()
        #expect(model.translationsSheet == nil)
        #expect(model.canOpenTranslationsSheet)
    }

    // MARK: - The sections

    @Test func theSectionsHoldEachSourceWithItsNumbering() async throws {
        let sheet = try await opened(await model())
        #expect(sheet.sections.map(\.title) == ["Bundled", "ProPresenter", "Imported"])

        let russian = try row(sheet, "russyn")
        #expect(russian.language == "ru")
        #expect(russian.numbering == "Synodal (rsc)")
        #expect(russian.numberingChoices.isEmpty, "a bundled translation's numbering is plain text")
        #expect(russian.removal == nil)
        #expect(try row(sheet, "kjv").numbering == "English (eng)")

        let imported = try section(sheet, "Imported")
        #expect(imported.rows.map(\.id) == ["broken", "one", "other", "two"])
        let other = try row(sheet, "other")
        #expect(other.numbering == "English (eng)")
        #expect(other.numberingChoices == [.init(scheme: "rsc", title: "Synodal (rsc)"), .init(scheme: "eng", title: "English (eng)")])
        #expect(other.warning == nil)
    }

    /// The line under a name: the abbreviation and the language, each only once it is known.
    @Test func aRowsDetailLineHoldsTheAbbreviationAndTheLanguage() async throws {
        let model = keep(AppModel(harness.dependencies()))
        model.openTranslationsSheet()
        let sheet = try #require(model.translationsSheet)
        #expect(try row(sheet, "russyn").detail == "", "the bundled rows are by name only until the listing ends")
        await model.settled()
        #expect(try row(sheet, "russyn").detail == "\(try row(sheet, "russyn").shortName) · ru")
        #expect(try row(sheet, "one").detail == "ru", "the abbreviation is the name again")
        #expect(try row(sheet, "broken").detail == "", "a file that can't be read is named after its file")
    }

    @Test func aFileThatCantBeReadShowsItsSentenceInsteadOfTheNumbering() async throws {
        let sheet = try await opened(await model())
        let broken = try row(sheet, "broken")
        #expect(broken.numbering == nil)
        #expect(broken.numberingChoices.isEmpty)
        #expect(broken.warning?.hasPrefix("\"broken.json\" isn't a translation file") == true)
    }

    @Test func theProPresenterSectionNamesTheFoldersItLookedIn() async throws {
        var dependencies = harness.dependencies()
        dependencies.home = Self.home
        dependencies.bibleFolders = [
            Self.home.appendingPathComponent("Library/Application Support/RenewedVision/RVBibles/v2", isDirectory: true),
            URL(fileURLWithPath: "/Library/Application Support/RenewedVision/RVBibles/v2", isDirectory: true),
        ]
        let model = keep(AppModel(dependencies))
        await model.settled()
        let sheet = try await opened(model)
        #expect(try section(sheet, "ProPresenter").folders == [
            "~/Library/Application Support/RenewedVision/RVBibles/v2",
            "/Library/Application Support/RenewedVision/RVBibles/v2",
        ])
        #expect(try section(sheet, "Bundled").folders.isEmpty)
    }

    @Test func noBibleInstalledSaysSo() async throws {
        let sheet = try await opened(await model())
        let installed = try section(sheet, "ProPresenter")
        #expect(installed.rows.isEmpty)
        #expect(installed.emptyText == "No Bibles are installed in ProPresenter on this Mac.")
        #expect(installed.listingText == nil)
    }

    @Test func theListingStillRunningShowsASpinnerLineAndNoEmptyText() async throws {
        let model = keep(AppModel(harness.dependencies()))
        model.openTranslationsSheet()
        let sheet = try #require(model.translationsSheet)
        #expect(model.isListingTranslations)
        var installed = try section(sheet, "ProPresenter")
        #expect(installed.listingText == "Looking for ProPresenter's Bibles…")
        #expect(installed.emptyText == nil)
        #expect(try section(sheet, "Bundled").rows.map(\.id) == ["kjv", "russyn"], "the bundled group shows from the start")

        await model.settled()
        installed = try section(sheet, "ProPresenter")
        #expect(installed.listingText == nil)
        #expect(installed.emptyText != nil)
    }

    @Test func anInstalledBibleThatCantBeReadShowsItsSentence() async throws {
        try harness.write(Data("not a zip".utf8), as: "home/Library/Application Support/RenewedVision/RVBibles/v2/bad.rvbible")
        let sheet = try await opened(await model())
        let bad = try row(sheet, "propresenter:bad")
        #expect(bad.warning == "\"bad.rvbible\" isn't a ProPresenter Bible file")
        #expect(bad.numbering == nil)
        #expect(try section(sheet, "ProPresenter").emptyText == nil)
    }

    @Test func anInstalledBibleHasANumberingPopUpAndNoNotesUntilItIsLoaded() async throws {
        try installBible("Made-up Installed", as: "made-up.rvbible")
        let sheet = try await opened(await model())
        let installed = try row(sheet, "propresenter:made-up")
        #expect(installed.name == "Made-up Installed")
        #expect(installed.shortName == "MUI")
        #expect(installed.numbering == "Synodal (rsc)")
        #expect(installed.numberingChoices.count == 2)
        #expect(installed.notes.isEmpty)
        #expect(installed.removal == nil)
    }

    @Test func aLoadedBibleShowsItsNotes() async throws {
        var bible = RVBibleFixture(books: [.init(43, "Иоанна", [.init(0, [(0, "\n")]), .init(3, texts: (1...20).map { "П 3:\($0)" })])])
        bible.metadata = ("Made-up Notes", "MUN")
        try harness.install(bible, as: "notes.rvbible")
        harness.preferences.set(["one", "propresenter:notes"], forKey: "translationIDs")
        let model = await model()
        #expect(model.problem == nil)
        let sheet = try await opened(model)
        #expect(try row(sheet, "propresenter:notes").notes == [
            "Иоанна 0 is left out: a chapter numbered 0", "Иоанна 1 is missing", "Иоанна 2 is missing",
        ])
        #expect(try row(sheet, "propresenter:notes").warning == nil)
    }

    /// The Bible was listed as available and failed when it was loaded: the problem bar says why,
    /// and the next listing, which the model asks for, offers it no more and shows the same sentence.
    @Test func aBibleThatFailedWhenLoadedIsUnavailableWithTheProblemBarsReason() async throws {
        var bible = RVBibleFixture(books: [.init(43, "Иоанна", [.init(1, [] as [(Int, String?)])])])
        bible.metadata = ("Made-up Empty", "MUE")
        try harness.install(bible, as: "empty.rvbible")
        let model = await model()
        #expect(model.translationGroups.flatMap(\.choices).map(\.id).contains("propresenter:empty"))

        model.language2ID = "propresenter:empty"
        await model.settled()
        let problem = try #require(model.problemNotice?.detail)
        #expect(problem == "\"Made-up Empty\" holds no verses")
        #expect(model.listedTranslations?.first { $0.id == "propresenter:empty" }?.state == .unavailable("\"Made-up Empty\" holds no verses"),
                "the failed load asked for a new listing")
        let sheet = try await opened(model)
        #expect(try row(sheet, "propresenter:empty").warning == problem)
        #expect(try row(sheet, "propresenter:empty").numbering == nil)
    }

    /// A made-up installed Bible that is listed as available and fails when it is loaded.
    func installEmptyBible() throws {
        var bible = RVBibleFixture(books: [.init(43, "Иоанна", [.init(1, [] as [(Int, String?)])])])
        bible.metadata = ("Made-up Empty", "MUE")
        try harness.install(bible, as: "empty.rvbible")
    }

    /// Language 2 can't be loaded: the list is planned in language 1 alone, the choice stays as it
    /// is, and the bar names the translation, with the catalog's reason under it.
    @Test func aLanguage2ThatCantBeLoadedIsLeftOutOfThePlan() async throws {
        try installEmptyBible()
        let model = await model()
        await model.read("Иоанна 3:16")
        model.language2ID = "propresenter:empty"
        await model.settled()
        #expect(model.problem == nil)
        #expect(model.groups.map(\.name) == ["Иоанна 3:16"])
        #expect(model.translations.map(\.id) == ["one"])
        #expect(model.language2ID == "propresenter:empty", "the choice stays")
        #expect(model.problemNotice == ProblemNotice(
            sentence: "Can't load the translation \"Made-up Empty\": showing language 1 only",
            detail: "\"Made-up Empty\" holds no verses", offersThemeChoice: false))

        model.undo()
        await model.settled()
        #expect(model.workspace.translationIDs == ["one"], "choosing it was the one step; leaving it out made none")
        #expect(model.problemNotice == nil)
    }

    /// Language 1 can't be loaded: that plan uses the default translation in its place; the choice
    /// stays as it is.
    @Test func aLanguage1ThatCantBeLoadedIsReplacedByTheDefaultForThePlan() async throws {
        try installEmptyBible()
        let model = await model()
        await model.read("Иоанна 3:16")
        model.setTranslations(["propresenter:empty", "two"], typedIn: "two")
        await model.settled()
        #expect(model.problem == nil)
        #expect(!model.groups.isEmpty)
        #expect(model.translations.map(\.id) == [AppModel.defaultTranslationID, "two"])
        #expect(model.workspace.translationIDs == ["propresenter:empty", "two"], "the choice stays")
        #expect(model.typedInChoiceID == "two")
        let fallback = try #require(BundledTranslations.names[AppModel.defaultTranslationID])
        #expect(model.problemNotice?.sentence == "Can't load the translation \"Made-up Empty\": using \"\(fallback)\" instead")
        #expect(model.problemNotice?.detail == "\"Made-up Empty\" holds no verses")
    }

    /// Language 1 can't be loaded and language 2 is the default already: one language is planned,
    /// and the bar says so rather than that the default stands in.
    @Test func aLanguage1ReplacedByTheLanguage2AlreadyChosenShowsOneLanguage() async throws {
        try installEmptyBible()
        let model = await model()
        await model.read("Иоанна 3:16")
        model.setTranslations(["propresenter:empty", AppModel.defaultTranslationID], typedIn: nil)
        await model.settled()
        #expect(model.problem == nil)
        #expect(model.translations.map(\.id) == [AppModel.defaultTranslationID])
        #expect(model.languageWasLeftOut)
        #expect(model.problemNotice == ProblemNotice(
            sentence: "Can't load the translation \"Made-up Empty\": showing \"Синодальный перевод\" only",
            detail: "\"Made-up Empty\" holds no verses", offersThemeChoice: false))
    }

    /// Neither language can be loaded: the bar names both, with both reasons, and one language is planned.
    @Test func bothLanguagesThatCantBeLoadedAreNamedTogether() async throws {
        try installEmptyBible()
        let model = await model()
        await model.read("Иоанна 3:16")
        model.setTranslations(["propresenter:empty", "broken"], typedIn: nil)
        await model.settled()
        #expect(model.problem == nil)
        #expect(model.translations.map(\.id) == [AppModel.defaultTranslationID])
        #expect(model.languageWasLeftOut)
        let notice = try #require(model.problemNotice)
        #expect(notice.sentence == "Can't load the translations \"Made-up Empty\" and \"broken\": showing \"Синодальный перевод\" only")
        #expect(notice.detail?.hasPrefix("\"Made-up Empty\" holds no verses; \"broken.json\"") == true)
    }

    /// The model with language 2 a Bible that failed when loaded, and its listing settled.
    func modelWithEmptyLanguage2() async throws -> AppModel {
        try installEmptyBible()
        let model = await model()
        await model.read("Иоанна 3:16")
        model.language2ID = "propresenter:empty"
        await model.settled()
        #expect(model.translations.map(\.id) == ["one"])
        return model
    }

    /// Two edits of the list that change no translation.
    func editTwice(_ model: AppModel) async {
        for _ in 0..<2 {
            model.setShowVerseNumbers(!model.workspace.job.showVerseNumbers)
            await model.settled()
        }
    }

    /// The Bible that failed is mended in ProPresenter's folder: the next listing finds its file
    /// changed, and the choice comes back as soon as it loads, without a relaunch; then no edit
    /// lists again.
    @Test func aBibleMendedAfterAFailedLoadComesBackWithTheNextListing() async throws {
        let model = try await modelWithEmptyLanguage2()
        try installBible("Made-up Empty", as: "empty.rvbible")
        _ = try await opened(model)
        model.closeTranslationsSheet()
        await model.settled()
        #expect(model.translations.map(\.id) == ["one", "propresenter:empty"])
        #expect(model.problemNotice == nil)

        let listings = model.listingGeneration
        await editTwice(model)
        #expect(model.listingGeneration == listings)
    }

    /// The file changes but still can't be loaded: it is tried once more, listed unavailable
    /// again, and edits list nothing more.
    @Test func aBibleChangedButStillBrokenIsRelistedOnlyOnce() async throws {
        let model = try await modelWithEmptyLanguage2()
        var bible = RVBibleFixture(books: [.init(43, "Иоанна", [.init(1, [] as [(Int, String?)]), .init(2, [] as [(Int, String?)])])])
        bible.metadata = ("Made-up Empty", "MUE")
        try harness.install(bible, as: "empty.rvbible")
        _ = try await opened(model)
        model.closeTranslationsSheet()
        await model.settled()
        #expect(model.translations.map(\.id) == ["one"])
        #expect(model.listedTranslations?.first { $0.id == "propresenter:empty" }?.state != .available)

        let listings = model.listingGeneration
        await editTwice(model)
        #expect(model.listingGeneration == listings)
        #expect(model.problemNotice?.detail == "\"Made-up Empty\" holds no verses")
    }

    /// A load that fails on a source the listing already shows as unavailable asks for no new
    /// listing: every edit of a list that uses it would read every source again.
    @Test func aFailedLoadOfASourceListedUnavailableListsNoMore() async throws {
        harness.preferences.set(["one", "broken"], forKey: "translationIDs")
        let model = await model()
        #expect(model.problemNotice != nil)
        #expect(model.listedTranslations?.first { $0.id == "broken" }?.state != .available)
        let listings = model.listingGeneration

        model.setShowVerseNumbers(!model.workspace.job.showVerseNumbers)
        await model.settled()
        model.setShowVerseNumbers(!model.workspace.job.showVerseNumbers)
        await model.settled()
        #expect(model.problemNotice != nil)
        #expect(model.listingGeneration == listings)
    }

    @Test func nothingImportedShowsOnlyImport() async throws {
        for id in harness.store.importedIDs() { try harness.store.removeImported(id) }
        let sheet = try await opened(await model())
        #expect(try section(sheet, "Imported").rows.isEmpty)
        #expect(sheet.canImport)
        #expect(sheet.importRefusal == nil)
    }

    @Test func theAppsFolderRefusedGivesItsSentenceAndSwitchesImportOff() async throws {
        var dependencies = harness.dependencies()
        dependencies.translationsProblem = "Refused: \"Translations\" would be inside ~/Library/Application Support/RenewedVision"
        let model = keep(AppModel(dependencies))
        await model.settled()
        let sheet = try await opened(model)
        #expect(sheet.storeProblem == dependencies.translationsProblem)
        #expect(!sheet.canImport)
        sheet.importFile(try fileToImport())
        await model.settled()
        #expect(sheet.importStep == nil, "no step while the folder is refused")
    }

    // MARK: - Importing

    @Test func aFileThatCanBeReadTurnsTheSheetIntoTheImportStep() async throws {
        let model = await model()
        let sheet = try await opened(model)
        let file = try fileToImport()
        sheet.importFile(file)
        await model.settled()
        let step = try #require(sheet.importStep)
        #expect(sheet.importRefusal == nil)
        #expect(step.summary == "2 books, 13 chapters, 242 verses")
        #expect([step.id, step.name, step.shortName, step.language, step.scheme] == ["new", "new", "new", "ru", "rsc"])
        #expect(step.problem == nil)
        #expect(step.canAdd)
        #expect(!sheet.canImport, "one step at a time")
        #expect(harness.store.importedIDs() == ["broken", "one", "other", "two"], "nothing is written until Add")
    }

    @Test func theSummaryCountsWithThousandsAndSingulars() async throws {
        let data = TranslationData(
            info: TranslationInfo(id: "big", name: "Big", shortName: "B", language: "en", numbering: Numbering(scheme: "eng", corrections: [])),
            books: [.init(code: "PSA", name: "Psalms", chapters: (1...150).map { _ in [nil] + (1...10).map { "T \($0)" } })])
        let file = try harness.write(data.encoded(), as: "import/big.json")
        let model = await model()
        let sheet = try await opened(model)
        sheet.importFile(file)
        await model.settled()
        #expect(sheet.importStep?.summary == "1 book, 150 chapters, 1,500 verses")
    }

    @Test func aFileThatCantBeReadIsOneSentenceUnderImport() async throws {
        let notes = try harness.write(Data("x".utf8), as: "import/notes.txt")
        let model = await model()
        let sheet = try await opened(model)
        sheet.importFile(notes)
        await model.settled()
        #expect(sheet.importStep == nil)
        #expect(sheet.importRefusal == "\"notes.txt\" isn't a translation file (.json), a folder of USFM files or a ZIP of them")
        #expect(sheet.canImport)
        // A file that can be read takes the sentence away.
        sheet.importFile(try fileToImport())
        await model.settled()
        #expect(sheet.importRefusal == nil)
    }

    @Test func aDraftWhoseFieldBreaksARuleTurnsAddOffAndSaysWhich() async throws {
        let model = await model()
        let sheet = try await opened(model)
        sheet.importFile(try fileToImport())
        await model.settled()
        let step = try #require(sheet.importStep)

        step.id = "Bad ID"
        #expect(step.problem == "The ID \"Bad ID\" can only have lowercase letters, digits and \"-\"")
        #expect(!step.canAdd)
        step.id = "new"
        step.name = "  "
        #expect(step.problem == "The name is empty")
        step.name = "New"
        step.shortName = ""
        #expect(step.problem == "The abbreviation is empty")
        step.shortName = "NEW"
        step.language = ""
        #expect(step.problem == "The language is empty")
        step.language = "ru"
        #expect(step.problem == nil)
        #expect(step.canAdd)
    }

    @Test func anIDAlreadyUsedTurnsAddOff() async throws {
        let model = await model()
        let sheet = try await opened(model)
        sheet.importFile(try fileToImport(id: "one"))
        await model.settled()
        let step = try #require(sheet.importStep)
        #expect(step.problem == "The ID \"one\" is already used by another translation")
        #expect(!step.canAdd)
        sheet.addImport()
        await model.settled()
        #expect(sheet.importStep != nil, "Add does nothing while it is off")
        step.id = "bundled"
        #expect(step.canAdd)
        step.id = "russyn"
        #expect(!step.canAdd, "a bundled translation's ID is used too")
    }

    /// Add keeps the translation, goes back to the list with its row selected, and offers it in the
    /// pickers at once; the list isn't planned again and nothing is an undo step.
    @Test func addKeepsTheTranslationAndSelectsItsRow() async throws {
        let model = await model()
        await model.read("Иоанна 3:16")
        let sheet = try await opened(model)
        let plans = model.planCount
        sheet.importFile(try fileToImport())
        await model.settled()
        let step = try #require(sheet.importStep)
        step.name = "A New One"
        step.shortName = "ANO"
        step.scheme = "eng"

        sheet.addImport()
        await model.settled()
        #expect(sheet.importStep == nil)
        #expect(sheet.selectedID == "new")
        let added = try row(sheet, "new")
        #expect(added.name == "A New One")
        #expect(added.shortName == "ANO")
        #expect(added.numbering == "English (eng)")
        #expect(added.removal == .allowed)
        #expect(harness.store.importedIDs().contains("new"))
        #expect(try harness.store.imported("new").info.numbering.scheme == "eng")
        #expect(model.translationGroups.last?.choices.contains(TranslationChoice(id: "new", name: "A New One")) == true)
        #expect(model.planCount == plans, "the list doesn't use it")
        #expect(!model.canUndo)
    }

    @Test func theStoreRefusingTheWriteIsASentenceOnTheStepAndTheStepStays() async throws {
        let model = await model()
        let sheet = try await opened(model)
        sheet.importFile(try fileToImport())
        await model.settled()
        let step = try #require(sheet.importStep)
        // The folder `imported` is a file, so nothing can be written in it.
        let imported = harness.folder.appendingPathComponent("Translations/imported")
        try FileManager.default.removeItem(at: imported)
        try Data().write(to: imported)

        sheet.addImport()
        await model.settled()
        #expect(sheet.importStep === step)
        #expect(step.refusal?.contains("new.json") == true)
        #expect(sheet.selectedID == nil)
    }

    /// While `Add` runs, `Cancel`, `Done` and ⎋ are off and do nothing: the store's answer always
    /// lands on the step the operator sees.
    @Test func cancelAndCloseAreOffWhileAddRuns() async throws {
        let model = await model()
        let sheet = try await opened(model)
        #expect(sheet.canClose)
        sheet.importFile(try fileToImport())
        await model.settled()
        let step = try #require(sheet.importStep)
        #expect(sheet.canClose, "the step can be cancelled before Add")
        // The folder `imported` is a file, so the store refuses the write.
        let imported = harness.folder.appendingPathComponent("Translations/imported")
        try FileManager.default.removeItem(at: imported)
        try Data().write(to: imported)

        sheet.addImport()
        #expect(step.isAdding)
        #expect(!sheet.canClose)
        sheet.cancelImport()
        model.closeTranslationsSheet()
        #expect(sheet.importStep === step, "Cancel does nothing while Add runs")
        #expect(model.translationsSheet === sheet, "Done and ⎋ do nothing while Add runs")

        await model.settled()
        #expect(step.refusal != nil, "the refusal is on the step in view")
        #expect(sheet.canClose)
    }

    @Test func closingTheSheetDuringTheImportStepDropsTheDraftAndWritesNothing() async throws {
        let model = await model()
        let sheet = try await opened(model)
        let before = harness.store.importedIDs()
        sheet.importFile(try fileToImport())
        await model.settled()
        #expect(sheet.importStep != nil)

        model.closeTranslationsSheet()
        await model.settled()
        #expect(model.translationsSheet == nil)
        #expect(harness.store.importedIDs() == before)
        #expect(sheet.importStep == nil)
        sheet.addImport()
        await model.settled()
        #expect(harness.store.importedIDs() == before, "a closed sheet adds nothing")
    }

    @Test func aFileReadAfterTheSheetClosedGivesNoStep() async throws {
        let model = await model()
        let sheet = try await opened(model)
        sheet.importFile(try fileToImport())
        model.closeTranslationsSheet()
        await model.settled()
        #expect(sheet.importStep == nil)
        #expect(model.translationsSheet == nil)
    }

    @Test func cancelDropsTheDraftAndKeepsTheSheet() async throws {
        let model = await model()
        let sheet = try await opened(model)
        sheet.importFile(try fileToImport())
        await model.settled()
        sheet.cancelImport()
        #expect(sheet.importStep == nil)
        #expect(model.translationsSheet === sheet)
        #expect(sheet.canImport)
    }

    /// A listing after the first never takes a chosen translation away: a file that went meanwhile
    /// is the plan's problem, not a fallback.
    @Test func aLaterListingNeverChangesTheChoices() async throws {
        let model = await model()
        model.language2ID = "two"
        await model.settled()
        try harness.store.removeImported("two")
        _ = try await opened(model)
        #expect(model.language2ID == "two")
        #expect(model.fallbackNotice == nil)
    }

    // MARK: - Removing

    @Test func removeIsOffForATranslationTheListUses() async throws {
        harness.preferences.set(["one", "two"], forKey: "translationIDs")
        let model = await model()
        let sheet = try await opened(model)
        #expect(try row(sheet, "one").removal == .off(help: "The list uses this translation"))
        #expect(try row(sheet, "two").removal == .off(help: "The list uses this translation"))
        #expect(try row(sheet, "other").removal == .allowed)
        sheet.requestRemoval(of: "one")
        #expect(sheet.pendingRemoval == nil)

        model.language2ID = nil
        await model.settled()
        #expect(try row(sheet, "two").removal == .allowed)
        #expect(try row(sheet, "one").removal != .allowed)
    }

    @Test func removeAsksFirstAndCancelKeepsTheFile() async throws {
        let model = await model()
        let sheet = try await opened(model)
        sheet.requestRemoval(of: "other")
        #expect(sheet.pendingRemoval == .init(id: "other", title: "Remove \"other\"?", message: "Its file is deleted from the app's folder."))
        #expect(harness.store.importedIDs().contains("other"))
        sheet.cancelRemoval()
        #expect(sheet.pendingRemoval == nil)
        #expect(harness.store.importedIDs().contains("other"))
    }

    @Test func confirmingDeletesTheFileAndTheRowGoes() async throws {
        let model = await model()
        let sheet = try await opened(model)
        sheet.requestRemoval(of: "other")
        sheet.confirmRemoval()
        await model.settled()
        #expect(sheet.pendingRemoval == nil)
        #expect(!harness.store.importedIDs().contains("other"))
        #expect(try section(sheet, "Imported").rows.map(\.id) == ["broken", "one", "two"])
        #expect(!model.translationGroups.flatMap(\.choices).map(\.id).contains("other"))
        #expect(!model.canUndo)
        #expect(sheet.failure == nil)
    }

    /// Undo onto a step that named a translation removed since falls back as a remembered choice
    /// the catalog doesn't find does: the default, with the notice, and no plan of the removed ID.
    @Test func undoNeverBringsBackARemovedTranslation() async throws {
        let model = await model()
        await model.read("Иоанна 3:16")
        model.language2ID = "other"
        await model.settled()
        model.language2ID = "two"
        await model.settled()
        let sheet = try await opened(model)
        sheet.requestRemoval(of: "other")
        sheet.confirmRemoval()
        await model.settled()
        model.closeTranslationsSheet()

        model.undo()
        await model.settled()
        #expect(model.workspace.translationIDs == [AppModel.defaultTranslationID])
        #expect(model.fallbackNotice?.hasPrefix("Can't find the translation \"other\"") == true)
        #expect(model.problem == nil)
        #expect(model.canRedo)

        model.redo()
        await model.settled()
        #expect(model.workspace.translationIDs == ["one", "two"], "redo goes back to the step undone")
        #expect(model.fallbackNotice == nil, "the notice describes the step shown, which falls back no more")
        #expect(model.problemNotice == nil)
        model.undo()
        await model.settled()
        #expect(model.workspace.translationIDs == [AppModel.defaultTranslationID], "and undo falls back again")
    }

    @Test func aBrokenFileCanBeRemovedToo() async throws {
        let sheet = try await opened(await model())
        #expect(try row(sheet, "broken").removal == .allowed)
    }

    @Test func aRemovalThatFailsIsASentenceOnTheSheet() async throws {
        let model = await model()
        let sheet = try await opened(model)
        sheet.requestRemoval(of: "other")
        try harness.store.removeImported("other")
        sheet.confirmRemoval()
        await model.settled()
        #expect(sheet.failure == "No translation \"other\"")
        #expect(sheet.pendingRemoval == nil)
    }

    /// Removing and importing the same ID again: the planner's memory of the first is dropped, so
    /// the next plan loads the new file.
    @Test func removingAndImportingAgainReloadsTheTranslation() async throws {
        let model = await model()
        await model.read("Иоанна 3:16")
        model.language2ID = "two"
        await model.settled()
        #expect(model.firstSlideText.contains("J 3:16"))
        model.language2ID = nil
        await model.settled()

        let sheet = try await opened(model)
        sheet.requestRemoval(of: "two")
        sheet.confirmRemoval()
        await model.settled()
        let again = madeUpTranslation("two", john: "John", proverbs: "Proverbs", tag: "R")
        sheet.importFile(try harness.write(again.encoded(), as: "import/two.json"))
        await model.settled()
        sheet.addImport()
        await model.settled()
        model.closeTranslationsSheet()

        model.language2ID = "two"
        await model.settled()
        #expect(model.problem == nil)
        let texts = model.firstSlideText
        #expect(texts.contains("R 3:16"))
        #expect(!texts.contains("J 3:16"))
    }

    // MARK: - The numbering

    @Test func aNumberingChosenForATranslationTheListUsesReplansOnceAndIsNotUndone() async throws {
        let model = await model()
        await model.read("Иоанна 3:16")
        model.language2ID = "other"
        await model.settled()
        let sheet = try await opened(model)
        let plans = model.planCount
        let undoable = model.canUndo

        sheet.setNumbering("rsc", for: "other")
        await model.settled()
        #expect(model.planCount == plans + 1)
        #expect(try row(sheet, "other").numbering == "Synodal (rsc)")
        #expect(try harness.store.imported("other").info.numbering.scheme == "rsc")
        #expect(model.translations.map(\.numbering.scheme) == ["rsc", "rsc"], "the plan loaded the translation afresh")
        #expect(model.canUndo == undoable)
        #expect(sheet.failure == nil)
    }

    @Test func aNumberingChosenForOneTheListDoesntUseReplansNothing() async throws {
        let model = await model()
        let sheet = try await opened(model)
        let plans = model.planCount

        sheet.setNumbering("rsc", for: "other")
        await model.settled()
        #expect(model.planCount == plans)
        #expect(try row(sheet, "other").numbering == "Synodal (rsc)")
    }

    @Test func anInstalledBiblesNumberingIsKeptInTheStore() async throws {
        try installBible("Made-up Installed", as: "made-up.rvbible")
        let model = await model()
        let sheet = try await opened(model)
        sheet.setNumbering("eng", for: "propresenter:made-up")
        await model.settled()
        #expect(harness.store.scheme(for: "propresenter:made-up") == "eng")
        #expect(try row(sheet, "propresenter:made-up").numbering == "English (eng)")
    }

    @Test func aNumberingTheCatalogRefusesIsASentenceOnTheSheet() async throws {
        let model = await model()
        let sheet = try await opened(model)
        sheet.setNumbering("rsc", for: "kjv")
        await model.settled()
        #expect(sheet.failure == "The numbering of \"King James Version\" is fixed: it comes with the app")
    }

    // MARK: - The planner's memory

    @Test func theLoadedTranslationsAreForgottenOnRequest() async throws {
        let model = await model()
        await model.read("Иоанна 3:16")
        let first = model.translations.first
        let changed = madeUpTranslation("one", john: "Иоанна", proverbs: "Притчи", tag: "Z")
        try harness.importTranslation(changed)
        model.replan()
        await model.settled()
        #expect(model.firstSlideText.contains("И 3:16"), "kept in memory")

        model.forgetTranslation("one")
        model.replan()
        await model.settled()
        #expect(model.firstSlideText.contains("Z 3:16"))
        #expect(first?.id == "one")
    }
}

private extension AppModel {
    /// The words of the first slide's boxes, in no order.
    var firstSlideText: String {
        groups.first?.slides.first?.boxes.values.flatMap { $0.text.segments.map(\.text) }.joined(separator: " ") ?? ""
    }
}
