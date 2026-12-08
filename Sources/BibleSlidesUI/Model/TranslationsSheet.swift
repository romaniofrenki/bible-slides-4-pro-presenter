import BibleSources
import Foundation
import Observation
import SlidesCore

/// The Translations sheet (SRC-4, SRC-5): the three sections of sources with their state, the
/// folders ProPresenter's Bibles were looked for in, `Import…` with its step, `Remove…` and the
/// numbering choice. A view shows what is here and sends the actions; it computes nothing.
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
    /// Why the last numbering choice or removal failed, in one sentence; nil otherwise.
    public private(set) var failure: String?
    @ObservationIgnored private weak var model: AppModel?
    /// The sheet was closed: nothing arriving later changes it.
    @ObservationIgnored private var isClosed = false

    init(model: AppModel) {
        self.model = model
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
                self?.failure = Explanation.sentence(of: error, themeFile: "").capitalizedSentence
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
                self?.failure = Explanation.sentence(of: error, themeFile: "").capitalizedSentence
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
