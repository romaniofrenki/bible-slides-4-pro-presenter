import BibleSources
import Foundation
import Observation
import OnlineSources
import ProPresenterFormat
import SlidesCore

/// The app's state: one model every screen reads and sends its actions to. No view computes
/// anything; whatever a screen shows that needs a rule is a property here.
///
/// Every change of the workspace registers an undo step, is remembered in the preferences (the
/// settings, never the list) and replans. Planning runs off the main actor; plans may overlap,
/// and only the newest change's plan is ever shown.
@MainActor @Observable
public final class AppModel {
    /// What the model needs from outside; `live()` for the app, made-up ones in tests. Read once,
    /// on the main actor, by `init`; only the catalog and `measurer` are used off it, and both are
    /// `Sendable` (the settings store isn't, so the whole isn't).
    public struct Dependencies {
        /// Builds the catalog of every translation source, listed and loaded off the main actor:
        /// the bundled ones, ProPresenter's installed Bibles, the imported ones (SRC-4, SRC-5) and,
        /// in the app, the online ones through a library per provider (`onlineLibraries()`).
        /// Called once, by `AppModel.init`, and never by `live()` itself: building the real catalog
        /// removes the copies a crash left in the app's own cache, so only the running app may
        /// do it, and a test or the screenshot walk that reads `live()` for its other values
        /// touches no folder.
        public var makeCatalog: @Sendable () -> TranslationCatalog
        /// The folders ProPresenter keeps its Bibles in that the catalog looks in, for the
        /// Translations sheet to name; and the home folder they are shown relative to.
        public var bibleFolders: [URL] = []
        public var home = FileManager.default.homeDirectoryForCurrentUser
        /// Why the catalog's store isn't the app's own folder (it was refused), in one sentence; nil
        /// when it is (or in tests).
        public var translationsProblem: String?
        public var measurer: any Measurer
        /// Draws the preview's slides; the app's lays them out with the planner's own measurer.
        var renderer: SlideRenderer
        /// The theme file read when none was chosen.
        public var themeFile: URL
        /// The app's own cache folder: the theme's copy goes in it.
        public var cacheFolder: URL
        /// Where the settings are remembered.
        public var preferences: any SettingsStore
        /// The export folder when none was chosen.
        public var exportFolder: URL
        /// Reads a theme file through a copy in the given folder; called off the main actor, and
        /// may wait (macOS's prompt for the Documents folder). `ProThemeFile.readCopy` by default.
        public var readTheme: @Sendable (_ file: URL, _ copyFolder: URL) throws(ProThemeFileError) -> ProThemeFile
            = ProThemeFile.readCopy
        /// The saved presets (TH-4). By default a store in a new temporary folder, which holds
        /// nothing until a preset is saved: only `live()` gives the app's own folder.
        public var presets: PresetStore = Dependencies.temporaryPresets()
        /// Why `presets` isn't the app's own store, in one sentence; nil when it is (or in tests).
        public var presetsProblem: String?
        /// What the Export sheet needs: the home folder for the PL-2 check, the clock, the
        /// installed-version check, the writer and Finder.
        public var exporting = ExportSheet.Dependencies()
        /// Where the Translations sheet saves and removes an online service's key: the same store
        /// the online libraries read, the typed key over the built-in one (SRC-13). Both in memory
        /// by default; only `live()` gives the Keychain and the app's built-in keys.
        public var keys = LayeredKeyStore(typed: MemoryKeyStore(), builtIn: MemoryKeyStore())

        init(makeCatalog: @escaping @Sendable () -> TranslationCatalog, measurer: any Measurer, renderer: SlideRenderer,
             themeFile: URL, cacheFolder: URL, preferences: any SettingsStore, exportFolder: URL) {
            self.makeCatalog = makeCatalog
            self.measurer = measurer
            self.renderer = renderer
            self.themeFile = themeFile
            self.cacheFolder = cacheFolder
            self.preferences = preferences
            self.exportFolder = exportFolder
        }

        /// The catalog over ProPresenter's two Bible folders (only read, through copies in the
        /// cache), the app's own translations folder and the online libraries, TextKit, the church theme's place under
        /// the home folder (only read), the user's cache folder and preferences, and
        /// `~/Documents/BibleSlides/`.
        public static func live() -> Dependencies {
            let files = FileManager.default
            let home = files.homeDirectoryForCurrentUser
            let keys = LayeredKeyStore(typed: KeychainKeyStore(), builtIn: BuiltInKeyStore(bundle: .main))
            var dependencies = live(home: home, caches: files.urls(for: .cachesDirectory, in: .userDomainMask).first
                ?? home.appendingPathComponent("Library/Caches", isDirectory: true), online: { onlineLibraries(keys: keys) })
            dependencies.keys = keys
            return dependencies
        }

        /// The app's online libraries: one per provider of `OnlineProviders.all`, reading the key
        /// from `keys` (the Keychain's over the built-in one) and sending through
        /// `URLSessionTransport`. Only `live()` gives them to the catalog; tests give libraries
        /// over a `MemoryKeyStore` and a `FakeTransport`, or none.
        static func onlineLibraries(keys: LayeredKeyStore) -> [OnlineLibrary] {
            OnlineLibraries(providers: OnlineProviders.all, keys: keys, transport: URLSessionTransport()).all
        }

        /// `live()` over the given home and caches folders (tests give temporary ones), with the
        /// online libraries `online` makes (none unless given). Reads and writes nothing: the
        /// catalog is built by `makeCatalog`.
        static func live(home: URL, caches: URL, online: @escaping @Sendable () -> [OnlineLibrary] = { [] }) -> Dependencies {
            let cacheFolder = caches.appendingPathComponent("app.bibleslides.BibleSlides", isDirectory: true)
            let (store, translationsProblem) = liveTranslationStore(home: home)
            let bibleFolders = proPresenterBibleFolders(home: home)
            let measurer = TextKitMeasurer()
            var dependencies = Dependencies(
                makeCatalog: {
                    TranslationCatalog(proPresenterFolders: bibleFolders,
                                       cacheFolder: cacheFolder.appendingPathComponent("Bibles", isDirectory: true),
                                       store: store, online: online())
                },
                measurer: measurer,
                renderer: SlideRenderer(measurer: measurer),
                themeFile: home.appendingPathComponent("Documents/ProPresenter/Themes/Basic theme/Theme"),
                cacheFolder: cacheFolder,
                preferences: UserDefaults.standard,
                exportFolder: home.appendingPathComponent("Documents/BibleSlides", isDirectory: true))
            dependencies.bibleFolders = bibleFolders
            dependencies.home = home
            dependencies.translationsProblem = translationsProblem
            (dependencies.presets, dependencies.presetsProblem) = liveFolderPresets(home: home)
            return dependencies
        }
    }

    public enum Screen: Equatable, Sendable {
        case paste, workspace
    }

    public private(set) var screen: Screen = .paste
    /// The Paste screen's text; never stored, never undone. An edit clears `pasteNotice`.
    public var pasteText = "" {
        didSet { pasteNotice = nil }
    }
    /// Why the file dropped on Paste wasn't taken, in one sentence; nil once the text is edited or
    /// another file is dropped.
    public private(set) var pasteNotice: String?
    /// How many dropped or opened files were refused: the view announces `pasteNotice` each time
    /// it grows, so a second refusal with the same sentence is heard too.
    public private(set) var refusalCount = 0
    public private(set) var workspace: Workspace
    /// The newest plan's output; nil before the first and while nothing can be planned.
    public private(set) var output: Job.Output?
    /// The copyright notices' group of the newest plan's translations (`Job.Resources.attributionGroup`);
    /// nil when none has a notice. Not in `output`, the review or the preview: the export appends it.
    public private(set) var copyright: DeckGroup?
    /// A plan of the newest change is still running.
    public private(set) var isPlanning = false
    /// Why nothing can be planned, in one sentence; nil when the newest plan worked.
    public private(set) var problem: String?
    /// The newest plan failed on the mapping (TH-4): the problem bar is to offer `Edit Mapping…`.
    private(set) var problemIsTheMapping = false
    /// The chosen translations as the newest plan loaded them, in language order: the choices
    /// of the translation the list is typed in.
    public private(set) var translations: [TranslationInfo] = []
    /// The sources on the Mac as the catalog's newest listing gave them (`entries()`); nil until
    /// the first one ends.
    var localListing: [TranslationCatalog.Entry]?
    /// The online group and its problems by service as the newest online listing gave them
    /// (`onlineEntries()`); nil until the first one ends.
    var onlineListing: TranslationCatalog.OnlineEntries?
    /// The catalog's sources as its newest listings gave them, the online group after the
    /// others; nil until the first listing of the sources on the Mac ends. The pickers' groups
    /// come from it (`translationGroups`).
    var listedTranslations: [TranslationCatalog.Entry]? {
        localListing.map { $0 + (onlineListing?.entries ?? []) }
    }
    /// The catalog is listing its sources: ProPresenter's and the imported ones aren't offered yet.
    public internal(set) var isListingTranslations = false
    /// The online group is being listed: what `onlineListing` says may be about another key.
    public internal(set) var isListingOnline = false
    /// The translation the list is typed in, as the newest plan loaded it: its book names name an
    /// ambiguous book's candidates, and the builder offers its books, chapters and verses.
    private(set) var typedInTranslation: (any VerseSource)?
    /// Each box's language in the newest plan, with two translations: an issue's sentence names it.
    private(set) var boxLanguages: [Box.ID: Slot.Language] = [:]
    /// Per entry, the units whose decision by hand changes nothing in the newest plan: their pins
    /// are dimmed (PRV-3).
    private(set) var idleDecisions: [ListEntry.ID: Set<VerseUnitID>] = [:]
    /// The theme file in use: the chosen one, else the default.
    public private(set) var themeFile: URL
    /// Where files are exported to (E06-T06); remembered.
    public private(set) var exportFolder: URL
    /// The entry the operator is on; not undone. The preview follows it.
    public var selection: ListEntry.ID? {
        didSet { if oldValue != selection { preview.entrySelected(selection) } }
    }
    /// The Preview pane's state: the newest plan's slides, their marks and the slide selection.
    public let preview: PreviewModel
    /// Which part of the Review pane has the keys; nil: neither (the preview, the inspector).
    /// The pane keeps it and the window's focus in step. Not undone.
    public var reviewFocus: ReviewFocus?
    /// The entry whose text is edited in place; nil while none is. Not undone.
    public internal(set) var editingEntry: ListEntry.ID?
    /// The entry to edit once the list has the keys (`requestEditing`); nil while none waits.
    var editingRequest: ListEntry.ID?
    /// The text of the entry being edited, as typed so far.
    public var editText = ""
    /// The add field's text, as typed so far; never stored, never undone. Text in it opens the
    /// builder again after Esc closed it.
    public var addText = "" {
        didSet { if !addText.isEmpty { builderClosed = false } }
    }
    /// The builder's highlight moved by the keys and the last click's notice, for the text they
    /// were made for (`Builder.Memory`). Not undone.
    var builderMemory: Builder.Memory?
    /// Esc closed the builder over the add field: it stays closed while the field is empty and
    /// keeps the caret.
    var builderClosed = false
    /// What VoiceOver says after the last change of the list from the Review pane (`Added
    /// Притчи 9:1`); `reviewAnnouncementCount` grows each time, so the same words are said again.
    public internal(set) var reviewAnnouncement: String?
    public internal(set) var reviewAnnouncementCount = 0
    /// The right column (the selected slide over the Inspector) is open: at launch it is (E13).
    /// Not undone.
    public var inspectorIsOpen = true
    /// `New List` was asked for while the workspace has entries: the window asks before it
    /// clears them (`confirmNewList`, `cancelNewList`).
    public private(set) var pendingNewList = false
    /// The Export sheet, while it is open (`openExport`, `closeExport`).
    public internal(set) var exportSheet: ExportSheet?
    /// The theme sheet, while it is open (`openThemeSheet`, `closeThemeSheet`).
    public internal(set) var themeSheet: ThemeSheet?
    /// The Translations sheet, while it is open (`openTranslationsSheet`, `closeTranslationsSheet`).
    public internal(set) var translationsSheet: TranslationsSheet?
    /// The chosen translations the newest plan couldn't load, and why, in language order; the plan
    /// went ahead without them (`Planner.plan`), and the problem bar names them (`problemNotice`).
    /// The choices stay.
    var failedLoads: [Planner.FailedLoad] = []
    /// The remembered translations the catalog no longer finds, in one sentence, after the list
    /// fell back to the default; the problem bar shows it while nothing else is wrong. It goes
    /// with the next change of the list.
    public internal(set) var fallbackNotice: String?
    /// The presets in use for one language and for two, as the newest plan took them from the
    /// store (`presetInUse(languages:)`): the inspector shows them without reading the store.
    public private(set) var presetsInUse = (one: (preset: StoredPreset.builtIns[0], fellBack: false),
                                            two: (preset: StoredPreset.builtIns[1], fellBack: false))
    /// The window's undo manager, from the view's environment: each step of the model is
    /// registered with it, so the standard Undo and Redo reach the model wherever no text field
    /// has the focus. Nil in tests that don't need it.
    @ObservationIgnored public var undoManager: UndoManager? {
        didSet { if oldValue !== undoManager { oldValue?.removeAllActions(withTarget: self) } }
    }

    /// The theme read from the copy of `themeFile`, or why it can't be; nil while it is read.
    private var themeRead: Result<ProThemeFile, ThemeProblem>?
    private var undoStack: [Workspace] = []
    private var redoStack: [Workspace] = []
    @ObservationIgnored private let preferences: Preferences
    @ObservationIgnored private let cacheFolder: URL
    @ObservationIgnored private let readTheme: @Sendable (URL, URL) throws(ProThemeFileError) -> ProThemeFile
    @ObservationIgnored let planner: Planner
    @ObservationIgnored let catalog: TranslationCatalog
    /// ProPresenter's Bible folders the catalog looks in, and the home they are shown relative to.
    @ObservationIgnored let bibleFolders: [URL]
    @ObservationIgnored let home: URL
    /// Why the catalog's store isn't the app's own folder, in one sentence; nil when it is.
    public let translationsProblem: String?
    /// The newest listing's number; an older listing is dropped when it ends.
    @ObservationIgnored var listingGeneration = 0
    /// The listings still running, by their number.
    @ObservationIgnored var listings: [Int: Task<Void, Never>] = [:]
    /// The newest online listing's number, and the online listings still running.
    @ObservationIgnored var onlineListingGeneration = 0
    @ObservationIgnored var onlineListings: [Int: Task<Void, Never>] = [:]
    /// The saved presets (TH-4); read afresh whenever a preset in use is needed.
    @ObservationIgnored let presetStore: PresetStore
    /// Why the saved presets aren't the app's own (its folder was refused), in one sentence; the
    /// theme sheet can show it. Nil when they are.
    public let presetsProblem: String?
    @ObservationIgnored let exporting: ExportSheet.Dependencies
    /// Where an online service's key is saved and removed (the Translations sheet).
    @ObservationIgnored let keys: LayeredKeyStore
    /// The newest change's number; a plan of an older one is dropped when it ends.
    @ObservationIgnored private var generation = 0
    /// How many plans were started: for tests.
    var planCount: Int { generation }
    /// The plans still running, by their change's number.
    @ObservationIgnored private var plans: [Int: Task<Void, Never>] = [:]
    /// The idle decisions still worked out after their plan's deck was shown, by its change's number.
    @ObservationIgnored private var idlePlans: [Int: Task<Void, Never>] = [:]
    /// The Translations sheet's work still running (a file read, a write to the store), by number.
    @ObservationIgnored private var sheetWork: [Int: Task<Void, Never>] = [:]
    @ObservationIgnored private var sheetWorkCount = 0
    /// The newest theme read's number; an older read is dropped when it ends.
    @ObservationIgnored private var themeGeneration = 0
    /// The theme reads still running, by their number.
    @ObservationIgnored private var themeReads: [Int: Task<Void, Never>] = [:]

    /// Starts on Paste with an empty list and the remembered settings, starts listing the
    /// catalog and reading the theme, and plans the empty list, which loads the chosen
    /// translations. Returns at once: the listing and the theme run off the main actor, and the
    /// list is planned again once the theme is read.
    public init(_ dependencies: Dependencies) {
        preferences = Preferences(store: dependencies.preferences)
        workspace = preferences.workspace(named: "Bible Slides", defaultID: Self.defaultTranslationID)
        catalog = dependencies.makeCatalog()
        bibleFolders = dependencies.bibleFolders
        home = dependencies.home
        translationsProblem = dependencies.translationsProblem
        exportFolder = preferences.exportFolder ?? dependencies.exportFolder
        let themeFile = preferences.themeFile ?? dependencies.themeFile
        self.themeFile = themeFile
        cacheFolder = dependencies.cacheFolder
        let catalog = catalog
        planner = Planner(loadTranslation: { try await catalog.load($0) }, measurer: dependencies.measurer)
        presetStore = dependencies.presets
        presetsProblem = dependencies.presetsProblem
        readTheme = dependencies.readTheme
        exporting = dependencies.exporting
        keys = dependencies.keys
        preview = PreviewModel(preferences: preferences, renderer: dependencies.renderer)
        preview.selectEntry = { [weak self] in self?.selection = $0 }
        listTranslations()
        startReadingTheme(themeFile, remember: false)
    }

    // MARK: - What the screens show

    /// The theme read from the copy of `themeFile`; nil while it is read and when it can't be.
    public var theme: ProThemeFile? { try? themeRead?.get() }

    /// Which file was looked for and why it can't be used; nil while it is read and once it was.
    public var themeProblem: ThemeProblem? {
        guard case .failure(let problem) = themeRead else { return nil }
        return problem
    }

    /// `themeFile` is being read: nothing is planned over it yet, and the list can't be read.
    public var isReadingTheme: Bool { themeRead == nil }

    public var canUndo: Bool { !undoStack.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }
    /// The toolbar's `Undo` and `Redo`: on while there is a step and no sheet is open.
    public var canUndoFromToolbar: Bool { canUndo && !isShowingSheet }
    public var canRedoFromToolbar: Bool { canRedo && !isShowingSheet }

    /// The two chosen translations number verses differently, so which one the list is typed in
    /// matters (IN-9): only then do the screens offer the choice.
    public var translationsNumberDifferently: Bool {
        translations.count == 2 && translations[0].numbering != translations[1].numbering
    }

    // MARK: - The translations, as the pickers set them

    /// Language 1's translation. Choosing language 2's leaves language 2 at none.
    public var language1ID: String {
        get { workspace.translationIDs.first ?? "" }
        set { setTranslations([newValue] + workspace.translationIDs.dropFirst(), typedIn: workspace.typedInID) }
    }

    /// Language 2's translation; nil: none. Choosing language 1's is none.
    public var language2ID: String? {
        get { workspace.translationIDs.dropFirst().first }
        set { setTranslations(workspace.translationIDs.prefix(1) + (newValue.map { [$0] } ?? []), typedIn: workspace.typedInID) }
    }

    /// The translation the list is typed in (IN-9): language 1's unless language 2's is chosen.
    /// Offered only while `translationsNumberDifferently`; its choices are `translations`.
    public var typedInChoiceID: String {
        get { workspace.typedInID ?? language1ID }
        set { setTranslations(workspace.translationIDs, typedIn: newValue) }
    }

    // MARK: - Actions

    /// The pasted text becomes the list, one entry per entry of the text, and the workspace opens.
    /// The list's settings stay; undo starts afresh. Nothing while `canReadList` is false: blank
    /// text, the theme still read, or the workspace already open (reading again would drop its edits).
    public func readList() {
        guard canReadList else { return }
        var next = workspace
        next.job.entries = Job(name: next.job.name, list: pasteText).entries
        startAfresh(on: .workspace, with: next)
    }

    /// `New List` (⌘N): straight away on Paste or with no entries; otherwise the window asks first.
    public func requestNewList() {
        guard canStartNewList else { return }
        // An edit in progress is read first: `Cancel` keeps the list as it shows.
        commitEditing()
        if screen == .workspace && !workspace.job.entries.isEmpty {
            pendingNewList = true
        } else {
            newList()
        }
    }

    /// The operator answered `New List`: the list is cleared.
    public func confirmNewList() {
        pendingNewList = false
        newList()
    }

    /// The operator answered `Cancel`: the list stays.
    public func cancelNewList() {
        pendingNewList = false
    }

    /// Back to an empty Paste screen; undo starts afresh.
    public func newList() {
        pasteText = ""
        var next = workspace
        next.job.entries = []
        startAfresh(on: .paste, with: next)
    }

    /// One or two translations (a repeated one counts once); `typedIn` counts only when it is one
    /// of them and not language 1.
    public func setTranslations(_ ids: [String], typedIn: String?) {
        var distinct: [String] = []
        for id in ids where !distinct.contains(id) { distinct.append(id) }
        change {
            $0.translationIDs = distinct
            $0.typedInID = typedIn.flatMap { distinct.dropFirst().contains($0) ? $0 : nil }
        }
    }

    public func setMode(_ mode: SplitMode) {
        change { $0.job.mode = mode }
    }

    public func setReferenceMode(_ mode: ReferenceMode) {
        change { $0.job.referenceMode = mode }
    }

    public func setShowVerseNumbers(_ on: Bool) {
        change { $0.job.showVerseNumbers = on }
    }

    /// Each language's reference ends with its translation's short name (OUT-13).
    public func setShowTranslationName(_ on: Bool) {
        change { $0.job.showTranslationName = on }
    }

    /// Each reference box moves up by the lines its verse box leaves empty (OUT-18).
    public func setReferenceFollowsText(_ on: Bool) {
        change { $0.job.referenceFollowsText = on }
    }

    /// The entry's new text; its ID, and all that hangs on it, stay.
    public func fix(_ entry: ListEntry.ID, text: String) {
        change { workspace in
            guard let index = workspace.job.entries.firstIndex(where: { $0.id == entry }) else { return }
            workspace.job.entries[index].text = text
        }
    }

    /// The entries of `text` (several lines add several entries), after `entry`, or at the end.
    /// Returns the added entries' IDs, in order.
    @discardableResult
    public func add(_ text: String, after entry: ListEntry.ID?) -> [ListEntry.ID] {
        let added = Job(name: workspace.job.name, list: text).entries
        change { workspace in
            let entries = workspace.job.entries
            let index = entry.flatMap { id in entries.firstIndex { $0.id == id } }.map { $0 + 1 } ?? entries.count
            workspace.job.entries.insert(contentsOf: added, at: index)
        }
        return added.map(\.id)
    }

    public func remove(_ entry: ListEntry.ID) {
        change { $0.job.entries.removeAll { $0.id == entry } }
        if selection == entry { selection = nil }
    }

    /// The entry's group's own color; nil takes the palette's.
    public func setColor(_ color: RGBAColor?, for entry: ListEntry.ID) {
        change { workspace in
            guard let index = workspace.job.entries.firstIndex(where: { $0.id == entry }) else { return }
            workspace.job.entries[index].color = color
        }
    }

    /// A file dropped on Paste, or opened with `Open List…`: its text replaces the Paste screen's,
    /// or `pasteNotice` says why it can't (not text, not plain text, larger than 1 MB, unreadable)
    /// and the text stays as it was. Nothing while `canOpenList` is false, nor for a link that
    /// isn't to a file (a web page's).
    public func dropFile(_ file: URL) {
        guard canOpenList, file.isFileURL else { return }
        do throws(DroppedFile.Refusal) {
            pasteText = try DroppedFile.text(of: file)
        } catch {
            pasteNotice = error.sentence
            refusalCount += 1
        }
    }

    /// Reads `file` instead of the theme in use, off the main actor, and remembers it when it can
    /// be read. A file chosen while another is read wins over it. Not undone.
    public func chooseThemeFile(_ file: URL) {
        startReadingTheme(file, remember: true)
    }

    /// Remembers the folder files are exported to. Not undone.
    public func setExportFolder(_ folder: URL) {
        exportFolder = folder
        preferences.exportFolder = folder
    }

    /// Back to the step before. A step that chose a translation removed since falls back to the
    /// default (`fallingBack`): undo never brings back a translation the catalog no longer has.
    public func undo() {
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(workspace)
        let left = workspace
        show(fallingBack(previous))
        reselect(leaving: left)
        // Called by the undo manager while it undoes: this registers the redo.
        register { $0.redo() }
    }

    public func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(workspace)
        let left = workspace
        show(fallingBack(next))
        reselect(leaving: left)
        register { $0.undo() }
    }

    /// The toolbar's `Undo`: the step Edit ▸ Undo takes, through the window's undo manager, so
    /// its stack and the model's stay in step (a focused field's typing goes first, as with ⌘Z).
    /// Without a window, the model's own `undo()`. Nothing while `canUndoFromToolbar` is false.
    public func undoFromToolbar() {
        guard canUndoFromToolbar else { return }
        if let undoManager { undoManager.undo() } else { undo() }
    }

    /// The toolbar's `Redo`, as `undoFromToolbar()` is its `Undo`.
    public func redoFromToolbar() {
        guard canRedoFromToolbar else { return }
        if let undoManager { undoManager.redo() } else { redo() }
    }

    /// Returns once no listing, no theme read, no work of the Translations sheet and no plan is
    /// running, whichever change it is of. For tests and the screenshot walk.
    public func settled() async {
        while let task = listings.values.first ?? onlineListings.values.first ?? themeReads.values.first ?? sheetWork.values.first
                ?? plans.values.first ?? idlePlans.values.first {
            await task.value
        }
    }

    // MARK: - Changing the workspace

    /// Changes the workspace as one undo step; a change to the same value is none. On Paste a
    /// change of the settings is no step: there is no list yet, and undo would undo into nothing.
    func change(_ edit: (inout Workspace) -> Void) {
        fallbackNotice = nil
        var next = workspace
        edit(&next)
        guard next != workspace else { return }
        guard screen == .workspace else { return show(next) }
        undoStack.append(workspace)
        redoStack.removeAll()
        show(next)
        register { $0.undo() }
    }

    /// Registers the way back from the step just taken with the window's undo manager.
    private func register(_ back: @escaping @MainActor (AppModel) -> Void) {
        undoManager?.registerUndo(withTarget: self) { model in
            MainActor.assumeIsolated { back(model) }
        }
    }

    private func startAfresh(on screen: Screen, with next: Workspace) {
        fallbackNotice = nil
        self.screen = screen
        selection = nil
        editingEntry = nil
        addText = ""
        undoStack.removeAll()
        redoStack.removeAll()
        // A new list starts afresh, the Paste screen's typing included.
        undoManager?.removeAllActions()
        show(next)
    }

    /// Shows, remembers and plans `next`, with no undo step of its own: `change` registers one; a
    /// correction of the model's (a remembered translation the catalog doesn't find) none.
    func show(_ next: Workspace) {
        workspace = next
        preferences.remember(next)
        replan()
    }

    /// Runs the Translations sheet's `work`, which `settled()` waits for.
    func trackSheetWork(_ work: @escaping @MainActor () async -> Void) {
        sheetWorkCount += 1
        let number = sheetWorkCount
        sheetWork[number] = Task {
            await work()
            sheetWork[number] = nil
        }
    }

    /// Reads `file` as the theme off the main actor, then replans; until then nothing is planned
    /// over a theme. Reads may overlap (one may wait on macOS's prompt); only the newest is kept.
    private func startReadingTheme(_ file: URL, remember: Bool) {
        themeGeneration += 1
        let number = themeGeneration
        themeFile = file
        themeRead = nil
        // What was planned over the theme in use goes with it.
        output = nil
        copyright = nil
        problem = nil
        preview.show(nil)
        themeReads[number] = Task {
            let read = await readThemeFile(file)
            themeReads[number] = nil
            guard number == themeGeneration else { return }
            themeRead = read
            if remember, case .success = read { preferences.themeFile = file }
            replan()
            themeSheet?.themeArrived()
        }
        replan()
    }

    /// Reads `file` as a theme off the main actor, through a copy in a folder of its own under
    /// the cache folder (reads may overlap, and none may touch another's copy); the copy is
    /// removed afterwards: the theme read is kept in memory. The theme sheet reads a chosen file
    /// with it, then hands the read to `useTheme`.
    func readThemeFile(_ file: URL) async -> Result<ProThemeFile, ThemeProblem> {
        let readTheme = readTheme
        let copyFolder = cacheFolder.appendingPathComponent("theme/\(UUID().uuidString)", isDirectory: true)
        return await Task.detached { () -> Result<ProThemeFile, ThemeProblem> in
            defer { try? FileManager.default.removeItem(at: copyFolder) }
            do throws(ProThemeFileError) {
                return .success(try readTheme(file, copyFolder))
            } catch {
                return .failure(ThemeProblem(file: file, error: error))
            }
        }.value
    }

    /// `theme`, read from `file` by the theme sheet, becomes the theme in use without a second
    /// read: remembered, not undone, and planned over. A read of the model's still running is dropped.
    func useTheme(_ theme: ProThemeFile, from file: URL) {
        themeGeneration += 1
        themeFile = file
        themeRead = .success(theme)
        preferences.themeFile = file
        replan()
    }

    /// Plans the workspace as it is now, off the main actor. Plans of older changes keep running
    /// (a build can't be interrupted), but their results are dropped: only the newest is shown.
    func replan() {
        generation += 1
        let number = generation
        let workspace = workspace
        let theme = themeRead.map { $0.map(\.theme) }
        let planner = planner
        let themeName = themeFile.lastPathComponent
        presetsInUse = (presetInUse(languages: 1), presetInUse(languages: 2))
        let presets = (presetsInUse.one.preset.preset, presetsInUse.two.preset.preset)
        isPlanning = true
        plans[number] = Task {
            let plan = await Task.detached { await planner.plan(workspace, theme: theme, themeFile: themeName, presets: presets) }.value
            plans[number] = nil
            guard number == generation else { return }
            output = plan.output
            copyright = plan.copyright
            problem = plan.problem
            problemIsTheMapping = plan.failedOnMapping
            translations = plan.translations
            // A Bible listed as available that can't be loaded is unavailable from now on: the
            // pickers are to show it so. One listed unavailable already asks for no listing.
            failedLoads = plan.failedLoads
            if plan.failedLoads.contains(where: { listingIsStale(about: $0.id) }) { listTranslations() }
            typedInTranslation = plan.typedIn
            boxLanguages = plan.boxLanguages
            preview.show(plan.output?.deck, theme: try? theme?.get(), slots: plan.slots,
                         ownColors: workspace.job.entries.reduce(into: [:]) { $0[$1.id] = $1.color })
            isPlanning = false
            // Then, as a second update, which decisions change nothing (their pins are dimmed).
            guard let output = plan.output, let resources = plan.resources else { return }
            idlePlans[number] = Task {
                let idle = await Task.detached {
                    planner.idleDecisions(of: workspace.job, output: output, resources: resources)
                }.value
                idlePlans[number] = nil
                guard number == generation else { return }
                idleDecisions = idle
            }
        }
    }
}
