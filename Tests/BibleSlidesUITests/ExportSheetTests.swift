import BibleSlidesUI
import Foundation
import ProPresenterFormat
import ProPresenterSchema
import SlidesCore
import SwiftProtobuf
import TestSupport
import Testing

/// The Export sheet's model, without any view. Files are written only into the harness's
/// temporary folder; ProPresenter's folders are those of a made-up home inside it.
@MainActor
struct ExportSheetTests {
    let harness: Harness
    /// A made-up home with the two per-user ProPresenter folders.
    let home: URL
    /// Every folder Finder was asked to show a file in.
    let finder = Recorder<URL>()
    /// The models of the open sheets, kept for the test's length: the model owns its sheet.
    let models = Recorder<AppModel>()

    init() throws {
        harness = try Harness()
        home = harness.folder.appendingPathComponent("Home", isDirectory: true)
        for folder in ["Documents/ProPresenter", "Library/Application Support/RenewedVision"] {
            try FileManager.default.createDirectory(at: home.appendingPathComponent(folder), withIntermediateDirectories: true)
        }
    }

    /// 7 December 2026, 10:00 here.
    nonisolated static let sunday = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 10))!

    /// A model in the workspace with `list` read, over the made-up home, the fixed clock, a
    /// recording Finder and the given version check and writer.
    func model(_ list: String? = nil, measurer: any Measurer = fakeMeasurer, exportFolder: URL? = nil,
               version: ProPresenterVersion.Check = .matches,
               presentationData: ((Deck, ProThemeFile) throws -> Data)? = nil) async -> AppModel {
        var dependencies = harness.dependencies(measurer: measurer)
        if let exportFolder { dependencies.exportFolder = exportFolder }
        dependencies.exporting.home = home
        dependencies.exporting.now = { Self.sunday }
        dependencies.exporting.installedVersion = { version }
        let finder = finder
        dependencies.exporting.showInFinder = { finder.record($0) }
        if let presentationData { dependencies.exporting.presentationData = presentationData }
        let model = AppModel(dependencies)
        await model.settled()
        if let list { await model.read(list) }
        return model
    }

    func openSheet(_ model: AppModel) throws -> ExportSheet {
        models.record(model)
        model.openExport()
        return try #require(model.exportSheet)
    }

    func contents(of folder: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).sorted()
    }

    // MARK: - Opening and closing

    @Test func opensOnlyInTheWorkspaceAndCloses() async throws {
        let model = await model()
        #expect(!model.canOpenExport)
        model.openExport()
        #expect(model.exportSheet == nil)

        await model.read("Ин 3:16")
        #expect(model.canOpenExport)
        model.openExport()
        #expect(model.exportSheet != nil)
        model.closeExport()
        #expect(model.exportSheet == nil)
    }

    @Test func theDefaultNameIsBibleVersesAndTheDateAndTheFolderTheDefaultOne() async throws {
        let sheet = try openSheet(await model("Ин 3:16"))
        #expect(sheet.name == "Bible Verses 2026-12-07")
        #expect(sheet.fileName == "Bible Verses 2026-12-07.pro")
        #expect(sheet.folder == harness.exportFolder)
    }

    @Test func theFolderIsTheRememberedOne() async throws {
        let remembered = harness.folder.appendingPathComponent("Remembered", isDirectory: true)
        harness.preferences.set(remembered.path, forKey: "exportFolder")
        let sheet = try openSheet(await model("Ин 3:16"))
        #expect(sheet.folder.standardizedFileURL == remembered.standardizedFileURL)
    }

    @Test func theSummarySaysHowManyGroupsAndSlides() async throws {
        let model = await model("Ин 3:16-18\nПритчи 9:1")
        #expect(try openSheet(model).summary == "2 groups, 3 slides")
        await model.read("Ин 3:16")
        #expect(try openSheet(model).summary == "1 group, 1 slide")
    }

    // MARK: - The version line (PL-3)

    @Test func theVersionLineIsTheCoresSentenceAndWarnsWhenTheInstalledOneDiffers() async throws {
        let other = ProPresenterVersion(major: 21, minor: 3, patch: 0, build: "1")
        for check: ProPresenterVersion.Check in [.matches, .notInstalled, .differs(installed: other)] {
            let sheet = try openSheet(await model("Ин 3:16", version: check))
            #expect(sheet.versionLine == check.sentence.prefix(1).uppercased() + check.sentence.dropFirst())
            #expect(sheet.versionLine.contains("ProPresenter \(ProPresenterVersion.target)"))
            #expect(sheet.versionWarning == (check == .differs(installed: other)))
        }
    }

    // MARK: - What needs a look; leaving entries out (review focus 4)

    @Test func entriesNotReadOrFailedNeedALookWithTheirSentence() async throws {
        let model = await model("Ин 3:16\nНечто 1:1\nИн 9:1")
        let sheet = try openSheet(model)
        let rows = model.reviewRows
        #expect(sheet.needsALook.map(\.place) == [.entry(rows[1].id), .entry(rows[2].id)])
        #expect(sheet.needsALook.map(\.text) == ["Нечто 1:1", "Ин 9:1"])
        #expect(sheet.needsALook.map(\.sentence) == [rows[1].result, rows[2].result].compactMap { $0 })
    }

    @Test func savingIsOffUntilTheTickIsSetWhenEntriesWouldBeLeftOut() async throws {
        let sheet = try openSheet(await model("Ин 3:16\nНечто 1:1"))
        #expect(sheet.asksToLeaveOut)
        #expect(!sheet.canSave)
        sheet.save()
        #expect(sheet.saved == nil)
        #expect(contents(of: harness.exportFolder).isEmpty)

        sheet.leaveOutConfirmed = true
        #expect(sheet.canSave)
        sheet.save()
        #expect(sheet.saved != nil)
    }

    @Test func withNoEntryLeftOutTheTickIsNotAsked() async throws {
        let sheet = try openSheet(await model("Ин 3:16"))
        #expect(!sheet.asksToLeaveOut)
        #expect(sheet.needsALook.isEmpty)
        #expect(sheet.nothingToExport == nil)
        #expect(sheet.canSave)
    }

    @Test func withNothingToExportTheSheetSaysSoAndSavingIsOff() async throws {
        let model = await model("Нечто 1:1\nИн 9:1")
        let sheet = try openSheet(model)
        #expect(sheet.nothingToExport == "Nothing to export: no entry of the list gives slides")
        #expect(sheet.summary == nil)
        sheet.leaveOutConfirmed = true
        #expect(!sheet.canSave)
        sheet.save()
        #expect(sheet.saved == nil)
        #expect(contents(of: harness.exportFolder).isEmpty)
    }

    @Test func withAThemeThatCantBeReadThereIsNothingToExport() async throws {
        let model = await model("Ин 3:16")
        model.chooseThemeFile(harness.folder.appendingPathComponent("missing/Theme"))
        await model.settled()
        let sheet = try openSheet(model)
        // The problem bar's own sentence, not the one about the entries.
        #expect(sheet.nothingToExport == "Can't find the theme file \"Theme\"")
        #expect(sheet.nothingToExport == model.problemNotice?.sentence)
        #expect(sheet.summary == nil)
        #expect(!sheet.canSave)
    }

    @Test func savingWaitsForTheNewestPlanAndWritesIt() async throws {
        let gate = GateMeasurer(blockingOn: "И 4:")
        let model = await model("Ин 3:16", measurer: gate)
        model.add("Ин 4:1", after: nil)
        let sheet = try openSheet(model)
        #expect(model.isPlanning)
        #expect(!sheet.canSave)
        gate.open()
        await model.settled()
        #expect(sheet.summary == "2 groups, 2 slides")
        #expect(sheet.canSave)
    }

    @Test func slidesThatOverflowNeedALookWithTheirLabel() async throws {
        // Reference boxes of 3 characters: every slide's reference overflows.
        let tiny = FakeMeasurer(charactersPerLine: 10, linesPerBox: 2, perBoxName: [
            "Reference": (3, 1), "reference_main": (3, 1), "reference_de": (3, 1),
        ])
        let model = await model("Ин 3:16-18\nНечто 1:1", measurer: tiny)
        let sheet = try openSheet(model)
        let entry = try #require(model.groups.first?.entryID)
        let labels = model.groups[0].slides.map(\.label)
        #expect(model.groups[0].slides.allSatisfy { $0.issues.contains { $0.kind == .overflow } })
        let slides = sheet.needsALook.filter { if case .slide = $0.place { true } else { false } }
        #expect(slides.map(\.place) == [.slide(entry: entry, index: 0), .slide(entry: entry, index: 1)])
        #expect(slides.map(\.text) == labels)
        // The slide's own mark in words, naming the box by its role as the large slide does, never
        // by the theme's box name.
        let marks = (0..<2).map { index in
            model.preview.slide(PreviewSlide.ID(entry: entry, index: index))!.marks.marks.first { $0.issue == .overflow }!.label
        }
        #expect(slides.map(\.sentence) == marks)
        #expect(slides.allSatisfy { $0.sentence.hasPrefix("Reference box: overflow, ") })
        #expect(slides.allSatisfy { $0.help == "Show this slide in the preview" })
        #expect(sheet.needsALook.first?.help == "Show this entry in the list")
        // Overflowing slides don't stop saving: only the entry left out asks for the tick.
        sheet.leaveOutConfirmed = true
        #expect(sheet.canSave)
    }

    @Test func goingToAnEntryClosesTheSheetAndSelectsIt() async throws {
        let model = await model("Ин 3:16\nНечто 1:1")
        let sheet = try openSheet(model)
        let item = try #require(sheet.needsALook.first)
        model.goTo(item)
        #expect(model.exportSheet == nil)
        #expect(model.selection == model.entries[1].id)
    }

    @Test func goingToASlideClosesTheSheetAndSelectsItsEntryAndTheSlide() async throws {
        let tiny = FakeMeasurer(charactersPerLine: 10, linesPerBox: 2, perBoxName: [
            "Reference": (3, 1), "reference_main": (3, 1), "reference_de": (3, 1),
        ])
        let model = await model("Ин 3:16-18", measurer: tiny)
        let sheet = try openSheet(model)
        let item = try #require(sheet.needsALook.last)
        model.goTo(item)
        #expect(model.exportSheet == nil)
        #expect(model.selection == model.entries[0].id)
        #expect(model.preview.selectedSlide == PreviewSlide.ID(entry: model.entries[0].id, index: 1))
    }

    /// With two languages the sentence names the box's language, as the slide's mark does.
    @Test func anOverflowWithTwoLanguagesNamesTheBoxsLanguage() async throws {
        let tiny = FakeMeasurer(charactersPerLine: 10, linesPerBox: 2, perBoxName: [
            "Reference": (3, 1), "reference_main": (3, 1), "reference_de": (3, 1),
        ])
        let model = await model(measurer: tiny)
        model.setTranslations(["one", "two"], typedIn: nil)
        await model.read("Ин 3:16")
        let sheet = try openSheet(model)
        let item = try #require(sheet.needsALook.first)
        #expect(item.sentence.hasPrefix("Language 1 reference box: overflow, "))
    }

    /// `A sentence`: the app's capitalization of the core's sentences.
    static func capitalized(_ sentence: String) -> String {
        sentence.prefix(1).uppercased() + sentence.dropFirst()
    }

    // MARK: - A translation left out of the plan

    /// A made-up installed Bible that is listed as available and fails when it is loaded.
    func installEmptyBible() throws {
        var bible = RVBibleFixture(books: [.init(43, "Иоанна", [.init(1, [] as [(Int, String?)])])])
        bible.metadata = ("Made-up Empty", "MUE")
        try harness.install(bible, as: "empty.rvbible")
    }

    /// Language 2 can't be loaded: the file holds language 1 only. The sheet says so first among
    /// the warnings (after the entries left out), the summary says it, and Save is not held.
    @Test func aLanguage2LeftOutIsTheFirstWarningAndHoldsNothing() async throws {
        try installEmptyBible()
        let model = await model("Ин 3:16\nНечто 1:1")
        model.language2ID = "propresenter:empty"
        await model.settled()
        let sheet = try openSheet(model)
        let first = try #require(sheet.warningItems.first)
        #expect(first.text == "Language 2 \"Made-up Empty\"")
        #expect(first.sentence == "Can't be loaded: the file holds language 1 only")
        #expect(first.place == .translations)
        #expect(sheet.leftOutItems.count == 1, "the entry not read, which the tick leaves out")
        #expect(sheet.needsALook == sheet.leftOutItems + sheet.warningItems, "the entries come first")
        #expect(sheet.summary?.hasSuffix(" · one language") == true)

        let onlyThat = try openSheet(await modelWithEmptyLanguage2("Ин 3:16"))
        #expect(onlyThat.needsALook.map(\.place) == [.translations])
        #expect(!onlyThat.asksToLeaveOut)
        #expect(onlyThat.saveHold == nil, "it doesn't block Save")
        #expect(onlyThat.canSave)
    }

    func modelWithEmptyLanguage2(_ list: String) async throws -> AppModel {
        let model = await model(list)
        model.language2ID = "propresenter:empty"
        await model.settled()
        return model
    }

    /// Language 1 can't be loaded: the file uses the default translation in its place.
    @Test func aLanguage1ReplacedIsSaidWithTheTranslationUsedInItsPlace() async throws {
        try installEmptyBible()
        let model = await model("Ин 3:16")
        model.language1ID = "propresenter:empty"
        await model.settled()
        let sheet = try openSheet(model)
        let item = try #require(sheet.needsALook.first)
        #expect(sheet.needsALook.count == 1)
        #expect(item.text == "Language 1 \"Made-up Empty\"")
        #expect(item.sentence == "Can't be loaded: the file uses \"Синодальный перевод\" in place of \"Made-up Empty\"")
        #expect(item.place == .translations)
        #expect(sheet.summary?.contains("one language") == false, "one language was chosen and one is written")
    }

    /// Language 1 can't be loaded and language 2 is the default already: one language is written,
    /// and the item and the summary say so.
    @Test func aLanguage1ReplacedByTheLanguage2AlreadyChosenWritesOneLanguage() async throws {
        try installEmptyBible()
        let model = await model("Ин 3:16")
        model.setTranslations(["propresenter:empty", BundledTranslations.ids[0]], typedIn: nil)
        await model.settled()
        let sheet = try openSheet(model)
        #expect(sheet.needsALook.map(\.text) == ["Language 1 \"Made-up Empty\""])
        #expect(sheet.needsALook.first?.sentence == "Can't be loaded: the file holds \"Синодальный перевод\" only")
        #expect(sheet.summary?.hasSuffix(" · one language") == true)
    }

    /// Both languages can't be loaded: each is an item, in language order, and one language is written.
    @Test func bothLanguagesThatCantBeLoadedAreEachAnItem() async throws {
        try installEmptyBible()
        let model = await model("Ин 3:16")
        model.setTranslations(["propresenter:empty", "broken"], typedIn: nil)
        await model.settled()
        let sheet = try openSheet(model)
        #expect(sheet.needsALook.map(\.text) == ["Language 1 \"Made-up Empty\"", "Language 2 \"broken\""])
        #expect(sheet.needsALook.map(\.sentence) == [
            "Can't be loaded: the file uses \"Синодальный перевод\" in place of \"Made-up Empty\"",
            "Can't be loaded: the file holds language 1 only",
        ])
        #expect(sheet.needsALook.allSatisfy { $0.place == .translations })
        #expect(sheet.summary?.hasSuffix(" · one language") == true)
    }

    @Test func nothingLeftOutSaysNothingOfIt() async throws {
        let sheet = try openSheet(await model("Ин 3:16"))
        #expect(sheet.needsALook.isEmpty)
        #expect(sheet.summary == "1 group, 1 slide")
    }

    /// Its place is the inspector's Translations: the sheet closes and the inspector opens.
    @Test func goingToItOpensTheInspectorAndClosesTheSheet() async throws {
        try installEmptyBible()
        let model = try await modelWithEmptyLanguage2("Ин 3:16")
        // Open at launch (E13): closed first, to see it open.
        model.inspectorIsOpen = false
        let sheet = try openSheet(model)
        #expect(!model.inspectorIsOpen)
        model.goTo(try #require(sheet.needsALook.first))
        #expect(model.exportSheet == nil)
        #expect(model.inspectorIsOpen)
    }

    // MARK: - Saving

    @Test func savingWritesTheValidatedFileWithTheDecksGroupsAndTheSheetsName() async throws {
        let model = await model("Ин 3:16-18\nПритчи 9:1")
        let sheet = try openSheet(model)
        sheet.name = "Sunday"
        sheet.save()
        let file = harness.exportFolder.appendingPathComponent("Sunday.pro")
        #expect(sheet.saved == file)
        #expect(sheet.failure == nil)
        #expect(!sheet.canSave)
        #expect(model.exportSheet === sheet)

        let data = try Data(contentsOf: file)
        let theme = try #require(model.theme)
        #expect(ProPresentationFile.issues(in: data, themeFile: theme).isEmpty)
        let presentation = try RVData_Presentation(serializedBytes: data)
        #expect(presentation.name == "Sunday")
        #expect(presentation.cueGroups.map(\.group.name) == model.groups.map(\.name))
        #expect(presentation.cueGroups.map(\.cueIdentifiers.count) == model.groups.map(\.slides.count))
        // The list itself is unchanged: no step to undo.
        #expect(!model.canUndo)
    }

    @Test func theFolderIsCreatedAndRemembered() async throws {
        let folder = harness.folder.appendingPathComponent("New/Deeper", isDirectory: true)
        let model = await model("Ин 3:16")
        let sheet = try openSheet(model)
        sheet.chooseFolder(folder)
        #expect(sheet.folder == folder)
        sheet.save()
        #expect(contents(of: folder) == ["Bible Verses 2026-12-07.pro"])
        #expect(model.exportFolder == folder)
        #expect(harness.preferences.values["exportFolder"] as? String == folder.path)
        // The next model starts with it.
        let next = try openSheet(await self.model("Ин 3:16"))
        #expect(next.folder.standardizedFileURL == folder.standardizedFileURL)
    }

    @Test func showInFinderShowsTheSavedFile() async throws {
        let sheet = try openSheet(await model("Ин 3:16"))
        sheet.showInFinder()
        #expect(finder.values.isEmpty)
        sheet.save()
        sheet.showInFinder()
        #expect(finder.values == [harness.exportFolder.appendingPathComponent("Bible Verses 2026-12-07.pro")])
    }

    // MARK: - The file's name (review focus 2)

    @Test func theFileNameIsMadeSafeAndThePresentationKeepsTheOperatorsText() async throws {
        let model = await model("Ин 3:16")
        let sheet = try openSheet(model)
        let cases: [(name: String, file: String?)] = [
            ("Sunday", "Sunday.pro"),
            ("  Sunday  ", "Sunday.pro"),
            ("Morning/Evening: Psalms", "Morning-Evening- Psalms.pro"),
            ("Sunday.pro", "Sunday.pro"),
            ("Sunday.PRO", "Sunday.pro"),
            (".hidden", "hidden.pro"),
            // Dots and spaces at the start go together: no hidden file.
            (". .x", "x.pro"),
            (" . . hidden", "hidden.pro"),
            ("   ", nil),
            ("", nil),
            (".pro", nil),
        ]
        for (name, file) in cases {
            sheet.name = name
            #expect(sheet.fileName == file, "\(name)")
            if file == nil { #expect(!sheet.canSave, "\(name)") }
        }

        sheet.name = "Morning/Evening: Psalms"
        sheet.save()
        let saved = try #require(sheet.saved)
        #expect(saved.lastPathComponent == "Morning-Evening- Psalms.pro")
        #expect(contents(of: harness.exportFolder) == ["Morning-Evening- Psalms.pro"])
        let presentation = try RVData_Presentation(serializedBytes: Data(contentsOf: saved))
        #expect(presentation.name == "Morning/Evening: Psalms")
    }

    // MARK: - An existing file (review focus 3)

    @Test func anExistingFileIsReplacedOnlyAfterAsking() async throws {
        let model = await model("Ин 3:16")
        let sheet = try openSheet(model)
        sheet.name = "Sunday"
        let file = harness.exportFolder.appendingPathComponent("Sunday.pro")
        let old = Data("an older file".utf8)
        try FileManager.default.createDirectory(at: harness.exportFolder, withIntermediateDirectories: true)
        try old.write(to: file)

        #expect(sheet.replaceQuestion == nil)
        sheet.save()
        #expect(sheet.pendingReplace)
        #expect(sheet.replaceQuestion == "Replace \"Sunday.pro\"?")
        #expect(!sheet.canSave)
        #expect(sheet.saved == nil)
        #expect(try Data(contentsOf: file) == old)

        sheet.cancelReplace()
        #expect(!sheet.pendingReplace)
        #expect(sheet.replaceQuestion == nil)
        #expect(sheet.saved == nil)
        #expect(try Data(contentsOf: file) == old)
        #expect(sheet.canSave)

        sheet.save()
        #expect(sheet.pendingReplace)
        let before = try FileManager.default.attributesOfItem(atPath: file.path)[.systemFileNumber] as? Int
        sheet.confirmReplace()
        #expect(!sheet.pendingReplace)
        #expect(sheet.saved == file)
        let data = try Data(contentsOf: file)
        #expect(data != old)
        #expect(ProPresentationFile.issues(in: data, themeFile: try #require(model.theme)).isEmpty)
        // Replaced by a new file moved into place, never written over in place.
        let after = try FileManager.default.attributesOfItem(atPath: file.path)[.systemFileNumber] as? Int
        #expect(before != after)
        #expect(contents(of: harness.exportFolder) == ["Sunday.pro"])
    }

    // MARK: - ProPresenter's folders (review focus 1)

    /// The core's own sentence for `folder`, capitalized as the screens show it.
    func refusal(_ folder: String, file: URL) -> String {
        let sentence = OutputLocation.Refusal.insideProPresenter(folder: folder).sentence(file: file, home: home)
        return sentence.prefix(1).uppercased() + sentence.dropFirst()
    }

    @Test func aChosenFolderInsideProPresentersFoldersIsRefusedAndNothingIsCreated() async throws {
        let model = await model("Ин 3:16")
        let sheet = try openSheet(model)
        #expect(sheet.folderRefusal == nil)
        for protected in ["Documents/ProPresenter", "Library/Application Support/RenewedVision"] {
            let root = home.appendingPathComponent(protected)
            let folder = root.appendingPathComponent("Exports/New", isDirectory: true)
            sheet.chooseFolder(folder)
            #expect(sheet.folderRefusal == refusal(root.path, file: folder.appendingPathComponent("Bible Verses 2026-12-07.pro")))
            #expect(!sheet.canSave)
            sheet.save()
            #expect(sheet.saved == nil)
            #expect(contents(of: root).isEmpty)
        }
        // The system-wide folder, by its path (it need not exist).
        sheet.chooseFolder(URL(fileURLWithPath: "/Library/Application Support/RenewedVision/Exports", isDirectory: true))
        #expect(sheet.folderRefusal != nil)
        #expect(!sheet.canSave)

        // Another folder clears the refusal.
        sheet.chooseFolder(harness.exportFolder)
        #expect(sheet.folderRefusal == nil)
        #expect(sheet.canSave)
        #expect(model.exportFolder == harness.exportFolder)
    }

    @Test func aFolderReachedThroughALinkOrAnotherPathIsRefused() async throws {
        let sheet = try openSheet(await model("Ин 3:16"))
        let library = home.appendingPathComponent("Documents/ProPresenter")
        let link = harness.folder.appendingPathComponent("Shortcut")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: library)
        sheet.chooseFolder(link)
        #expect(sheet.folderRefusal != nil)
        #expect(!sheet.canSave)

        let dotDot = URL(fileURLWithPath: home.path + "/Library/../Documents/./PROPRESENTER/Exports", isDirectory: true)
        sheet.chooseFolder(dotDot)
        #expect(sheet.folderRefusal != nil)

        if let real = realpath(library.path, nil) {
            defer { free(real) }
            let alias = URL(fileURLWithPath: "/System/Volumes/Data" + String(cString: real), isDirectory: true)
            if FileManager.default.fileExists(atPath: alias.path) {
                sheet.chooseFolder(alias.appendingPathComponent("Exports"))
                #expect(sheet.folderRefusal != nil)
            }
        }
        sheet.save()
        #expect(sheet.saved == nil)
        #expect(contents(of: library).isEmpty)
    }

    @Test func theDefaultFolderInsideProPresentersFoldersIsRefusedBeforeItIsCreated() async throws {
        let inside = home.appendingPathComponent("Documents/ProPresenter/BibleSlides", isDirectory: true)
        let sheet = try openSheet(await model("Ин 3:16", exportFolder: inside))
        #expect(sheet.folderRefusal != nil)
        #expect(!sheet.canSave)
        sheet.save()
        #expect(!FileManager.default.fileExists(atPath: inside.path))
    }

    @Test func theFolderIsCheckedAgainWhenSaving() async throws {
        let sheet = try openSheet(await model("Ин 3:16"))
        // Accepted when chosen: nothing is there yet.
        let folder = harness.folder.appendingPathComponent("Later", isDirectory: true)
        sheet.chooseFolder(folder)
        #expect(sheet.canSave)
        // By the time it is saved, it is a link into ProPresenter's library.
        let library = home.appendingPathComponent("Documents/ProPresenter")
        try FileManager.default.createSymbolicLink(at: folder, withDestinationURL: library)
        sheet.save()
        #expect(sheet.saved == nil)
        #expect(sheet.folderRefusal != nil)
        #expect(!sheet.canSave)
        #expect(contents(of: library).isEmpty)
    }

    // MARK: - Failures (review focus 5)

    @Test func aFileTheValidatorRefusesIsShownAndNothingIsWritten() async throws {
        let issue = ProPresentationIssue(kind: .undecodable, group: nil, slide: nil)
        let model = await model("Ин 3:16", presentationData: { _, _ in
            throw ProPresentationFileError.invalid([issue])
        })
        let sheet = try openSheet(model)
        sheet.save()
        let failure = try #require(sheet.failure)
        let sentence = ProPresentationFileError.invalid([issue]).sentence(themeFile: "Theme")
        #expect(failure.hasPrefix(sentence.prefix(1).uppercased() + sentence.dropFirst()))
        #expect(failure.contains("defect in the app"))
        #expect(sheet.saved == nil)
        #expect(model.exportSheet === sheet)
        #expect(!FileManager.default.fileExists(atPath: harness.exportFolder.path))
    }

    @Test func aFolderThatRefusesTheWriteIsShownAndNoFileIsLeft() async throws {
        let model = await model("Ин 3:16")
        let sheet = try openSheet(model)
        let folder = harness.folder.appendingPathComponent("ReadOnly", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path) }
        sheet.chooseFolder(folder)
        sheet.save()
        let failure = try #require(sheet.failure)
        #expect(failure.hasPrefix("Can't write \"Bible Verses 2026-12-07.pro\""))
        #expect(!failure.hasSuffix("."))
        // The system's reason in straight quotes, as every sentence of the app.
        #expect(!failure.contains { "\u{201C}\u{201D}\u{2018}\u{2019}".contains($0) })
        #expect(sheet.saved == nil)
        #expect(model.exportSheet === sheet)
        #expect(contents(of: folder).isEmpty)
        // The folder that failed isn't remembered.
        #expect(model.exportFolder == harness.exportFolder)
    }

    @Test func aFolderThatIsAFileIsShownAsAFailure() async throws {
        let sheet = try openSheet(await model("Ин 3:16"))
        let notAFolder = try harness.write(Data("x".utf8), as: "NotAFolder")
        sheet.chooseFolder(notAFolder)
        sheet.save()
        // Our own words, not the system's `...because a file with the same name already exists`.
        #expect(sheet.failure == "\"NotAFolder\" isn't a folder: choose another")
        #expect(sheet.saved == nil)
        #expect(try Data(contentsOf: notAFolder) == Data("x".utf8))
    }

    @Test func aFolderInsideAFileNamesTheFileAsWell() async throws {
        let sheet = try openSheet(await model("Ин 3:16"))
        let notAFolder = try harness.write(Data("x".utf8), as: "NotAFolder")
        sheet.chooseFolder(notAFolder.appendingPathComponent("Inside", isDirectory: true))
        sheet.save()
        #expect(sheet.failure == "\"NotAFolder\" isn't a folder: choose another")
        #expect(sheet.announcement == sheet.failure)
    }
}

// MARK: - After the reviews

extension ExportSheetTests {
    /// The commands that would change the list behind the sheet are off while it is open.
    @Test func whileTheSheetIsOpenExportAndNewListAreOff() async throws {
        let model = await model("Ин 3:16")
        #expect(model.canStartNewList)
        let sheet = try openSheet(model)
        #expect(!model.canOpenExport)
        #expect(!model.canStartNewList)
        model.openExport()
        #expect(model.exportSheet === sheet)
        model.requestNewList()
        #expect(!model.pendingNewList)
        #expect(model.entries.count == 1)
        model.closeExport()
        #expect(model.canOpenExport && model.canStartNewList)
    }

    /// The tick confirms the entries left out when it was set; another set of them unticks it (IN-6).
    @Test func theTickGoesWhenTheEntriesLeftOutChange() async throws {
        let model = await model("Ин 3:16\nНечто 1:1")
        let sheet = try openSheet(model)
        sheet.leaveOutConfirmed = true
        #expect(sheet.canSave)
        // Undo or redo through the window's menu can still change the list.
        model.add("Ин 9:1", after: nil)
        await model.settled()
        #expect(!sheet.leaveOutConfirmed)
        #expect(!sheet.canSave)
        sheet.leaveOutConfirmed = true
        #expect(sheet.canSave)
        model.undo()
        await model.settled()
        #expect(!sheet.leaveOutConfirmed)
        // A change that leaves the same entries out keeps it.
        sheet.leaveOutConfirmed = true
        model.add("Ин 3:17", after: nil)
        await model.settled()
        #expect(sheet.leaveOutConfirmed)
    }

    /// A refusal found when saving (the file's own path) goes once the name changes.
    @Test func aRefusalFoundWhenSavingGoesWithAnotherName() async throws {
        let sheet = try openSheet(await model("Ин 3:16"))
        sheet.name = "Sunday"
        // The folder is fine; its `Sunday.pro` is a link to a file in ProPresenter's library.
        let library = home.appendingPathComponent("Documents/ProPresenter")
        let inLibrary = library.appendingPathComponent("Sunday.pro")
        try Data("ProPresenter's own".utf8).write(to: inLibrary)
        try FileManager.default.createDirectory(at: harness.exportFolder, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: harness.exportFolder.appendingPathComponent("Sunday.pro"),
                                                   withDestinationURL: inLibrary)
        sheet.save()
        #expect(sheet.folderRefusal != nil)
        #expect(sheet.saved == nil)
        sheet.name = "Monday"
        #expect(sheet.folderRefusal == nil)
        #expect(sheet.canSave)
        #expect(contents(of: library) == ["Sunday.pro"])
        #expect(try Data(contentsOf: inLibrary) == Data("ProPresenter's own".utf8))
    }

    /// One line says the single thing that holds `Save`, in this order: a plan running, nothing to
    /// export, no file name, a refused folder, the tick. It is also `Save`'s help.
    @Test func theOneThingThatHoldsSave() async throws {
        let gate = GateMeasurer(blockingOn: "И 4:")
        let model = await model("Ин 3:16\nНечто 1:1", measurer: gate)
        let sheet = try openSheet(model)
        #expect(sheet.saveHold == "Tick \"Leave these entries out\" to save without them")
        sheet.chooseFolder(home.appendingPathComponent("Documents/ProPresenter/Exports"))
        #expect(sheet.saveHold == "Choose a folder outside ProPresenter's folders")
        sheet.name = " . "
        #expect(sheet.saveHold == "Type a name for the file")
        model.add("Ин 4:1", after: nil)
        #expect(sheet.saveHold == "The slides are still being planned")
        #expect(sheet.saveHelp == sheet.saveHold)
        gate.open()
        await model.settled()
        #expect(sheet.saveHold == "Type a name for the file")
        sheet.name = "Sunday"
        sheet.chooseFolder(harness.exportFolder)
        sheet.leaveOutConfirmed = true
        #expect(sheet.saveHold == nil)
        #expect(sheet.canSave)
        #expect(sheet.saveHelp == "Save the file (↩)")

        let nothing = try openSheet(await self.model("Нечто 1:1"))
        nothing.name = ""
        #expect(nothing.saveHold == "Nothing to export")
    }

    /// Saving, each failure (the same one again included) and a refusal are announced.
    @Test func whatHappensIsAnnounced() async throws {
        let sheet = try openSheet(await model("Ин 3:16"))
        #expect(sheet.announcementCount == 0)
        let notAFolder = try harness.write(Data("x".utf8), as: "NotAFolder")
        sheet.chooseFolder(notAFolder)
        sheet.save()
        #expect(sheet.announcementCount == 1)
        #expect(sheet.announcement == sheet.failure)
        sheet.save()
        #expect(sheet.announcementCount == 2)
        sheet.chooseFolder(home.appendingPathComponent("Documents/ProPresenter"))
        #expect(sheet.announcementCount == 3)
        #expect(sheet.announcement == sheet.folderRefusal)
        sheet.chooseFolder(harness.exportFolder)
        #expect(sheet.announcementCount == 3)
        sheet.save()
        #expect(sheet.announcementCount == 4)
        #expect(sheet.announcement == "Saved \"Bible Verses 2026-12-07.pro\"")
    }

    /// The folder as the path control shows it: from the home folder when it is under it, and
    /// its whole path, with the home folder as `~`, as its help.
    @Test func theFolderIsShownFromTheHomeFolder() async throws {
        let sheet = try openSheet(await model("Ин 3:16"))
        let folder = home.appendingPathComponent("Documents/BibleSlides", isDirectory: true)
        sheet.chooseFolder(folder)
        #expect(sheet.folderPath.map(\.standardizedFileURL.path) == [home.path, home.path + "/Documents", folder.path]
            .map { URL(fileURLWithPath: $0).standardizedFileURL.path })
        #expect(sheet.shownFolder == "~/Documents/BibleSlides")
        let outside = URL(fileURLWithPath: "/Library/Application Support", isDirectory: true)
        sheet.chooseFolder(outside)
        #expect(sheet.folderPath.map(\.path) == ["/", "/Library", "/Library/Application Support"])
        #expect(sheet.shownFolder == "/Library/Application Support")
    }
}

/// Collects what a dependency was called with.
final class Recorder<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var recorded: [Value] = []

    var values: [Value] { lock.withLock { recorded } }

    func record(_ value: Value) {
        lock.withLock { recorded.append(value) }
    }
}

// MARK: - The copyright slide (E11-T03)

extension ExportSheetTests {
    /// Made-up imported translations, `noted` and `alsonoted` with a notice and `one` without one
    /// (the harness's), chosen as the languages in this order.
    func modelWithNotices(_ list: String, chosen: [String] = ["noted"]) async throws -> AppModel {
        for (id, notice) in [("noted", "Made-up notice\nof the first"), ("alsonoted", "Another made-up notice")] {
            var translation = madeUpTranslation(id, john: "Иоанна", proverbs: "Притчи", tag: "И")
            translation.info.attribution = notice
            translation.info.shortName = id.uppercased()
            try harness.importTranslation(translation)
        }
        harness.preferences.set(chosen, forKey: "translationIDs")
        return await model(list)
    }

    @Test func theFileEndsWithTheNoticeGroupAndTheSheetSaysSo() async throws {
        let model = try await modelWithNotices("Ин 3:16-18\nПритчи 9:1")
        let sheet = try openSheet(model)
        #expect(sheet.copyrightLine == "The presentation ends with the copyright notice for NOTED")
        // What it counts is the entries'; the notice is the line under it.
        #expect(sheet.summary == "2 groups, 3 slides")
        sheet.save()

        let data = try Data(contentsOf: try #require(sheet.saved))
        let presentation = try RVData_Presentation(serializedBytes: data)
        #expect(presentation.cueGroups.map(\.group.name) == model.groups.map(\.name) + ["© NOTED"])
        #expect(presentation.cueGroups.last?.cueIdentifiers.count == model.copyright?.slides.count)
        #expect(ProPresentationFile.issues(in: data, themeFile: try #require(model.theme)).isEmpty)
        // The review and the preview don't hold it.
        #expect(model.groups.count == 2)
        #expect(model.reviewRows.count == 2)
    }

    @Test func theSentenceNamesEachTranslationWithANoticeInLanguageOrder() async throws {
        let model = try await modelWithNotices("Ин 3:16", chosen: ["noted", "alsonoted"])
        #expect(try openSheet(model).copyrightLine == "The presentation ends with the copyright notice for NOTED, ALSONOTED")
    }

    @Test func withoutANoticeThereIsNoSentenceAndNoGroup() async throws {
        let sheet = try openSheet(await model("Ин 3:16"))
        #expect(sheet.copyrightLine == nil)
        sheet.save()
        let data = try Data(contentsOf: try #require(sheet.saved))
        #expect(try RVData_Presentation(serializedBytes: data).cueGroups.count == 1)
    }

    @Test func withNothingToExportThereIsNoSentence() async throws {
        let model = try await modelWithNotices("Нечто 1:1")
        #expect(try openSheet(model).copyrightLine == nil)
    }

    @Test(.enabled(if: Protoc.url != nil, "protoc is not installed (E02-T02)"))
    func protocDecodesTheWrittenFileWithTheNoticeWithoutUnknownFields() async throws {
        let sheet = try openSheet(try await modelWithNotices("Ин 3:16"))
        sheet.save()
        let text = try Protoc.decodePresentation(Data(contentsOf: try #require(sheet.saved)))
        #expect(text.contains("cue_groups {"))
        let unknown = Protoc.unknownFieldLines(in: text)
        #expect(unknown.isEmpty, "\(unknown.count) fields protoc doesn't know")
    }
}
