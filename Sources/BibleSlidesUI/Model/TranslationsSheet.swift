import BibleSources
import Foundation
import Observation
import OnlineSources
import SlidesCore

/// The Translations sheet (SRC-4, SRC-5): the three sections of sources with their state, the
/// folders ProPresenter's Bibles were looked for in, `Import…` with its step, `Remove…` and the
/// numbering choice; then an `Online` group per online service (E11-T04, E11-T07): the service's
/// key, its state in one line, and the key's translations by language. A view shows what is here and sends the actions; it
/// computes nothing.
///
/// It reads the catalog's newest listing from its model while it is open, so a translation
/// imported or removed here shows in the pickers at once. Importing, removing and choosing a
/// numbering are the store's: none is an undo step. What the sheet writes is the catalog's
/// writes to the app's own folder, and only when the operator confirms them.
@MainActor @Observable
public final class TranslationsSheet {
    /// A numbering the pop-up offers.
    public struct NumberingChoice: Identifiable, Equatable, Sendable {
        public var id: String { scheme }
        public let scheme: String
        /// `Synodal (rsc)`.
        public let title: String
    }

    /// Whether a row's `Remove…` can be used.
    public enum Removal: Equatable, Sendable {
        case allowed
        /// Off, with the help the button shows.
        case off(help: String)
    }

    /// One source.
    public struct Row: Identifiable, Equatable, Sendable {
        public let id: String
        public let name: String
        /// The abbreviation; empty until the listing has read it.
        public let shortName: String
        public let language: String
        /// The line under the name: `Синод. · ru`; whatever of the two is known and isn't the name
        /// again (a file that can't be read is named after its file).
        public var detail: String { [shortName, language].filter { !$0.isEmpty && $0 != name }.joined(separator: " · ") }
        /// The numbering in words (`Synodal (rsc)`); nil while the row shows its warning, and
        /// until the listing has read it.
        public let numbering: String?
        /// The pop-up's choices; none for a bundled translation, whose numbering is plain text.
        public let numberingChoices: [NumberingChoice]
        /// Why the source can't be used, in one sentence; shown with the warning mark instead of the numbering.
        public let warning: String?
        /// What was read as a gap or left out, once the source has been loaded.
        public let notes: [String]
        /// `Remove…`: only an imported translation has it.
        public let removal: Removal?
        /// The scheme in use, for the pop-up's selection.
        public let scheme: String
        /// The copyright notice its licence asks to be shown with its text, as one paragraph: an
        /// online translation's, once the list has loaded it; nil otherwise.
        public var notice: String? = nil
    }

    /// One of `Bundled`, `ProPresenter` and `Imported`.
    public struct Section: Identifiable, Equatable, Sendable {
        public var id: String { title }
        public let title: String
        public let rows: [Row]
        /// The folders looked in, as home-relative paths: ProPresenter's section only.
        public let folders: [String]
        /// `Looking for ProPresenter's Bibles…`, with a small spinner, while the listing runs.
        public let listingText: String?
        /// The sentence when the listing ended and found none (`ProPresenter`).
        public let emptyText: String?
    }

    /// An `Online` group: one online service's key, the key's state in one line, and, once the
    /// key is checked, its translations by language.
    public struct OnlineGroup: Identifiable, Equatable, Sendable {
        public enum State: Equatable, Sendable {
            /// No key: none saved, none built in.
            case noKey
            /// The key's translations are being listed.
            case checking
            /// The key's translations are listed: this many.
            case ready(count: Int)
            /// The listing failed; `stateLine` is its sentence.
            case failed
        }

        /// The translations of one language, under its name when the group has several.
        public struct Language: Identifiable, Equatable, Sendable {
            /// The language's code.
            public let id: String
            /// `English`; nil when the group has one language.
            public let heading: String?
            public let rows: [Row]
        }

        /// Whose key the group uses (SRC-13).
        public enum Key: Equatable, Sendable {
            /// The one the user saved: the row shows `Saved` and `Remove`.
            case typed
            /// The one the app was built with, as none is saved: the field takes the user's own.
            case builtIn
            /// None: the field asks for one.
            case none
        }

        /// The service's ID: what the key's actions take.
        public let id: String
        /// `Online`; `Online · YouVersion` when there are several services.
        public let title: String
        /// `YouVersion API key`: the key field's label.
        public let keyLabel: String
        /// Whose key is used: the row shows `Saved` and `Remove` for a typed key (never the key),
        /// else the field.
        public let key: Key
        /// The field's prompt: `Paste the key`, or `Paste your own key` over the built-in one.
        public let keyPrompt: String
        /// `Using the built-in key` while it is the one used; nil otherwise.
        public let keyNote: String?
        /// What `Remove` does, as its help: the built-in key is used again when there is one.
        public let removeHelp: String
        /// `Save` is on: a key is typed (spaces and line breaks aside) and none is saved or checked;
        /// over the built-in key too.
        public let canSaveKey: Bool
        /// `Remove` is on: a key is saved and isn't being checked (a removal would race the check).
        /// Never for the built-in key, which can't be removed.
        public let canRemoveKey: Bool
        public let state: State
        /// The state in words: the ask for a key, `Checking the key…`, the count, or the failure.
        public let stateLine: String
        /// `Check Again` is offered: the failure may pass with time (offline, a failed connection,
        /// the service busy or failing), not a key refused.
        public let canCheckAgain: Bool
        /// By the languages' names, each language's rows by name; none unless `ready`.
        public let languages: [Language]

        /// One line of the list under the state line: a language's heading, or a row.
        public enum Line: Identifiable, Equatable, Sendable {
            case heading(id: String, text: String)
            case row(Row)

            public var id: String {
                switch self {
                case let .heading(id, _): "heading." + id
                case let .row(row): row.id
                }
            }
        }

        /// The languages' headings and rows in one sequence, as the list draws them: a list's
        /// rows nested two levels deep weren't drawn when they arrived after the list.
        public var lines: [Line] {
            languages.flatMap { language in
                (language.heading.map { [Line.heading(id: language.id, text: $0)] } ?? []) + language.rows.map(Line.row)
            }
        }

        /// `25 translations available to this key`, `1 translation…`, `No translations…`.
        static func countLine(_ count: Int) -> String {
            switch count {
            case 0: "No translations available to this key"
            case 1: "1 translation available to this key"
            default: "\(count) translations available to this key"
            }
        }
    }

    /// `Remove "Translation"?`, asked before the file is deleted.
    public struct PendingRemoval: Equatable, Sendable {
        public let id: String
        public let title: String
        public let message: String
    }

    /// The numberings `Import…` and an installed or imported row offer.
    static let numberingChoices = TranslationCatalog.schemes.map { NumberingChoice(scheme: $0, title: numberingName($0)) }

    /// The row selected: the one `Add` just kept.
    public var selectedID: String?
    /// Why the last file chosen to import can't be read, in one sentence; nil once another file
    /// is chosen or can be read.
    public private(set) var importRefusal: String?
    /// The import step, while a file that can be read is being confirmed; nil otherwise.
    public private(set) var importStep: ImportStep?
    /// `Remove…` asked and not answered.
    public private(set) var pendingRemoval: PendingRemoval?
    /// Why the last numbering choice, removal, or saving or removing of the key failed, in one
    /// sentence; nil otherwise.
    public private(set) var failure: String?
    /// Each key field's text by service ID, as typed; never shown back, kept only until `Save`.
    public var keyDrafts: [String: String] = [:]
    /// The services with a key saved, as the store said when the sheet opened, and as the sheet's
    /// own `Save` and `Remove` changed it since.
    private var savedKeys: Set<String>
    /// The services the app was built with a key for (SRC-13); they never change.
    private let builtInKeys: Set<String>
    /// The service whose `Online` group the sheet opens scrolled to: the first whose key isn't
    /// saved while the list uses one of its translations, so the failed-load notice sent the
    /// operator here; nil to open at the top. The view scrolls once and says so
    /// (`scrolledToOnline()`), so a rebuilt list never scrolls again. The screenshot walk sets it
    /// to show the group after a key was saved.
    public internal(set) var opensAtOnline: String?
    /// What VoiceOver says next: a refusal, a failure, or the end of the key's check.
    /// `announcementCount` grows with each, so the same sentence is said again too.
    public private(set) var announcement: String?
    public private(set) var announcementCount = 0
    /// The failure shown when `Check Again` was last pressed, by service ID: the same one coming
    /// back says so.
    private var failuresAtCheckAgain: [String: OnlineError] = [:]
    @ObservationIgnored private weak var model: AppModel?
    /// The catalog's online services, one group each, in its order.
    @ObservationIgnored private let services: [OnlineService]
    /// The sheet was closed: nothing arriving later changes it.
    @ObservationIgnored private var isClosed = false

    init(model: AppModel) {
        self.model = model
        services = model.catalog.onlineServices
        let savedKeys = Set(services.filter { model.keys.origin(for: $0) == .typed }.map(\.id))
        let builtInKeys = Set(services.filter { model.keys.hasBuiltInKey(for: $0) }.map(\.id))
        self.savedKeys = savedKeys
        self.builtInKeys = builtInKeys
        opensAtOnline = services.first { service in
            !savedKeys.contains(service.id) && !builtInKeys.contains(service.id)
                && model.workspace.translationIDs.contains { service.translation(in: $0) != nil }
        }?.id
    }

    // MARK: - What the sheet shows

    /// The sections in order, each with its rows by name. Until the first listing ends only the
    /// bundled translations are known, by name.
    public var sections: [Section] {
        guard let model else { return [] }
        let isListing = model.isListingTranslations
        let folders = model.bibleFolders.map { Self.shown($0, home: model.home) }
        return [TranslationCatalog.Entry.Group.bundled, .proPresenter, .imported].map { group in
            let rows = model.listedTranslations.map { $0.filter { $0.group == group }.map { row(for: $0, in: model) } }
                ?? (group == .bundled ? Self.bundledRows : [])
            let isInstalled = group == .proPresenter
            return Section(title: group.title, rows: rows, folders: isInstalled ? folders : [],
                           listingText: isInstalled && isListing ? "Looking for ProPresenter's Bibles…" : nil,
                           emptyText: isInstalled && !isListing && model.listedTranslations != nil && rows.isEmpty
                               ? "No Bibles are installed in ProPresenter on this Mac." : nil)
        }
    }

    /// Why the app's own folder was refused, in one sentence; nil when it wasn't. `Import…` is off.
    public var storeProblem: String? { model?.translationsProblem }

    /// `Import…` is on: the folder isn't refused and no step is open.
    public var canImport: Bool { !isClosed && storeProblem == nil && importStep == nil }

    /// `Done`, ⎋ and the step's `Cancel` are on: no `Add` is waiting for the store, so its answer
    /// (a refusal included) always lands on the step in view.
    public var canClose: Bool { importStep?.isAdding != true }

    private func row(for entry: TranslationCatalog.Entry, in model: AppModel) -> Row {
        var warning: String?
        var numbering: String?
        if case .unavailable(let sentence) = entry.state {
            warning = sentence.capitalizedSentence
        } else if !entry.scheme.isEmpty {
            numbering = Self.numberingName(entry.scheme)
        }
        let removal: Removal? = entry.group != .imported ? nil
            : model.listUses(entry.id) ? .off(help: "The list uses this translation") : .allowed
        return Row(id: entry.id, name: entry.name, shortName: entry.shortName, language: entry.language,
                   numbering: numbering, numberingChoices: entry.schemeCanChange && warning == nil ? Self.numberingChoices : [],
                   warning: warning, notes: entry.notes, removal: removal, scheme: entry.scheme)
    }

    /// The bundled translations by name only: what is known before the first listing ends.
    private static var bundledRows: [Row] {
        BundledTranslations.ids.map { id in
            Row(id: id, name: BundledTranslations.names[id] ?? id, shortName: "", language: "", numbering: nil,
                numberingChoices: [], warning: nil, notes: [], removal: nil, scheme: "")
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// `Synodal (rsc)`, `English (eng)`.
    static func numberingName(_ scheme: String) -> String {
        switch scheme {
        case "rsc": "Synodal (rsc)"
        case "eng": "English (eng)"
        default: scheme
        }
    }

    /// The folder's path with the home folder as `~`.
    private static func shown(_ folder: URL, home: URL) -> String {
        let home = home.standardizedFileURL.path
        let path = folder.standardizedFileURL.path
        return path == home || path.hasPrefix(home + "/") ? "~" + path.dropFirst(home.count) : path
    }

    // MARK: - The online group (E11-T04)

    /// The groups, after the three sections, one per online service in the catalog's order; none
    /// when the catalog has no online service.
    public var onlineGroups: [OnlineGroup] {
        guard let model else { return [] }
        return services.map { group(for: $0, in: model) }
    }

    private func group(for service: OnlineService, in model: AppModel) -> OnlineGroup {
        let hasBuiltInKey = builtInKeys.contains(service.id)
        let key: OnlineGroup.Key = savedKeys.contains(service.id) ? .typed : hasBuiltInKey ? .builtIn : .none
        let state: OnlineGroup.State
        var line: String
        var canCheckAgain = false
        var rows: [Row] = []
        if key == .none {
            state = .noKey
            line = "Add a \(service.name) API key to use its translations."
        } else if model.isListingOnline || model.onlineListing == nil {
            // Not the count of the listing before: it may be another key's.
            state = .checking
            line = "Checking the key…"
        } else if let error = model.onlineListing?.problems[service.id] {
            state = .failed
            line = error.sentence(themeFile: "").capitalizedSentence
            canCheckAgain = Self.passesWithTime(error)
            // The same failure back after `Check Again` (inside the service's cool-down it comes
            // at once): said, so the press doesn't look dead.
            if error == failuresAtCheckAgain[service.id] { line += " (still the same: wait a minute, then check again)" }
        } else {
            let entries = (model.onlineListing?.entries ?? []).filter { service.translation(in: $0.id) != nil }
            rows = entries.map { onlineRow(for: $0, in: model) }
            state = .ready(count: rows.count)
            line = OnlineGroup.countLine(rows.count)
        }
        let isOn = !isClosed && !model.isListingOnline
        let online = TranslationCatalog.Entry.Group.online.title
        return OnlineGroup(id: service.id, title: services.count > 1 ? "\(online) · \(service.name)" : online,
                           keyLabel: "\(service.name) API key", key: key,
                           keyPrompt: key == .builtIn ? "Paste your own key" : "Paste the key",
                           keyNote: key == .builtIn ? "Using the built-in key" : nil,
                           removeHelp: "Delete the key from this Mac's Keychain" + (hasBuiltInKey ? " and use the built-in key again" : ""),
                           canSaveKey: isOn && key != .typed && !Self.trimmed(keyDrafts[service.id] ?? "").isEmpty,
                           canRemoveKey: isOn && key == .typed,
                           state: state, stateLine: line, canCheckAgain: canCheckAgain, languages: Self.byLanguage(rows))
    }

    /// A key is saved for the service.
    public func keySaved(for serviceID: String) -> Bool {
        savedKeys.contains(serviceID)
    }

    /// `Save` in a service's group: keeps the typed key, without its spaces and line breaks, in
    /// the store; the field is emptied and the planner tries the online translations again
    /// (`retryOnline`). A refusal of the store is `failure`, and what was typed stays.
    public func saveKey(for serviceID: String) {
        guard let model, let service = services.first(where: { $0.id == serviceID }),
              group(for: service, in: model).canSaveKey else { return }
        failure = nil
        guard model.keys.setKey(Self.trimmed(keyDrafts[serviceID] ?? ""), for: service) else {
            fail("Can't save the key: the Keychain refused it")
            return
        }
        keyDrafts[serviceID] = nil
        savedKeys.insert(serviceID)
        failuresAtCheckAgain[serviceID] = nil
        model.retryOnline()
    }

    /// `Remove` in a service's group: deletes the key from the store, with no question (it can be
    /// pasted again), and the planner tries the online translations again. A refusal of the store
    /// is `failure`.
    public func removeKey(for serviceID: String) {
        guard let model, let service = services.first(where: { $0.id == serviceID }),
              group(for: service, in: model).canRemoveKey else { return }
        failure = nil
        guard model.keys.setKey(nil, for: service) else {
            fail("Can't remove the key: the Keychain refused it")
            return
        }
        savedKeys.remove(serviceID)
        failuresAtCheckAgain[serviceID] = nil
        model.retryOnline()
    }

    /// The view scrolled to the `Online` group: it does so once, so it doesn't again.
    func scrolledToOnline() {
        opensAtOnline = nil
    }

    /// The online listing ended while the sheet was open: each group's count or failure is said
    /// (the same failure again too, as after `Check Again` inside the cool-down), in one sentence.
    func onlineListingEnded() {
        guard !isClosed else { return }
        let ended = onlineGroups.filter { group in
            switch group.state {
            case .ready, .failed: true
            case .noKey, .checking: false
            }
        }
        guard !ended.isEmpty else { return }
        announce(ended.count == 1 ? ended[0].stateLine : ended.map { "\($0.keyLabel): \($0.stateLine)" }.joined(separator: ". "))
    }

    private func fail(_ sentence: String) {
        failure = sentence
        announce(sentence)
    }

    private func announce(_ sentence: String?) {
        guard let sentence else { return }
        announcement = sentence
        announcementCount += 1
    }

    /// `Check Again`, beside a service's failure that may pass with time: lists the groups again,
    /// and the planner tries the online translations again.
    public func checkAgain(for serviceID: String) {
        guard let model, !isClosed, onlineGroups.first(where: { $0.id == serviceID })?.canCheckAgain == true else { return }
        failuresAtCheckAgain[serviceID] = model.onlineListing?.problems[serviceID]
        model.retryOnline()
    }

    /// An online translation's row: as an installed Bible's, with its notice once the list has
    /// loaded it. The sheet loads nothing: a translation not chosen shows none.
    private func onlineRow(for entry: TranslationCatalog.Entry, in model: AppModel) -> Row {
        var row = row(for: entry, in: model)
        row.notice = model.translations.first { $0.id == entry.id }?.attribution.flatMap(Self.paragraph)
        return row
    }

    /// The rows by the languages' names, each language's by name; a heading for each only when
    /// there are two or more.
    private static func byLanguage(_ rows: [Row]) -> [OnlineGroup.Language] {
        let languages = Dictionary(grouping: rows, by: \.language)
            .map { (code: $0.key, name: AppModel.languageName($0.key), rows: $0.value) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        return languages.map { language in
            OnlineGroup.Language(id: language.code, heading: languages.count > 1 ? language.name : nil,
                                 rows: language.rows.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending })
        }
    }

    /// The failures that may pass with time alone, so checking again with the same key may work:
    /// the transient ones, less a missing or refused key, which only a new key changes.
    private static func passesWithTime(_ error: OnlineError) -> Bool {
        switch error {
        case .noKey, .badKey: false
        default: error.isTransient
        }
    }

    /// A notice as one paragraph: its lines trimmed, the empty ones dropped, joined by spaces.
    private static func paragraph(_ notice: String) -> String? {
        let lines = notice.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        return lines.isEmpty ? nil : lines.joined(separator: " ")
    }

    private static func trimmed(_ key: String) -> String {
        key.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Importing (SRC-5)

    /// The file or folder the operator chose in the open panel, read into a draft off the main
    /// actor: the import step when it can be read, `importRefusal` when it can't. Nothing is
    /// written. Nothing while `canImport` is false.
    public func importFile(_ file: URL) {
        guard let model, canImport else { return }
        importRefusal = nil
        let catalog = model.catalog
        model.trackSheetWork { [weak self, weak model] in
            do {
                let draft = try await catalog.draft(for: file)
                guard let self, let model, !self.isClosed else { return }
                let used = Set(BundledTranslations.ids + (model.listedTranslations ?? []).map(\.id))
                self.importStep = ImportStep(draft: draft, usedIDs: used)
            } catch {
                guard let self, !self.isClosed else { return }
                self.importRefusal = Explanation.sentence(of: error, themeFile: "").capitalizedSentence
                self.announce(self.importRefusal)
            }
        }
    }

    /// `Add`: keeps the translation under the info in the step, goes back to the list with its
    /// row selected, and offers it in the pickers at once. The list isn't planned again: it
    /// doesn't use it, and what the planner remembers under that ID is dropped. If the store
    /// refuses the write, the step stays with the sentence. Nothing while the step is off.
    public func addImport() {
        guard let model, !isClosed, let step = importStep, step.canAdd, !step.isAdding else { return }
        step.begin()
        let catalog = model.catalog
        let (draft, info) = (step.draft, step.info)
        model.trackSheetWork { [weak self, weak model] in
            do {
                let entry = try await catalog.add(draft, as: info)
                guard let model else { return }
                model.forgetTranslation(entry.id)
                await model.listTranslations().value
                guard let self, !self.isClosed else { return }
                self.selectedID = entry.id
                self.importStep = nil
            } catch {
                step.fail(Explanation.sentence(of: error, themeFile: "").capitalizedSentence)
            }
        }
    }

    /// `Cancel` in the import step: the draft goes, the sheet stays. Nothing while `canClose` is false.
    public func cancelImport() {
        guard canClose else { return }
        importStep = nil
    }

    // MARK: - Removing

    /// `Remove…` on a row: asks first. Nothing for a translation the list uses, or one that isn't imported.
    public func requestRemoval(of id: String) {
        guard !isClosed, let row = sections.flatMap(\.rows).first(where: { $0.id == id }), row.removal == .allowed else { return }
        pendingRemoval = PendingRemoval(id: id, title: "Remove \"\(row.name)\"?", message: "Its file is deleted from the app's folder.")
    }

    public func cancelRemoval() {
        pendingRemoval = nil
    }

    /// `Remove` in the question: the file is deleted, the planner forgets the translation, and the
    /// next listing drops its row. A failure is `failure`.
    public func confirmRemoval() {
        guard let model, !isClosed, let pending = pendingRemoval, !model.listUses(pending.id) else { return }
        pendingRemoval = nil
        failure = nil
        let catalog = model.catalog
        model.trackSheetWork { [weak self, weak model] in
            do {
                try await catalog.remove(pending.id)
                model?.forgetTranslation(pending.id)
            } catch {
                self?.fail(Explanation.sentence(of: error, themeFile: "").capitalizedSentence)
            }
            await model?.listTranslations().value
            if self?.selectedID == pending.id { self?.selectedID = nil }
        }
    }

    // MARK: - The numbering

    /// The numbering chosen on a row. The catalog keeps it (an imported file is written again, an
    /// installed Bible's choice goes in the store's); when the list uses the translation it is
    /// loaded again and the list planned once more, and otherwise nothing is planned. Not undone.
    public func setNumbering(_ scheme: String, for id: String) {
        guard let model, !isClosed else { return }
        failure = nil
        let catalog = model.catalog
        model.trackSheetWork { [weak self, weak model] in
            do {
                try await catalog.setScheme(scheme, for: id)
                guard let model else { return }
                model.forgetTranslation(id)
                if model.listUses(id) { model.replan() }
            } catch {
                self?.fail(Explanation.sentence(of: error, themeFile: "").capitalizedSentence)
            }
            await model?.listTranslations().value
        }
    }

    // MARK: - Closing

    /// Drops the draft and anything still arriving: closing writes nothing.
    fileprivate func close() {
        isClosed = true
        importStep = nil
        pendingRemoval = nil
        keyDrafts = [:]
    }
}

/// The import step: what a file holds and the form to confirm or change its info, filled with
/// the draft's proposal. `problem` is the first rule the form breaks, which turns `Add` off.
@MainActor @Observable
public final class ImportStep {
    public var id: String
    public var name: String
    public var shortName: String
    public var language: String
    /// `rsc` or `eng`.
    public var scheme: String
    /// Why the store refused to keep the translation, in one sentence; nil otherwise.
    public private(set) var refusal: String?
    /// `Add` was pressed and the store hasn't answered.
    public private(set) var isAdding = false
    @ObservationIgnored let draft: TranslationImport.Draft
    /// The IDs of the other sources the listing knew when the file was read.
    @ObservationIgnored private let usedIDs: Set<String>

    init(draft: TranslationImport.Draft, usedIDs: Set<String>) {
        self.draft = draft
        self.usedIDs = usedIDs
        let proposed = draft.proposed
        id = proposed.id
        name = proposed.name
        shortName = proposed.shortName
        language = proposed.language
        scheme = proposed.numbering.scheme
    }

    /// The numberings the pop-up offers.
    public var numberingChoices: [TranslationsSheet.NumberingChoice] { TranslationsSheet.numberingChoices }

    /// What the file holds: `66 books, 1,189 chapters, 31,102 verses`.
    public var summary: String {
        let counts = draft.counts
        return [Self.counted(counts.books, "book"), Self.counted(counts.chapters, "chapter"), Self.counted(counts.verses, "verse")]
            .joined(separator: ", ")
    }

    /// The first rule the form breaks, in one sentence; nil when it breaks none.
    public var problem: String? {
        do throws(TranslationImportError) {
            _ = try TranslationImport.confirm(draft, as: info, usedIDs: usedIDs)
            return nil
        } catch {
            return error.sentence.capitalizedSentence
        }
    }

    /// `Add` is on.
    public var canAdd: Bool { problem == nil && !isAdding }

    /// The draft's info with what the form says.
    var info: TranslationInfo {
        var info = draft.proposed
        info.id = id
        info.name = name
        info.shortName = shortName
        info.language = language
        info.numbering.scheme = scheme
        return info
    }

    fileprivate func begin() {
        refusal = nil
        isAdding = true
    }

    fileprivate func fail(_ sentence: String) {
        refusal = sentence
        isAdding = false
    }

    private static func counted(_ count: Int, _ noun: String) -> String {
        let number = count.formatted(.number.locale(Locale(identifier: "en_US")))
        return "\(number) \(noun)\(count == 1 ? "" : "s")"
    }
}

extension AppModel {
    /// `Translations…` is on: no sheet is open.
    public var canOpenTranslationsSheet: Bool { !isShowingSheet }

    /// `Translations…` in the inspector and the app menu. Lists the catalog again, so the notes of
    /// a Bible loaded since are read; nothing while a sheet is open.
    public func openTranslationsSheet() {
        guard canOpenTranslationsSheet else { return }
        commitEditing()
        translationsSheet = TranslationsSheet(model: self)
        listTranslations()
    }

    /// `Done`: the list's choices stay; a draft goes, and nothing is written. Nothing while an
    /// `Add` runs (`TranslationsSheet.canClose`).
    public func closeTranslationsSheet() {
        guard translationsSheet?.canClose != false else { return }
        translationsSheet?.close()
        translationsSheet = nil
    }
}
