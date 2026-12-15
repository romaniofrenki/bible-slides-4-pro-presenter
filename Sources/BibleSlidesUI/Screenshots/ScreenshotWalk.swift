import AppKit
import Foundation
import BibleSources
import SlidesCore

/// `--screenshots <folder>`: walks the app through the states it has and writes a picture of the
/// window in each, drawn by the window itself with its toolbar (no screen recording), with the
/// frames of its named parts next to it; then quits. Its windows are kept out of sight (`OutOfSight`).
///
/// It writes into the folder and into a temporary cache folder (removed at the end), and nowhere
/// else: the settings are remembered in memory only, and the window's frame and state aren't saved.
@MainActor
public final class ScreenshotWalk {
    /// The list pasted on the way: a passage, a psalm, a book that doesn't exist, an ambiguous book.
    static let sampleList = "Ин 3:16-17\nПс 22:1-6\nНечто 1:1\n1. Ин 3:16"
    /// The list in two languages (the Synodal and the KJV): a psalm whose first verses (its title)
    /// the KJV has no counterpart for, and the Synodal's longest verse, cut into parts.
    static let twoLanguageList = "Пс 50:1-3\nНав 21:42"
    /// The list of the Review pictures: a passage, a psalm, a book that doesn't exist, an
    /// ambiguous book, and a verse past its chapter's end.
    static let reviewList = "Ин 3:16-17\nПс 22:1-6\nНечто 1:1\n1. Ин 3:16\nИн 3:40"
    /// The Review list with a misspelled book (IN-5): a read row, one with its suggestions
    /// (`Иоана` could be John or Jonah) and one with none.
    static let suggestionsList = "Ин 3:16-17\nИоана 3:16\nНечто 1:1"
    /// The list of the moving picture (IN-8): four passages, the psalm with a color of its own.
    static let movingList = "Ин 3:16-17\nПс 22:1-6\nРим 8:28\nИн 1:1"
    /// The densest rows: a typed text under a read row, a psalm of 12 slides (one verse a slide)
    /// with verses the KJV has no counterpart for, a verse cut into parts, five candidates, and a
    /// passage joined by force into a slide that overflows.
    static let denseReviewList = "Ин 3:16-16\nПс 50:1-12\nНав 21:42\nJo 3:16\nИн 3:16-20"
    /// The list of the breaks by hand (PRV-3): a psalm of short verses, several to a slide, and a passage.
    static let breaksList = "Пс 22:1-6\nИн 3:16-17"
    /// The list of the fill-slides pictures (SPL-8): a chapter's first verses, long enough that the
    /// slides are filled and a verse runs on from one slide to the next, in both languages.
    static let fillList = "Ин 1:1-14"
    /// The list of the new look's mockup (E13), to compare `80-new-look` with it: a passage, a
    /// psalm, a book that doesn't exist, a single verse and a longer passage.
    static let newLookList = "Ин 3:16-17\nПс 22:1-6\nНечто 1:1\nРим 8:28\nМф 5:3-10"
    /// The window's size in most pictures: the default one.
    static let windowSize = CGSize(width: 1280, height: 800)
    /// The window's smallest size, for the pictures at it.
    static let smallestWindowSize = CGSize(width: 1000, height: 700)
    /// The window of the new look's mockup (drawn at 1440 × 900), for `80-new-look`.
    static let newLookWindowSize = CGSize(width: 1400, height: 860)
    /// How many times the walk lays the window out and draws it, at most, before a picture: it
    /// takes the picture once the last `stableDrawings` are the same, with the parts' frames.
    static let settleTries = 30
    /// How many times the walk looks, 50 ms apart, for the right column to come to rest.
    static let columnTries = 100
    /// The drawings before any counts: an animation may hold still for a moment first.
    static let minimumDrawings = 6
    /// How many drawings in a row must be the same.
    static let stableDrawings = 3
    /// Pixels per point in every picture, whatever screen the window is on: a Mac may have a 1x
    /// and a 2x screen, and the window may land on either.
    static let scale: CGFloat = 2

    private let model: AppModel
    private let folder: URL
    private let cacheFolder: URL
    private let madeUpBibles: URL?
    /// The made-up online service the model's catalog lists.
    private let online: OnlinePictures
    let regions = ScreenRegions()
    /// Keeps each sheet the walk opens out of sight, as the window is (`OutOfSight`), while it runs.
    private var sheetsOutOfSight: NSObjectProtocol?

    /// The app's own dependencies, but the settings in memory, the cache, the presets and the
    /// translations' catalog in temporary folders (no installed Bible is read), the online group
    /// over `online`'s made-up service and its key in memory, and `theme` (only read, through its
    /// copy) instead of the default theme when given.
    static func dependencies(theme: URL?, online: OnlinePictures = OnlinePictures()) -> AppModel.Dependencies {
        var dependencies = AppModel.Dependencies.live()
        dependencies.cacheFolder = FileManager.default.temporaryDirectory
            .appendingPathComponent("BibleSlides-screenshots-" + UUID().uuidString, isDirectory: true)
        // The real catalog is never built: it would tidy the app's own cache folder. The walk's
        // online library is a made-up one in memory, and its key store too, so neither the
        // Keychain nor the network is touched.
        let folder = dependencies.cacheFolder
        let library = online.library
        dependencies.makeCatalog = { AppModel.Dependencies.temporaryCatalog(in: folder, online: [library]) }
        dependencies.keys = online.appKeys
        (dependencies.bibleFolders, dependencies.home) = (AppModel.Dependencies.temporaryBibleFolders(in: folder), folder)
        dependencies.translationsProblem = nil
        dependencies.preferences = MemorySettings()
        // Never the app's own presets.
        dependencies.presets = AppModel.Dependencies.temporaryPresets()
        if let theme { dependencies.themeFile = theme }
        return dependencies
    }

    /// The made-up ProPresenter Bibles the Translations sheet's pictures show, by file name in
    /// `--bibles <folder>`: one that can be read, one in the newer format, one with notes once it
    /// is loaded. The walk fails when one isn't there.
    static let madeUpBibles = ["readable", "newer", "notes", "empty"]

    init(model: AppModel, folder: URL, cacheFolder: URL, online: OnlinePictures = OnlinePictures(), madeUpBibles: URL? = nil) {
        self.model = model
        self.folder = folder
        self.cacheFolder = cacheFolder
        self.online = online
        self.madeUpBibles = madeUpBibles
    }

    /// Walks the states, writes the pictures, and quits: 0 when every picture was written.
    func run() async {
        sheetsOutOfSight = OutOfSight.hideEverySheet()
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let window = try await mainWindow()
            prepare(window)
            // The right column is open at launch (E13); the pictures show it where they are about
            // it (`-inspector`, `38`, `57`, `80`) and the rest their state at full width.
            model.inspectorIsOpen = false
            let listMode = model.workspace.job.mode
            try await shoot("01-paste-empty", window)
            model.pasteText = Self.sampleList
            try await shoot("02-paste-text", window)
            // The KJV numbers verses differently from the Synodal: the typed-in choice shows. On
            // Paste a setting is no undo step, so taking it back leaves nothing behind.
            model.language2ID = "kjv"
            try await shoot("02b-paste-two-languages", window)
            // The inspector beside Paste, with the longest row (the typed-in choice), and at the
            // smallest window: there the settings row once sent the layout round in a loop.
            model.inspectorIsOpen = true
            try await shoot("02c-paste-inspector", window)
            try await shoot("02c-paste-inspector-smallest", window, size: Self.smallestWindowSize)
            model.inspectorIsOpen = false
            model.language2ID = nil
            // A word processor's document dropped: refused, the text kept, and the reason shown.
            let document = cacheFolder.appendingPathComponent("Notes.rtf")
            try FileManager.default.createDirectory(at: cacheFolder, withIntermediateDirectories: true)
            try Data("{\\rtf1\\ansi notes}".utf8).write(to: document)
            model.dropFile(document)
            try await shoot("07-paste-file-refused", window)
            model.readList()
            model.selection = model.workspace.job.entries.first?.id
            try await shoot("03-workspace", window)
            model.inspectorIsOpen = true
            try await shoot("04-workspace-inspector", window)
            model.inspectorIsOpen = false
            try await shootExport(window)
            try await shootThemeSheet(window)
            try await shootTranslationsSheet(window)
            try await shootOnlineGroup(window)
            try await shootTranslationThatCantLoad(window)
            let theme = model.themeFile
            model.chooseThemeFile(cacheFolder.appendingPathComponent("Missing theme/Theme"))
            try await shoot("05-nothing-planned", window)
            model.newList()
            try await shoot("06-paste-no-theme", window)
            try await walkThePreview(window, theme: theme)
            try await walkTheBreaks(window)
            try await walkTheFill(window)
            try await walkTheReview(window)
            try await walkTheBuilder(window)
            try await shootTheNewLook(window, mode: listMode)
            finish(status: 0)
        } catch {
            FileHandle.standardError.write(Data("error: the screenshots stopped: \(error)\n".utf8))
            finish(status: 1)
        }
    }

    /// The preview: one language with a slide selected, the marks (an overflow forced by joining
    /// a psalm's verses), two languages, and a slide shown large.
    private func walkThePreview(_ window: NSWindow, theme: URL) async throws {
        model.chooseThemeFile(theme)
        await model.settled()
        try await read(Self.sampleList)
        let groups = model.preview.groups
        guard groups.count >= 2, let second = groups[1].slides.dropFirst().first ?? groups[1].slides.first else {
            throw Failure(description: "the sample list gave \(groups.count) groups")
        }
        model.preview.select(second.id)
        try await shoot("08-preview-one-language", window)

        // The sample's own words never fit "only just" (4 pt of a 1826 pt line), so the picture
        // is drawn over a made-up translation holding such a verse beside the same overflow: the
        // tight fit's mark sits next to a count that leaves it out.
        try await shootMarksWithATightFit(window)

        model.newList()
        model.language2ID = "kjv"
        try await read(Self.twoLanguageList)
        // A part of the cut verse, beside the psalm's slide without a counterpart.
        let cut = model.preview.groups.last?.slides.dropFirst().first
        if let cut { model.preview.select(cut.id) }
        try await shoot("09-preview-two-languages", window)
        // The translation's name after each reference, in both languages; undone again, so the
        // pictures that follow show the list as before and no stray undo step is left.
        model.setShowTranslationName(true)
        await model.settled()
        try await shoot("58-preview-translation-name", window)
        model.undo()
        await model.settled()
        // The densest state at the smallest window, beside the inspector: the pane is narrower
        // than a thumbnail would like, and the header's names and marks must still fit.
        model.inspectorIsOpen = true
        try await shoot("09-preview-two-languages-inspector-smallest", window, size: Self.smallestWindowSize)
        model.inspectorIsOpen = false
        model.preview.toggleLargeSlide()
        try await shoot("11-preview-large", window)
        // The part shown large says why it has no marks between its parts (PRV-3).
        try await shoot("35-breaks-cut-verse", window)
    }

    /// The made-up verses of the tight-fit picture: John 1's 300 verses of 28 to 43 made-up words
    /// (runs of one letter, of lengths from a fixed sequence, so every walk draws the same),
    /// which fill a verse box of the church's theme in about six lines; John 3:16-17 is
    /// short and Psalm 22:1-6 long enough to overflow joined. Among the 300 some verse fits only just.
    private static func tightTranslation() -> TranslationData {
        var seed: UInt64 = 7
        func next(_ bound: Int) -> Int {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Int(seed >> 33) % bound
        }
        let letters = Array("abcdefghij")
        let longVerses: [String?] = [nil] + (1...300).map { verse in
            (0..<(28 + verse % 16)).map { _ in String(repeating: letters[next(letters.count)], count: 2 + next(9)) }
                .joined(separator: " ")
        }
        let shortVerses: [String?] = [nil] + (1...17).map { "Made-up text 3:\($0)" }
        // Long enough that the six verses joined by force overflow the box.
        let psalm: [String?] = [nil] + (1...6).map { verse in
            "Made-up text 22:\(verse) " + Array(repeating: "lorem ipsum dolor", count: 5).joined(separator: " ")
        }
        return TranslationData(
            info: TranslationInfo(id: "made-up-tight", name: "Made-up tight fit", shortName: "MTF", language: "ru",
                                  numbering: Numbering(scheme: "rsc", corrections: [])),
            books: [.init(code: "JHN", name: "Иоанна", chapters: [longVerses, [nil], shortVerses]),
                    .init(code: "PSA", name: "Псалтирь", chapters: Array(repeating: [], count: 21) + [psalm])])
    }

    /// `10-preview-marks`: the sample's entries over `tightTranslation`, the psalm's verses joined
    /// into a slide that overflows and a verse that fits only just on a slide of its own; the
    /// verse is found by planning John 1 a verse a slide. List mode and language 1 are put back.
    private func shootMarksWithATightFit(_ window: NSWindow) async throws {
        let listMode = model.workspace.job.mode
        let language1 = model.language1ID
        let file = cacheFolder.appendingPathComponent("Made-up tight fit.json")
        try Self.tightTranslation().encoded().write(to: file)
        model.openTranslationsSheet()
        guard let sheet = model.translationsSheet else { throw Failure(description: "the Translations sheet didn't open") }
        await model.settled()
        sheet.importFile(file)
        await model.settled()
        sheet.addImport()
        await model.settled()
        model.closeTranslationsSheet()

        model.newList()
        model.language1ID = "made-up-tight"
        model.setMode(.onePerVerse)
        try await read("Ин 1:1-300")
        // A verse whole on its slide (not the head of one the box cut), fitting only just.
        let tight = model.preview.groups.first?.slides.first { slide in
            slide.slide.issues.contains { $0.kind == .tight } && !slide.slide.issues.contains { $0.kind == .split }
        }
        guard let verse = tight?.slide.unitIDs.first?.verse else {
            throw Failure(description: "no verse of the made-up translation fits only just: change tightTranslation")
        }
        model.newList()
        model.setMode(listMode)
        try await read("Ин 3:16-17\nПс 22:1-6\nИн 1:\(verse)\nНечто 1:1\n1. Ин 3:16")
        // Every verse of the psalm joins the one before, set at once.
        guard model.preview.groups.count >= 3 else { throw Failure(description: "the tight-fit list gave too few groups") }
        let psalm = model.output?.deck.groups[1].slides.flatMap(\.unitIDs) ?? []
        model.setOverrides(Dictionary(psalm.dropFirst().map { ($0, .joinPrevious) }, uniquingKeysWith: { first, _ in first }),
                           for: model.preview.groups[1].id)
        try await shoot("10-preview-marks", window)
        // E13-T05: the psalm's overflowing slide in the right column, its fit in amber words.
        if let overflowing = model.preview.groups[1].slides.first {
            model.preview.select(overflowing.id)
            model.inspectorIsOpen = true
            try await shoot("10b-preview-marks-inspector", window)
            model.inspectorIsOpen = false
        }
        model.newList()
        model.language1ID = language1
    }

    /// Breaks by hand (PRV-3), one language: a slide shown large with its marks, the cursor and
    /// two pins (one set by `B` at the cursor, which the slide now starts with, and a join that
    /// changes nothing, dimmed), also at the smallest window; then the grid with the join handles
    /// and the pins counted on the thumbnails and the entry's row. The large view is given the
    /// keys in the model: the walk's window never takes them.
    private func walkTheBreaks(_ window: NSWindow) async throws {
        model.newList()
        model.language2ID = nil
        try await read(Self.breaksList)
        guard let group = model.preview.groups.first,
              let slide = group.slides.first(where: { $0.slide.unitIDs.count >= 2 }) else {
            throw Failure(description: "the breaks list gave no slide of two verses")
        }
        model.preview.focusChanged(true)
        model.preview.showLarge(slide.id)
        for _ in slide.slide.unitIDs.dropFirst() { model.preview.moveVerseCursor(by: 1) }
        model.breakHere()
        await model.settled()
        // The verse after it joins its slide anyway: a dimmed pin. The cursor stays on the first.
        if let large = model.preview.largeSlide, let cursor = model.preview.verseCursor,
           let next = large.slide.unitIDs.dropFirst().first {
            model.setDecision(.joinPrevious, unit: next, entry: large.id.entry)
            await model.settled()
            model.preview.setVerseCursor(cursor)
        }
        try await shoot("33-breaks-large", window)
        try await shoot("33-breaks-large-smallest", window, size: Self.smallestWindowSize)
        model.preview.closeLargeSlide()
        model.preview.focusChanged(false)
        model.selection = model.workspace.job.entries.first?.id
        try await shoot("34-breaks-grid", window)
        // E07-T02: the first entry (a pin set by hand on it) given a mode of its own, with the
        // inspector's section for it, and the row saying so.
        if let entry = model.selection { model.setMode(.fillSlides, for: entry) }
        model.inspectorIsOpen = true
        try await shoot("38-inspector-entry", window)
        // The list-wide picker with the longest choice at the inspector's narrowest (360 pt): the
        // label beside it must leave room for `As Many as Fit`. Put back after.
        let listMode = model.workspace.job.mode
        model.setMode(.fillSlides)
        try await shoot("38b-inspector-list-mode", window)
        model.setMode(listMode)
        model.inspectorIsOpen = false
    }

    /// Fill slides (SPL-8): the list's mode set to it, a slide that begins with a verse's rest and
    /// ends with the next verse's head selected, in one language and in two; and that slide shown
    /// large, with the note that a verse is cut to fill the slides. The list's mode and language 2
    /// are put back after.
    private func walkTheFill(_ window: NSWindow) async throws {
        let listMode = model.workspace.job.mode
        model.newList()
        model.language2ID = nil
        model.setMode(.fillSlides)
        try await read(Self.fillList)
        let slide = try filledSlide()
        model.preview.select(slide.id)
        try await shoot("60-preview-fill", window)
        model.preview.focusChanged(true)
        model.preview.showLarge(slide.id)
        try await shoot("61-breaks-fill-large", window)
        model.preview.closeLargeSlide()
        model.preview.focusChanged(false)

        model.newList()
        model.language2ID = "kjv"
        try await read(Self.fillList)
        model.preview.select(try filledSlide().id)
        try await shoot("60b-preview-fill-two-languages", window)
        model.language2ID = nil
        model.setMode(listMode)
        await model.settled()
    }

    /// The first slide of the first group whose every verse box begins with a rest and ends with a
    /// head (different verses), else the first that begins with a rest: the walk fails when the
    /// plan cut nothing, since its pictures would show no filled slide.
    private func filledSlide() throws -> PreviewSlide {
        let slides = model.preview.groups.first?.slides ?? []
        let verseBoxes = { (slide: PreviewSlide) in
            slide.slide.boxes.values.map(\.text.segments).filter { $0.contains { $0.unitID != nil } }
        }
        let both = slides.first { slide in
            let boxes = verseBoxes(slide)
            return !boxes.isEmpty && boxes.allSatisfy { segments in
                segments.first?.part != nil && segments.last?.part != nil && segments.first?.unitID != segments.last?.unitID
            }
        }
        if let found = both ?? slides.first(where: { verseBoxes($0).contains { $0.first?.part != nil } }) { return found }
        throw Failure(description: "the fill list \(Self.fillList) gave no slide that begins with a rest")
    }

    /// E13-T01: the mockup's list at the mockup's window, one language (the Synodal), the list's
    /// mode as at launch, the first slide selected and the inspector open beside it: the picture to
    /// compare with the mockup side by side.
    private func shootTheNewLook(_ window: NSWindow, mode: SplitMode) async throws {
        model.newList()
        model.language2ID = nil
        model.setMode(mode)
        try await read(Self.newLookList)
        guard let first = model.preview.groups.first?.slides.first else {
            throw Failure(description: "80-new-look: the mockup's list gave no slides")
        }
        model.preview.select(first.id)
        model.inspectorIsOpen = true
        try await shoot("80-new-look", window, size: Self.newLookWindowSize)
        model.inspectorIsOpen = false
    }

    /// The Review list: each kind of row (read, not found, an ambiguous book with its candidates,
    /// a verse past its chapter's end, one with a slide that overflows), a row edited in place,
    /// and the list emptied.
    private func walkTheReview(_ window: NSWindow) async throws {
        model.newList()
        model.language2ID = nil
        try await read(Self.reviewList)
        guard model.preview.groups.count >= 2 else {
            throw Failure(description: "the review list gave \(model.preview.groups.count) groups")
        }
        // The psalm's verses joined: a slide that overflows, counted on its row.
        let psalm = model.preview.groups[1]
        let units = model.output?.deck.groups[1].slides.flatMap(\.unitIDs) ?? []
        model.setOverrides(Dictionary(units.dropFirst().map { ($0, .joinPrevious) }, uniquingKeysWith: { first, _ in first }),
                           for: psalm.id)
        // The ambiguous book's row selected: its digits choose.
        model.selection = model.workspace.job.entries[3].id
        model.reviewFocus = .list
        try await shoot("15-review-states", window)
        // The toolbar at the smallest window with the count showing, `Undo` on and `Redo` off:
        // the leading group must leave the count and `Next Issue` room.
        try await shoot("15-review-states-smallest", window, size: Self.smallestWindowSize)
        model.inspectorIsOpen = true
        try await shoot("15-review-states-inspector-smallest", window, size: Self.smallestWindowSize)
        model.inspectorIsOpen = false

        model.beginEditing(model.workspace.job.entries[2].id)
        try await shoot("16-review-editing", window)
        model.cancelEditing()

        while !model.workspace.job.entries.isEmpty {
            model.selection = model.workspace.job.entries.first?.id
            model.removeSelection()
        }
        // The add field is blank: `Add` is off.
        guard !model.canCommitAdd else { throw Failure(description: "17-review-empty: Add is on with a blank field") }
        // One language: the bar has no `Typed in` line.
        guard !model.translationsNumberDifferently else { throw Failure(description: "17-review-empty: Typed in shows with one language") }
        try await shoot("17-review-empty", window)

        // A misspelled book offers its suggestions as candidates; its row selected: its digits choose.
        model.newList()
        try await read(Self.suggestionsList)
        model.selection = model.workspace.job.entries[1].id
        model.reviewFocus = .list
        try await shoot("39-review-suggestions", window)

        // E07-T03: the first entry moved down two places (⌥⌘↓ twice), still selected; the psalm
        // keeps its own purple, and the palette's colors (red, blue, green) follow the groups' new places.
        model.newList()
        try await read(Self.movingList)
        let moving = model.workspace.job.entries
        model.setColor(PreviewModel.colorChoices.first { $0.name == "Purple" }?.color, for: moving[1].id)
        model.selection = moving[0].id
        model.moveSelection(by: 1)
        model.moveSelection(by: 1)
        await model.settled()
        model.reviewFocus = .list
        try await shoot("40-review-moved", window)

        // The densest rows at the column's 256 pt: two languages, one verse a slide.
        model.newList()
        model.language2ID = "kjv"
        model.setMode(.onePerVerse)
        try await read(Self.denseReviewList)
        // The last passage's verses joined by force: a slide that overflows.
        let entries = model.workspace.job.entries
        if let last = entries.last, let group = model.output?.deck.groups.first(where: { $0.entryID == last.id }) {
            let joined = group.slides.flatMap(\.unitIDs).dropFirst()
            model.setOverrides(Dictionary(joined.map { ($0, .joinPrevious) }, uniquingKeysWith: { first, _ in first }), for: last.id)
        }
        model.selection = entries[3].id
        model.reviewFocus = .list
        try await shoot("15b-review-dense", window)
        // The add field holding a reference not yet added.
        model.focusAddField()
        model.addText = "Притчи 9:1-6"
        // The field has text: `Add` is on.
        guard model.canCommitAdd else { throw Failure(description: "16b-review-adding: Add is off with text in the field") }
        // Two languages numbered differently: the `Typed in` line is under the field.
        guard model.translationsNumberDifferently else { throw Failure(description: "16b-review-adding: Typed in is off with two numberings") }
        try await shoot("16b-review-adding", window)
        // The same state at the smallest window: the field, `Add` and `Typed in` must not clip.
        try await shoot("16c-review-adding-smallest", window, size: Self.smallestWindowSize)
    }

    /// The reference builder over the dense list (E06-T04): a name typed into the add field, a
    /// chapter and a range chosen by clicks, and an entry being fixed with it open.
    private func walkTheBuilder(_ window: NSWindow) async throws {
        let john = Book(code: "JHN")!
        model.addText = "ин"
        try await shoot("18-builder-filter", window)
        model.builderChoose(.book(john))
        model.builderChoose(.chapter(3))
        try await shoot("19-builder-chapter", window)
        model.builderChoose(.verse(16))
        model.builderChoose(.verse(18))
        guard model.addText == "Иоанна 3:16-18" else { throw Failure(description: "the builder wrote \"\(model.addText)\"") }
        try await shoot("20-builder-range", window)
        // As the operator gets there: Esc empties the field, Esc again gives the list the keys,
        // ↩ on the selected entry edits it. The list takes the keys a turn later.
        model.cancelAdd()
        model.selection = model.workspace.job.entries[0].id
        model.cancelAdd()
        var tries = 0
        while !(window.firstResponder is NSTableView) {
            tries += 1
            guard tries <= Self.settleTries else {
                throw Failure(description: "21-builder-fixing: the list never took the keys, so no entry can be edited as the operator does")
            }
            try await Task.sleep(for: .milliseconds(50))
        }
        model.beginEditing(model.workspace.job.entries[0].id)
        model.builderChoose(.verse(17))
        try await shoot("21-builder-fixing", window)
        try await shoot("21-builder-fixing-smallest", window, size: Self.smallestWindowSize)
        model.cancelEditing()

        // E07-T04: a whole chapter typed into the add field lights its grid; a range waiting for
        // its end, a click on the next chapter and one on its verse make the range across.
        model.focusAddField()
        model.addText = "Пс 22"
        try await waitForBuilder("36-builder-whole-chapter") { !$0.verses.isEmpty && $0.verses.allSatisfy(\.isSelected) }
        try await shoot("36-builder-whole-chapter", window)
        model.addText = "Ин 3:16-"
        model.builderChoose(.chapter(4))
        model.builderChoose(.verse(2))
        try await waitForBuilder("37-builder-across-chapters") {
            $0.text == "Иоанна 3:16-4:2" && $0.verses.filter(\.isSelected).map(\.number) == [1, 2]
        }
        try await shoot("37-builder-across-chapters", window)
        model.cancelAdd()
    }

    /// Waits until the builder is open and `arrived` holds for it, as long as `settleTries` looks,
    /// and stops the walk naming the picture otherwise.
    private func waitForBuilder(_ picture: String, until arrived: (Builder) -> Bool) async throws {
        var tries = 0
        while !(model.builder.map(arrived) ?? false) {
            tries += 1
            guard tries <= Self.settleTries else {
                throw Failure(description: "\(picture): the builder never showed it (\"\(model.addText)\")")
            }
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    /// Pastes `list` and reads it, once the theme has been read.
    private func read(_ list: String) async throws {
        await model.settled()
        model.pasteText = list
        guard model.canReadList else { throw Failure(description: "the list can't be read") }
        model.readList()
        await model.settled()
    }

    /// The Export sheet over the workspace (E06-T06), its folder `Exports` in the walk's temporary
    /// folder: with nothing held (the two entries that need attention removed, then put back by
    /// undo); the entries left out and an overflowing slide (the psalm's verses joined by force
    /// from here on), with the tick; a failure (a folder that is a file); the replace question; a
    /// folder inside ProPresenter's (the system-wide one, only checked: nothing is written or
    /// created there); after saving; and many entries left out at the smallest window. Closed at
    /// the end.
    private func shootExport(_ window: NSWindow) async throws {
        let exports = cacheFolder.appendingPathComponent("Exports", isDirectory: true)
        let attention = model.reviewRows.filter(\.needsAttention).map(\.id)
        for entry in attention { model.remove(entry) }
        var sheet = try openExport(in: exports)
        try await shoot("12-export", window)
        model.closeExport()
        for _ in attention { model.undo() }
        await model.settled()

        // An overflow, as `10-preview-marks` forces one: every verse of the psalm joins the one
        // before, set at once.
        if let psalm = model.output?.deck.groups.dropFirst().first, let entry = psalm.entryID {
            let units = psalm.slides.flatMap(\.unitIDs)
            model.setOverrides(Dictionary(units.dropFirst().map { ($0, .joinPrevious) }, uniquingKeysWith: { first, _ in first }),
                               for: entry)
            await model.settled()
        }
        sheet = try openExport(in: exports)
        sheet.leaveOutConfirmed = true
        try await shoot("12b-export-items", window)
        let notAFolder = cacheFolder.appendingPathComponent("Not a folder")
        try Data("x".utf8).write(to: notAFolder)
        sheet.chooseFolder(notAFolder)
        sheet.save()
        try await shoot("12c-export-failure", window)
        sheet.chooseFolder(exports)
        if let name = sheet.fileName {
            try FileManager.default.createDirectory(at: exports, withIntermediateDirectories: true)
            try Data("an older file".utf8).write(to: exports.appendingPathComponent(name))
        }
        sheet.save()
        try await shoot("12d-export-replace", window)
        sheet.cancelReplace()
        sheet.chooseFolder(URL(fileURLWithPath: "/Library/Application Support/RenewedVision/Exports", isDirectory: true))
        try await shoot("13-export-refused", window)
        try await shoot("13-export-refused-smallest", window, size: Self.smallestWindowSize)
        sheet.chooseFolder(exports)
        sheet.save()
        sheet.confirmReplace()
        try await shoot("14-export-saved", window)
        model.closeExport()

        model.add((1...16).map { "Нечто \($0):1" }.joined(separator: "\n"), after: nil)
        await model.settled()
        _ = try openExport(in: exports)
        try await shoot("12e-export-many-smallest", window, size: Self.smallestWindowSize)
        model.closeExport()
        model.undo()
    }

    /// The theme sheet (E07-T08) over the workspace, on the walk's theme with the walk's temporary
    /// presets store: the built-in preset; a new mapping guessed for two languages; the same with
    /// a slot missing, also at the smallest window; a file that isn't a theme; the densest state
    /// (a guess on a layout too small for two languages: slots missing, a note, `Save` held) at
    /// the smallest window; the name asked for, with the store's refusal; the delete question (of
    /// a preset saved for it in the temporary store, then deleted); a theme file that is gone;
    /// and names of 40 characters. Closed without saving each time, which leaves the list as it
    /// was; the theme file is chosen back.
    private func shootThemeSheet(_ window: NSWindow) async throws {
        var sheet = try openThemeSheet()
        sheet.setLanguages(1)
        await sheet.settled()
        try await shoot("30-theme-built-in", window)
        sheet.setLanguages(2)
        sheet.newPreset()
        await sheet.settled()
        try await shoot("31-theme-guessed", window)
        if let reference = sheet.slotRows.last?.slot { sheet.setBox(nil, for: reference) }
        await sheet.settled()
        try await shoot("32-theme-slot-missing", window)
        try await shoot("32-theme-slot-missing-smallest", window, size: Self.smallestWindowSize)

        let notes = cacheFolder.appendingPathComponent("Notes.txt")
        try Data("not a theme".utf8).write(to: notes)
        sheet.chooseThemeFile(notes)
        await sheet.settled()
        try await shoot("32b-theme-not-a-theme", window)

        // Two languages on the one-language layout: its two boxes become the verse boxes.
        if let other = sheet.layouts.first(where: { $0.id != sheet.layoutID }) { sheet.setLayout(other.id) }
        await sheet.settled()
        try await shoot("32c-theme-dense-smallest", window, size: Self.smallestWindowSize)

        sheet.setLanguages(1)
        sheet.requestSaveAs()
        if let builtIn = sheet.presets.first?.name { sheet.saveAs(name: builtIn) }
        try await waitForSheetOnSheet(of: window)
        try await shoot("32d-theme-name", window)
        sheet.cancelSaveAs()
        sheet.requestSaveAs()
        sheet.saveAs(name: "Sunday")
        sheet.requestDelete()
        try await waitForSheetOnSheet(of: window)
        try await shoot("32e-theme-delete", window)
        sheet.confirmDelete()
        model.closeThemeSheet()

        let theme = model.themeFile
        model.chooseThemeFile(cacheFolder.appendingPathComponent("Gone/Theme"))
        await model.settled()
        sheet = try openThemeSheet()
        try await shoot("32f-theme-file-gone", window)
        model.closeThemeSheet()
        model.chooseThemeFile(theme)
        await model.settled()

        sheet = try openThemeSheet()
        if let read = model.theme?.theme { sheet.showForPictures(Self.longNames(read)) }
        await sheet.settled()
        try await shoot("32g-theme-long-names", window)
        model.closeThemeSheet()
        await model.settled()
    }

    /// The Translations sheet (E08-T03) over the workspace, over the walk's temporary folders
    /// only: no Bible in ProPresenter's folder (the empty group), then a made-up one it can read
    /// (`--bibles`), one in the newer format, one that was loaded and has notes; the import step
    /// over a made-up translation file, with an ID already used, a file that can't be read, and
    /// the imported translation chosen as language 2 with the inspector beside the sheet. Then
    /// (`shootTranslationThatCantLoad`) a chosen Bible that can't be loaded.
    private func shootTranslationsSheet(_ window: NSWindow) async throws {
        model.language2ID = nil
        try await openAndShoot("53-translations-empty", window)

        try installMadeUpBible("readable")
        try await openAndShoot("50-translations-readable", window)
        try installMadeUpBible("readable", present: false)
        try installMadeUpBible("newer")
        try await openAndShoot("51-translations-newer-format", window)

        // Chosen for the list, so it is loaded and its notes are read.
        try installMadeUpBible("newer", present: false)
        try installMadeUpBible("notes")
        model.language2ID = "propresenter:notes"
        await model.settled()
        try await openAndShoot("52-translations-notes", window)
        model.language2ID = nil
        // The list is shorter without them, so `Import…` is in view.
        try installMadeUpBible("notes", present: false)

        let file = cacheFolder.appendingPathComponent("Made-up import.json")
        let chapters = (1...3).map { chapter in [nil] + (1...12).map { "Made-up text \(chapter):\($0)" } as [String?] }
        let data = TranslationData(
            info: TranslationInfo(id: "made-up-import", name: "Made-up import", shortName: "MUI", language: "ru",
                                  numbering: Numbering(scheme: "rsc", corrections: [])),
            books: [.init(code: "JHN", name: "Made-up John", chapters: chapters)])
        try data.encoded().write(to: file)
        model.openTranslationsSheet()
        guard let sheet = model.translationsSheet else { throw Failure(description: "the Translations sheet didn't open") }
        await model.settled()
        sheet.importFile(file)
        await model.settled()
        guard let step = sheet.importStep else { throw Failure(description: "the import step didn't open") }
        try await shoot("54-translations-import-step", window)
        step.id = "kjv"
        try await shoot("55-translations-import-id-used", window)
        step.id = "made-up-import"
        sheet.cancelImport()

        let notes = cacheFolder.appendingPathComponent("Notes.txt")
        try Data("not a translation".utf8).write(to: notes)
        sheet.importFile(notes)
        await model.settled()
        try await shoot("56-translations-import-refused", window)

        sheet.importFile(file)
        await model.settled()
        sheet.addImport()
        await model.settled()
        guard sheet.importStep == nil, sheet.selectedID == "made-up-import" else {
            throw Failure(description: "the made-up translation wasn't added")
        }
        // The list uses it for language 2: the pickers beside the sheet, and `Remove…` off.
        model.language2ID = "made-up-import"
        model.inspectorIsOpen = true
        try await shoot("57-translations-imported", window)
        model.closeTranslationsSheet()
        model.inspectorIsOpen = false
        model.language2ID = nil
        await model.settled()
    }

    /// The Translations sheet's `Online` group (E11-T04) over the made-up service, scrolled to it:
    /// no key, a key typed (dots only), the key being checked, its 25 made-up translations with a
    /// chosen one's notice (at the smallest window too), a key refused, and no network with
    /// `Check Again`, then, at the smallest window, two notices under the list, and last the
    /// built-in key alone. The keys are made-up ones and are removed at the end. The first picture is the model's own doing: the list
    /// uses an online translation and has no key, so the sheet opens at the group by itself.
    private func shootOnlineGroup(_ window: NSWindow) async throws {
        // Chosen for language 2: loaded for its notice, and the reason the sheet opens at `Online`.
        model.language2ID = "madeup:1"
        await model.settled()
        model.openTranslationsSheet()
        guard let sheet = model.translationsSheet, sheet.opensAtOnline == OnlinePictures.service.id else {
            throw Failure(description: "the Translations sheet didn't open at the Online group by itself")
        }
        try await shoot("70-translations-online-no-key", window)
        sheet.keyDrafts[OnlinePictures.service.id] = "made-up-key-for-pictures"
        try await shoot("71-translations-online-typing", window)

        online.reply = .held
        sheet.saveKey(for: OnlinePictures.service.id)
        guard sheet.keySaved(for: OnlinePictures.service.id) else { throw Failure(description: "the made-up key wasn't saved") }
        for _ in 0..<Self.settleTries where online.held == 0 { try await Task.sleep(for: .milliseconds(50)) }
        guard online.held > 0 else { throw Failure(description: "the made-up listing request wasn't held") }
        try await shoot("72-translations-online-checking", window, settling: false)
        online.release()
        model.closeTranslationsSheet()

        // The key is saved: the list loads the chosen translation and shows its notice.
        await model.settled()
        _ = try openAtOnline()
        try await shoot("73-translations-online", window)
        try await shoot("73-translations-online-smallest", window, size: Self.smallestWindowSize)
        model.closeTranslationsSheet()

        // The same translation in the Export sheet: the sentence that the file ends with its
        // notice (the two entries that need attention removed, then put back by undo, as for `12-export`).
        let attention = model.reviewRows.filter(\.needsAttention).map(\.id)
        for entry in attention { model.remove(entry) }
        _ = try openExport(in: cacheFolder.appendingPathComponent("Exports", isDirectory: true))
        try await shoot("12f-export-copyright", window)
        model.closeExport()
        for _ in attention { model.undo() }
        model.language2ID = nil
        await model.settled()

        online.reply = .status(401)
        _ = try openAtOnline()
        try await shoot("74-translations-online-bad-key", window)
        model.closeTranslationsSheet()
        // Another key: the refused one's cool-down ends with it.
        model.keys.setKey("another-made-up-key", for: OnlinePictures.service)
        online.reply = .offline
        let offline = try openAtOnline()
        try await shoot("75-translations-online-offline", window)
        // Two notices under the list at the smallest window: the buttons stay in view.
        let notes = cacheFolder.appendingPathComponent("Notes.txt")
        try Data("not a translation".utf8).write(to: notes)
        online.keys.refusesChanges = true
        offline.removeKey(for: OnlinePictures.service.id)
        online.keys.refusesChanges = false
        offline.importFile(notes)
        await model.settled()
        try await shoot("76-translations-online-notices-smallest", window, size: Self.smallestWindowSize)
        model.closeTranslationsSheet()

        model.keys.setKey(nil, for: OnlinePictures.service)
        online.reply = .listing
        model.retryOnline()
        await model.settled()

        // The built-in key alone (SRC-13): the group says so, lists its translations, and the
        // field takes the user's own key. Removed again at the end.
        online.builtInKeys.setKey("built-in-made-up-key", for: OnlinePictures.service)
        model.retryOnline()
        await model.settled()
        let builtIn = try openAtOnline()
        await model.settled()
        guard builtIn.onlineGroups.first?.key == .builtIn else { throw Failure(description: "the built-in key isn't the one used") }
        try await shoot("77-translations-online-built-in-key", window)
        model.closeTranslationsSheet()
        online.builtInKeys.setKey(nil, for: OnlinePictures.service)
        model.retryOnline()
        await model.settled()
    }

    /// Opens the Translations sheet scrolled to its `Online` group.
    private func openAtOnline() throws -> TranslationsSheet {
        model.openTranslationsSheet()
        guard let sheet = model.translationsSheet else { throw Failure(description: "the Translations sheet didn't open") }
        sheet.opensAtOnline = OnlinePictures.service.id
        return sheet
    }

    /// A chosen translation that can't be loaded (E08 gate): a made-up Bible that lists as
    /// available and holds no verses, chosen as language 2. The problem bar over the one-language
    /// preview, then the Export sheet saying the file holds language 1 only (the two entries that
    /// need attention removed, then put back by undo, as for `12-export`).
    private func shootTranslationThatCantLoad(_ window: NSWindow) async throws {
        try installMadeUpBible("empty")
        // Listed first, so the bar names the Bible, not its ID.
        model.openTranslationsSheet()
        await model.settled()
        model.closeTranslationsSheet()
        model.language2ID = "propresenter:empty"
        await model.settled()
        try await shoot("59-translation-cant-load", window)

        let attention = model.reviewRows.filter(\.needsAttention).map(\.id)
        for entry in attention { model.remove(entry) }
        _ = try openExport(in: cacheFolder.appendingPathComponent("Exports", isDirectory: true))
        try await shoot("59b-export-one-language", window)
        model.closeExport()
        for _ in attention { model.undo() }
        model.language2ID = nil
        await model.settled()
        try installMadeUpBible("empty", present: false)
    }

    private func openAndShoot(_ name: String, _ window: NSWindow) async throws {
        model.openTranslationsSheet()
        guard model.translationsSheet != nil else { throw Failure(description: "the Translations sheet didn't open") }
        try await shoot(name, window)
        model.closeTranslationsSheet()
    }

    /// Copies the made-up Bible `name` from `--bibles` into the walk's own ProPresenter folder, or
    /// with `present: false` takes its copy out again. Fails when no folder was given or the file
    /// isn't in it: the pictures would show an empty ProPresenter section and still pass. The
    /// only folder written is the walk's.
    func installMadeUpBible(_ name: String, present: Bool = true) throws {
        guard let madeUpBibles else {
            throw Failure(description: "the made-up Bibles' folder wasn't given: pass --bibles <folder>")
        }
        let source = madeUpBibles.appendingPathComponent(name + ".rvbible")
        guard FileManager.default.fileExists(atPath: source.path) else {
            throw Failure(description: "no made-up Bible \"\(source.lastPathComponent)\" in --bibles \(madeUpBibles.path)")
        }
        let folder = AppModel.Dependencies.temporaryBibleFolders(in: cacheFolder)[0]
        let copy = folder.appendingPathComponent(name + ".rvbible")
        if present {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: source, to: copy)
        } else {
            try FileManager.default.removeItem(at: copy)
        }
    }

    /// Waits until a sheet or a question sits on the window's sheet: presenting one takes the
    /// system a moment, more when the Mac is busy, and `shoot` sees only a settled drawing, not
    /// whether a sheet is still to come. Fails when none came within `settleTries` looks.
    private func waitForSheetOnSheet(of window: NSWindow) async throws {
        for _ in 0..<Self.settleTries where window.attachedSheet?.attachedSheet == nil {
            try await Task.sleep(for: .milliseconds(100))
        }
        guard window.attachedSheet?.attachedSheet != nil else {
            throw Failure(description: "no sheet or question appeared on the theme sheet")
        }
    }

    private func openThemeSheet() throws -> ThemeSheet {
        model.openThemeSheet()
        guard let sheet = model.themeSheet else { throw Failure(description: "the theme sheet didn't open") }
        return sheet
    }

    /// `theme` with every layout and box named in 40 characters: what no theme file of the walk has.
    private static func longNames(_ theme: Theme) -> Theme {
        func name(_ start: String) -> String {
            String((start + " with a name that runs on and on and on").prefix(40))
        }
        var renamed = theme
        for layout in renamed.layouts.indices {
            renamed.layouts[layout].name = name("Layout \(layout + 1)")
            for box in renamed.layouts[layout].boxes.indices {
                renamed.layouts[layout].boxes[box].name = name("Text box \(box + 1)")
            }
        }
        return renamed
    }

    /// Opens the Export sheet over `folder`.
    private func openExport(in folder: URL) throws -> ExportSheet {
        model.openExport()
        guard let sheet = model.exportSheet else { throw Failure(description: "the Export sheet didn't open") }
        sheet.chooseFolder(folder)
        return sheet
    }

    // MARK: - Steps

    struct Failure: Error, CustomStringConvertible {
        var description: String
    }

    /// The window, once SwiftUI has put the first marked part in it.
    private func mainWindow() async throws -> NSWindow {
        for _ in 0..<100 {
            if let window = regions.window { return window }
            try await Task.sleep(for: .milliseconds(50))
        }
        throw Failure(description: "no window appeared")
    }

    /// The default size on the sharpest screen (the window would otherwise land on any: a 1x
    /// screen draws its controls soft, even at `scale`), and nothing of it saved: no frame, no
    /// restorable state. The appearance is the app's own, dark always (`BibleSlidesApp`).
    private func prepare(_ window: NSWindow) {
        window.isRestorable = false
        window.setFrameAutosaveName("")
        let screen = NSScreen.screens.max { $0.backingScaleFactor < $1.backingScaleFactor }
        let origin = screen.map { CGPoint(x: $0.visibleFrame.minX, y: $0.visibleFrame.minY) } ?? window.frame.origin
        window.setFrame(CGRect(origin: origin, size: Self.windowSize), display: true)
    }

    /// Waits for the newest plan (unless not `settling`: a request held on purpose would never
    /// let the model settle), brings the window to `size` and draws it until the last few
    /// drawings and the parts' frames are the same (the layout has settled), then writes the
    /// picture and its regions.
    private func shoot(_ name: String, _ window: NSWindow, size: CGSize = windowSize, settling: Bool = true) async throws {
        if settling { await model.settled() }
        guard let frameView = window.contentView?.superview else { throw Failure(description: "the window has no frame view") }
        // SwiftUI applies a change on a later turn of the run loop, the inspector slides in on its
        // own clock, and a busy Mac makes both slower: a fixed wait isn't enough. The window is
        // first brought to `size` (closing the inspector can leave it wider) until its frame view
        // has that size, then drawn until it has settled.
        if window.frame.size != size {
            window.setFrame(CGRect(origin: window.frame.origin, size: size), display: true)
        }
        for _ in 0..<Self.settleTries where frameView.bounds.size != size {
            window.contentView?.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(50))
        }
        try await waitForTheColumn(name, window)
        // Every 100 ms the window is laid out and, from the fourth time on, drawn with the parts'
        // frames at that moment; the picture is taken once the last `stableDrawings` are the
        // same, and never before the `minimumDrawings`th time: an animation (the inspector
        // sliding in) can hold still for a moment before it moves the frames.
        var last: (picture: NSBitmapImageRep, pixels: Data, frames: [String: CGRect])?
        var same = 0
        for attempt in 1...Self.settleTries {
            try await Task.sleep(for: .milliseconds(100))
            if window.frame.size != size {
                window.setFrame(CGRect(origin: window.frame.origin, size: size), display: false)
            }
            window.contentView?.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
            // Drawings before the last ones that can count would be thrown away: none is made.
            guard attempt > Self.minimumDrawings - Self.stableDrawings else { continue }
            guard let drawn = Self.picture(of: frameView, in: window), let bytes = drawn.bitmapData else {
                throw Failure(description: "\(name): no picture of the window")
            }
            // The raw pixels are compared; only the picture kept is encoded.
            let pixels = Data(bytes: bytes, count: drawn.bytesPerRow * drawn.pixelsHigh)
            let frames = regions.frames(in: window)
            same = last.map { $0.pixels == pixels && $0.frames == frames } == true ? same + 1 : 0
            last = (drawn, pixels, frames)
            if attempt >= Self.minimumDrawings, same >= Self.stableDrawings - 1 { break }
            if attempt == Self.settleTries {
                throw Failure(description: "\(name): the window still changed after \(attempt) drawings")
            }
        }
        guard let png = last?.picture.representation(using: .png, properties: [:]) else {
            throw Failure(description: "\(name): no picture of the window")
        }
        let bounds = frameView.bounds
        var frames = regions.frames(in: window)
        frames["toolbar"] = CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height - window.contentLayoutRect.maxY)
        frames.merge(Self.sheetFrames(of: window, regions: regions)) { _, sheet in sheet }
        let file = RegionFile(size: [bounds.width, bounds.height], scale: Self.scale,
                              regions: frames.mapValues { [$0.minX, $0.minY, $0.width, $0.height] })
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try png.write(to: folder.appendingPathComponent("\(name).png"))
        try encoder.encode(file).write(to: folder.appendingPathComponent("\(name).regions.json"))
    }

    /// The right column slides in and out on its own clock, and on a busy Mac it can hold still
    /// mid-way long enough to pass for settled: waits until it is where the model says, open with
    /// its whole frame ending at the window's trailing edge, or closed and out of the window.
    /// Fails after `columnTries` looks 50 ms apart.
    private func waitForTheColumn(_ name: String, _ window: NSWindow) async throws {
        let open = model.inspectorIsOpen
        for _ in 0..<Self.columnTries {
            window.contentView?.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
            let inPlace = if open {
                // Within a point: at rest it can end half a point past the edge.
                regions.wholeFrame(of: "inspector", in: window).map { abs($0.maxX - window.frame.width) <= 1 } == true
            } else {
                regions.frames(in: window)["inspector"] == nil
            }
            if inPlace { return }
            try await Task.sleep(for: .milliseconds(50))
        }
        let frame = regions.wholeFrame(of: "inspector", in: window).map { "\($0)" } ?? "none"
        throw Failure(description: "\(name): the right column didn't come to rest \(open ? "open" : "closed"): "
                      + "its frame \(frame) in a window \(window.frame.width) wide")
    }

    /// The window's frame view drawn by itself (`cacheDisplay`, which needs no screen recording)
    /// at `scale`, in the window's appearance, over the window's background color: the window
    /// server's materials (the toolbar's and the window's backdrop) aren't drawn by the views and
    /// would be left transparent.
    private static func picture(of frameView: NSView, in window: NSWindow) -> NSBitmapImageRep? {
        let bounds = frameView.bounds
        let pixelsWide = Int((bounds.width * scale).rounded()), pixelsHigh = Int((bounds.height * scale).rounded())
        func bitmap() -> NSBitmapImageRep? {
            let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: pixelsWide, pixelsHigh: pixelsHigh,
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
            // In points, so the views draw at `scale`, not at the window's screen's.
            rep?.size = bounds.size
            return rep
        }
        var drawn: NSBitmapImageRep?
        window.effectiveAppearance.performAsCurrentDrawingAppearance {
            guard let views = bitmap(), let picture = bitmap() else { return }
            guard let context = NSGraphicsContext(bitmapImageRep: picture) else { return }
            frameView.cacheDisplay(in: bounds, to: views)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = context
            NSColor.windowBackgroundColor.setFill()
            bounds.fill()
            views.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: false, hints: nil)
            drawSheet(of: window)
            NSGraphicsContext.restoreGraphicsState()
            drawn = picture
        }
        return drawn
    }

    // MARK: - A sheet (E06-T06)

    /// The window's sheet, the sheet on that sheet (a question asked on it), and so on.
    private static func sheets(of window: NSWindow) -> [NSWindow] {
        Array(sequence(first: window.attachedSheet) { $0?.attachedSheet }.prefix { $0 != nil }.compactMap { $0 })
    }

    /// Where `sheet` sits on the window, in the window's frame view (origin bottom left).
    private static func rect(of sheet: NSWindow, on window: NSWindow) -> CGRect {
        CGRect(x: sheet.frame.minX - window.frame.minX, y: sheet.frame.minY - window.frame.minY,
               width: sheet.frame.width, height: sheet.frame.height)
    }

    /// A sheet is a window of its own: each is drawn by its frame view, over the window's
    /// background color, where it sits on the window, the one on top last. Into the current
    /// graphics context.
    private static func drawSheet(of window: NSWindow) {
        for sheet in sheets(of: window) {
            let rect = rect(of: sheet, on: window)
            guard let frameView = sheet.contentView?.superview,
                  let views = NSBitmapImageRep(
                    bitmapDataPlanes: nil, pixelsWide: Int((rect.width * scale).rounded()),
                    pixelsHigh: Int((rect.height * scale).rounded()), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                    isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { continue }
            // In points, so the views draw at `scale`.
            views.size = frameView.bounds.size
            frameView.cacheDisplay(in: frameView.bounds, to: views)
            NSColor.windowBackgroundColor.setFill()
            rect.fill()
            views.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: false, hints: nil)
        }
    }

    /// The named parts of the window's sheets, placed on the window (origin top left).
    private static func sheetFrames(of window: NSWindow, regions: ScreenRegions) -> [String: CGRect] {
        var frames: [String: CGRect] = [:]
        for sheet in sheets(of: window) {
            let rect = rect(of: sheet, on: window)
            let top = window.frame.height - rect.maxY
            frames.merge(regions.frames(in: sheet).mapValues { $0.offsetBy(dx: rect.minX, dy: top) }) { _, new in new }
        }
        return frames
    }

    private func finish(status: Int32) -> Never {
        try? FileManager.default.removeItem(at: cacheFolder)
        exit(status)
    }

    /// `<name>.regions.json`: the window's size and scale, and each named part's frame, in
    /// points, origin top left.
    private struct RegionFile: Encodable {
        var size: [Double]
        var scale: Double
        var regions: [String: [Double]]
    }
}
