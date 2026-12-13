import AppKit
import Foundation
import Observation
import ProPresenterFormat
import SlidesCore

/// The Export sheet: the name and folder of the file, what will be written, what needs a look
/// first, the version line, and saving. It reads the newest plan from its model while it is
/// open, so it never writes an older deck than the one on screen.
///
/// The refusal of ProPresenter's folders is the core's `OutputLocation.check`: asked when the
/// folder is set, before anything is created, and again when saving.
@MainActor @Observable
public final class ExportSheet {
    /// What the sheet needs from outside; tests replace each.
    public struct Dependencies {
        /// The home folder ProPresenter's folders are under (`OutputLocation`).
        public var home = FileManager.default.homeDirectoryForCurrentUser
        /// The default name's date.
        public var now: @Sendable () -> Date = { Date() }
        /// The installed ProPresenter, against the version written for (PL-3).
        public var installedVersion: @Sendable () -> ProPresenterVersion.Check = { ProPresenterVersion.check() }
        /// The file's bytes, validated: `ProPresentationFile.data`.
        public var presentationData: (Deck, ProThemeFile) throws -> Data = { try ProPresentationFile.data(for: $0, themeFile: $1) }
        /// Shows a file selected in Finder.
        public var showInFinder: @MainActor (URL) -> Void = { NSWorkspace.shared.activateFileViewerSelecting([$0]) }

        public init() {}
    }


    /// One thing to look at before saving, a link to its place.
    public struct Item: Identifiable, Equatable, Sendable {
        public var id: ListPlace { place }
        /// The entry as typed, or the slide's label.
        public var text: String
        /// Why it needs a look: the entry's review sentence, or the slide's own mark for its
        /// overflow (`Verse box: overflow, 2 lines hidden`: the box by its role, as the large
        /// slide says it).
        public var sentence: String
        public var place: ListPlace

        /// What the link does, for its help.
        public var help: String {
            switch place {
            case .entry: "Show this entry in the list"
            case .slide: "Show this slide in the preview"
            case .translations: "Show the Translations in the inspector"
            }
        }
    }

    /// The presentation's name, as typed; the file's name is made from it (`fileName`). Another
    /// name checks the folder again: a refusal of the old file's own path goes.
    public var name: String {
        didSet { if name != oldValue { refusal = Self.refusal(of: folder, home: dependencies.home) } }
    }
    /// The folder the file goes in; set with `chooseFolder`.
    public private(set) var folder: URL
    /// The operator ticked `Leave these entries out`: true while the entries left out are those
    /// it was ticked for. Another set of them (an undo behind the sheet) unticks it (IN-6).
    public var leaveOutConfirmed: Bool {
        get { confirmedLeftOut != nil && confirmedLeftOut == leftOut }
        set { confirmedLeftOut = newValue ? leftOut : nil }
    }
    /// A file of that name is there: the sheet asks before replacing it.
    public private(set) var pendingReplace = false
    /// Why the last save failed, in one sentence; nil otherwise.
    public private(set) var failure: String?
    /// The file written; nil until it is.
    public private(set) var saved: URL?
    /// What VoiceOver says next: a refusal, a failure, or the saved file. `announcementCount`
    /// grows with each, so the view announces the same sentence again too.
    public private(set) var announcement: String?
    public private(set) var announcementCount = 0
    /// The version the file is written for, and what this Mac has: the core's sentence.
    public let versionLine: String
    /// The installed ProPresenter is another version: the line is a warning.
    public let versionWarning: Bool

    /// The model that owns the sheet; its newest plan is what is written.
    @ObservationIgnored private weak var model: AppModel?
    @ObservationIgnored private let dependencies: Dependencies
    /// Why `folder` is refused, as the core's check found when it was set or saved to.
    private var refusal: OutputLocation.Refusal?
    /// The entries left out when the tick was set.
    private var confirmedLeftOut: Set<ListEntry.ID>?

    init(model: AppModel, folder: URL, dependencies: Dependencies) {
        self.model = model
        self.dependencies = dependencies
        self.folder = folder
        name = "Bible Verses " + Self.day(dependencies.now())
        let installed = dependencies.installedVersion()
        versionLine = installed.sentence.capitalizedSentence
        if case .differs = installed { versionWarning = true } else { versionWarning = false }
        refusal = Self.refusal(of: folder, home: dependencies.home)
    }

    // MARK: - What the sheet shows

    /// The file's name: the name without the spaces around it and a `.pro` at its end, each `/`
    /// and `:` as `-`, without the dots and spaces at its start (a hidden file), then `.pro`. Nil
    /// when nothing is left.
    public var fileName: String? {
        var base = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if base.lowercased().hasSuffix(".pro") { base.removeLast(4) }
        base = base.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        base = String(base.drop { $0 == "." || $0.isWhitespace }).trimmingCharacters(in: .whitespacesAndNewlines)
        return base.isEmpty ? nil : base + ".pro"
    }

    /// The folders the path control shows, outermost first: from the home folder when the
    /// folder is under it, else from `/`.
    public var folderPath: [URL] {
        let home = dependencies.home.standardizedFileURL.pathComponents
        let components = folder.standardizedFileURL.pathComponents
        let start = components.starts(with: home) ? home.count : 1
        return (start...components.count).map { count in
            URL(fileURLWithPath: NSString.path(withComponents: Array(components.prefix(count))), isDirectory: true)
        }
    }

    /// The folder's whole path, the home folder as `~`: the path control's help.
    public var shownFolder: String {
        let home = dependencies.home.standardizedFileURL.path
        let path = folder.standardizedFileURL.path
        return path == home || path.hasPrefix(home + "/") ? "~" + path.dropFirst(home.count) : path
    }

    /// `6 groups, 12 slides`; nil with nothing to export.
    public var summary: String? {
        guard let deck else { return nil }
        let slides = deck.groups.map(\.slides.count).reduce(0, +)
        let counts = AppModel.counted(deck.groups.count, "group") + ", " + AppModel.counted(slides, "slide")
        return model?.languageWasLeftOut == true ? counts + " · one language" : counts
    }

    /// Says the presentation ends with the copyright notice, naming the translations that have
    /// one (language order); nil when none has, or with nothing to export.
    public var copyrightLine: String? {
        guard deck != nil, model?.copyright != nil else { return nil }
        let names = (model?.translations ?? []).filter { $0.attribution != nil }.map(\.shortName)
        return "The presentation ends with the copyright notice for " + names.joined(separator: ", ")
    }

    /// The one sentence when there is nothing to write: why nothing can be planned (the problem
    /// bar's sentence, a theme that can't be read included), else that no entry gives slides;
    /// nil when there is something.
    public var nothingToExport: String? {
        guard deck == nil else { return nil }
        return model?.problemNotice?.sentence ?? "Nothing to export: no entry of the list gives slides"
    }

    /// The entries left out because they weren't read or found, in list order, each with its
    /// sentence: the only items that hold `Save` (until the tick), so the sheet puts the tick
    /// right under them.
    public var leftOutItems: [Item] {
        (model?.issues ?? []).filter { if case .entry = $0.place { true } else { false } }
            .map { Item(text: $0.text, sentence: $0.sentence, place: $0.place) }
    }

    /// What the file is written with all the same: each chosen translation it goes without
    /// (language 2) or has another in place of (language 1), then the slides that overflow or
    /// have a verse without a counterpart, one item per slide, with the slide's label.
    public var warningItems: [Item] {
        let slides = (model?.issues ?? []).filter { if case .entry = $0.place { false } else { true } }
            .map { Item(text: $0.text, sentence: $0.sentence, place: $0.place) }
        return (model?.translationLoadItems ?? []) + slides
    }

    /// Everything to look at before saving, the entries left out first.
    public var needsALook: [Item] { leftOutItems + warningItems }

    /// The question the sheet asks while `pendingReplace`: `Replace "Sunday.pro"?`.
    public var replaceQuestion: String? {
        guard pendingReplace, let fileName else { return nil }
        return "Replace \"\(fileName)\"?"
    }

    /// Entries would be left out: saving asks for the tick first (IN-6).
    public var asksToLeaveOut: Bool {
        !leftOutItems.isEmpty
    }

    /// Why the folder is refused: the core's sentence, naming the file; nil when it isn't.
    public var folderRefusal: String? {
        refusal.map { $0.sentence(file: file ?? folder, home: dependencies.home).capitalizedSentence }
    }

    /// The one thing that holds `Save`, in this order: a plan still running, nothing to export,
    /// no file name, a refused folder, the tick not set. Nil when nothing does.
    public var saveHold: String? {
        guard let model, !model.isPlanning, !model.isReadingTheme else { return "The slides are still being planned" }
        if deck == nil || model.theme == nil { return "Nothing to export" }
        if file == nil { return "Type a name for the file" }
        if refusal != nil { return "Choose a folder outside ProPresenter's folders" }
        if asksToLeaveOut && !leaveOutConfirmed { return "Tick \"Leave these entries out\" to save without them" }
        return nil
    }

    /// `Save`'s help: what holds it, else what it does.
    public var saveHelp: String {
        saveHold ?? "Save the file (↩)"
    }

    /// `Save` is on: nothing holds it, no question is open and nothing is saved yet.
    public var canSave: Bool {
        saveHold == nil && !pendingReplace && saved == nil
    }

    // MARK: - Actions

    /// The folder chosen in the sheet; checked at once.
    public func chooseFolder(_ folder: URL) {
        self.folder = folder
        failure = nil
        refusal = Self.refusal(of: folder, home: dependencies.home)
        if let folderRefusal { announce(folderRefusal) }
    }

    /// Writes the file, or asks first when one of that name is there. Nothing while `canSave`
    /// is false.
    public func save() {
        write(replacing: false)
    }

    /// The operator answered `Replace`: the file is written over the old one, atomically.
    public func confirmReplace() {
        guard pendingReplace else { return }
        pendingReplace = false
        write(replacing: true)
    }

    /// The operator answered `Cancel`: the old file stays as it was.
    public func cancelReplace() {
        pendingReplace = false
    }

    /// The saved file, selected in Finder.
    public func showInFinder() {
        if let saved { dependencies.showInFinder(saved) }
    }

    // MARK: - Writing

    /// The deck of the newest plan, named as the sheet says; nil with nothing to export.
    private var deck: Deck? {
        guard var deck = model?.output?.deck, !deck.groups.isEmpty else { return nil }
        deck.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return deck
    }

    /// `deck` and the copyright notices' group after its entries' groups: what is written.
    private var deckToWrite: Deck? {
        guard var deck, let copyright = model?.copyright else { return deck }
        deck.groups.append(copyright)
        return deck
    }

    private var file: URL? {
        fileName.map { folder.appendingPathComponent($0, isDirectory: false) }
    }

    /// Checks the place again (it may have become a link since), builds the validated bytes,
    /// then creates the folder and writes atomically: on any failure no file is left.
    private func write(replacing: Bool) {
        guard canSave, let model, let file, let deck = deckToWrite, let theme = model.theme else { return }
        failure = nil
        if let refused = Self.refusal(of: file, home: dependencies.home) {
            refusal = refused
            if let folderRefusal { announce(folderRefusal) }
            return
        }
        if !replacing, FileManager.default.fileExists(atPath: file.path) {
            pendingReplace = true
            return
        }
        let data: Data
        do {
            data = try dependencies.presentationData(deck, theme)
        } catch {
            // The format module's own sentence; a file the validator refused is the app's defect.
            fail(Explanation.sentence(of: error, themeFile: model.themeFile.lastPathComponent).capitalizedSentence
                + (error.isInvalid ? "\nThis is a defect in the app, so nothing was written" : ""))
            return
        }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: file, options: .atomic)
        } catch {
            // A folder made for it stays: only the file is never left behind.
            if let blocking = Self.fileInTheWay(of: folder) {
                fail("\"\(blocking.lastPathComponent)\" isn't a folder: choose another")
            } else {
                fail("Can't write \"\(file.lastPathComponent)\": " + Self.reason(error))
            }
            return
        }
        saved = file
        model.setExportFolder(folder)
        announce("Saved \"\(file.lastPathComponent)\"")
    }

    private func fail(_ sentence: String) {
        failure = sentence
        announce(sentence)
    }

    private func announce(_ sentence: String) {
        announcement = sentence
        announcementCount += 1
    }

    /// The entries the newest plan would leave out.
    private var leftOut: Set<ListEntry.ID> {
        Set(leftOutItems.compactMap { if case .entry(let id) = $0.place { id } else { nil } })
    }

    /// The core's check of `url` (PL-2); nil when it may be written.
    private static func refusal(of url: URL, home: URL) -> OutputLocation.Refusal? {
        do throws(OutputLocation.Refusal) {
            try OutputLocation.check(url, home: home)
            return nil
        } catch {
            return error
        }
    }

    /// The first thing at `folder` or above it that is a file, not a folder: the saving can't go
    /// through it. The system words that as a clash of names, so the sheet says it itself.
    private static func fileInTheWay(of folder: URL) -> URL? {
        var url = folder.standardizedFileURL
        while url.pathComponents.count > 1 {
            var isFolder: ObjCBool = false
            if FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder) { return isFolder.boolValue ? nil : url }
            url.deleteLastPathComponent()
        }
        return nil
    }

    /// The system's reason, in straight quotes and without its full stop.
    private static func reason(_ error: any Error) -> String {
        var reason = error.localizedDescription
            .replacingOccurrences(of: "\u{201C}", with: "\"").replacingOccurrences(of: "\u{201D}", with: "\"")
            .replacingOccurrences(of: "\u{2018}", with: "'").replacingOccurrences(of: "\u{2019}", with: "'")
        while reason.hasSuffix(".") { reason.removeLast() }
        return reason
    }

    /// `2026-12-07`, in this Mac's time zone.
    private static func day(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}

private extension Error {
    /// The validator refused the written bytes: a defect in the app, not in the list.
    var isInvalid: Bool {
        if case .invalid = self as? ProPresentationFileError { true } else { false }
    }
}

extension AppModel {
    /// `Export…` (⌘E) is on: in the workspace, while no sheet is open.
    public var canOpenExport: Bool { screen == .workspace && !isShowingSheet }

    /// `New List` (⌘N) is on: not while a sheet is open (the Export sheet reads the list).
    public var canStartNewList: Bool { !isShowingSheet }

    /// Opens the Export sheet, over the remembered folder. Nothing on Paste.
    public func openExport() {
        guard canOpenExport else { return }
        // The sheet reads the list: an edit in progress is read first.
        commitEditing()
        exportSheet = ExportSheet(model: self, folder: exportFolder, dependencies: exporting)
    }

    /// `Cancel` or `Done`.
    public func closeExport() {
        exportSheet = nil
    }

    /// A "Before you save" item: closes the sheet and goes to its entry, or its slide (`reveal`,
    /// as `Next Issue` does).
    public func goTo(_ item: ExportSheet.Item) {
        closeExport()
        reveal(item.place)
    }
}
