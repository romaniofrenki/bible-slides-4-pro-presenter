import CoreGraphics
import Foundation
import Observation
import ProPresenterFormat
import SlidesCore

/// The theme sheet (TH-3): the theme file, one or two languages, the preset for that case, and
/// the mapping itself: the layout and a box per slot, a picture of the layout and a sample slide.
///
/// The guess, the check and the store are the core's (`guessedMapping`, `check(in:languages:)`,
/// `PresetStore`); the sheet only keeps what is being edited. Each language case keeps its own
/// mapping while the sheet is open. Nothing reaches the list until the sheet closes
/// (`requestClose`, then `AppModel.closeThemeSheet`), except a deleted preset the list uses: it
/// falls back at once.
@MainActor @Observable
public final class ThemeSheet {
    /// A box a slot's pop-up offers: `Passage · 80 pt · 1800 × 640 at 60, 180`.
    public struct BoxChoice: Identifiable, Equatable, Sendable {
        public var id: Box.ID
        public var title: String
        /// The title as VoiceOver reads it: `Passage, 80 points, 1800 by 640, at 60, 180`.
        public var spokenTitle: String
    }

    /// One slot's row: its label, the box chosen for it, the boxes offered and why it can't be used.
    public struct SlotRow: Identifiable, Equatable, Sendable {
        public var slot: Slot
        /// `Verse`, `Reference`; with two languages `Language 1 verse` … `Language 2 reference`.
        public var title: String
        /// Nil: no box (or one the layout doesn't have).
        public var boxID: Box.ID?
        public var boxes: [BoxChoice]
        /// The check's sentence about this slot; nil when it has none.
        public var problem: String?

        public var id: Slot { slot }
    }

    public struct LayoutChoice: Identifiable, Equatable, Sendable {
        public var id: Layout.ID
        public var name: String
    }

    /// The layout drawn at its proportions: every text box, the mapped ones named by their slots.
    public struct LayoutPicture: Equatable, Sendable {
        public struct Outline: Identifiable, Equatable, Sendable {
            public var id: Box.ID
            /// On the layout's canvas, in points.
            public var frame: CGRect
            /// The box's shown name.
            public var name: String
            /// The slots it is mapped to (`Verse`, or `Verse, Reference` for a box used twice);
            /// nil when it isn't mapped.
            public var slots: String?
        }

        public var size: CGSize
        public var outlines: [Outline]
        /// The mapping in words, for VoiceOver: `Verse: Passage, Reference: Source`.
        public var spokenMapping: String
    }

    /// The fixed sample the sample slide shows: one verse of the bundled public-domain
    /// translations, the Synodal for language 1 and the KJV for language 2.
    nonisolated static let sampleReference = "Ин 3:16"
    nonisolated static let sampleTranslationIDs = ["russyn", "kjv"]

    /// 1 or 2: which case the sheet shows and edits.
    public private(set) var languages: Int
    /// `Save…` on a mapping not saved yet, or `Save As…`, asks for a name: the name so far. Nil
    /// when not asking.
    public private(set) var pendingName: String?
    /// `Delete` asks first: `deleteQuestion`, `deleteMessage`.
    public private(set) var pendingDelete = false
    /// `Done` (or ⎋) with changes not saved asks first: `closeQuestion`, `closeMessage`.
    public private(set) var pendingClose = false
    /// Why the last action didn't work, in one sentence: a file that isn't a theme, a name the
    /// store refused. Cleared by the next action; announced each time it is set.
    public private(set) var problem: String? {
        didSet { if let problem { announce(problem) } }
    }
    /// What VoiceOver says next: a problem, a save, a new guess; the same one again too.
    /// `announcementCount` grows with each, so the view announces each.
    public private(set) var announcement: String?
    public private(set) var announcementCount = 0
    /// The sample verse planned through the mapping being edited, with the real measurer: drawn
    /// by the preview (`PreviewModel.picture(of:width:scale:)`). Nil while the mapping can't be
    /// used, while it is planned, or when it couldn't be (`sampleEmptyText`).
    public private(set) var sampleSlide: PreviewSlide?
    /// Why the store's presets can't all be offered, as the store said when it was last read.
    public private(set) var storeProblem: String?

    /// What is being edited for one language case.
    private struct Draft {
        /// The preset it was taken from; nil: a mapping not saved yet.
        var presetID: UUID?
        var mapping: SlotPreset
        /// Filled by the first guess and not saved or touched since.
        var isGuess = false
        /// Changed since it was taken or saved.
        var isEdited = false
    }

    @ObservationIgnored private weak var model: AppModel?
    /// Per language case, once touched; untouched cases start from `startingDraft`.
    private var drafts: [Int: Draft] = [:]
    /// The store's presets for the theme file, per language case: read when the sheet opens and
    /// again after each change it makes.
    private var saved: [Int: [StoredPreset]] = [:]
    /// The file chosen in the sheet while it is read.
    private var readingFile: URL?
    /// Why the newest sample plan gave no slide, in the planner's words.
    private var sampleFailure: String?
    /// A theme shown in place of the model's: the screenshot walk's long names only.
    private var pictureTheme: Theme?
    /// A name is asked for because closing asked to save first: once saved, the sheet closes.
    private var closesAfterSaving = false
    private var readNumber = 0
    private var sampleNumber = 0
    /// The reads and sample plans still running.
    @ObservationIgnored private var running: [Int: Task<Void, Never>] = [:]
    @ObservationIgnored private var taskNumber = 0

    init(model: AppModel) {
        self.model = model
        languages = min(max(model.workspace.translationIDs.count, 1), 2)
        readStore()
        planSample()
    }

    // MARK: - The theme file

    /// The theme's name: its folder's (`Basic theme`) for a file named `Theme`, as ProPresenter
    /// keeps its themes, else the file's.
    public var themeName: String { model.map { Self.themeName(of: $0.themeFile) } ?? "" }

    /// The theme file, the home folder as `~`.
    public var themePath: String {
        ((model?.themeFile.path ?? "") as NSString).abbreviatingWithTildeInPath
    }

    /// A file chosen in the sheet is being read, or the model's theme is.
    public var isReadingTheme: Bool {
        readingFile != nil || model?.isReadingTheme == true
    }

    /// `Reading the theme file "Theme"…` while `isReadingTheme`.
    public var readingText: String? {
        if let readingFile { return "Reading the theme file \"\(readingFile.lastPathComponent)\"…" }
        return model?.themeReadingText
    }

    /// Why the theme file in use can't be read (`Can't find the theme file "Theme"`); nil when it
    /// can. The sheet then offers `Choose…`.
    public var fileProblem: String? { model?.themeProblem?.sentence }

    /// `Looked for <file>`, with `fileProblem`.
    public var lookedFor: String? {
        model?.themeProblem.map { "Looked for \($0.shownPath)" }
    }

    // MARK: - The preset

    /// The presets for this theme file and case: the built-in one where it fits (the store
    /// offers it for `Basic theme`'s file; elsewhere when it checks clean), then the saved ones.
    public var presets: [StoredPreset] { offered(languages) }

    /// The preset being edited; nil: a mapping not saved yet (`unsavedTitle`).
    public var selectedPresetID: UUID? { current.presetID }

    /// The pop-up's title for a mapping not saved yet; nil when a preset is chosen.
    public var unsavedTitle: String? { current.presetID == nil ? "Unsaved Mapping" : nil }

    /// The mapping is the first guess, not saved or touched since.
    public var isGuess: Bool { current.isGuess }

    public var guessText: String? { isGuess ? Self.guessSentence : nil }

    // MARK: - The mapping

    public var layouts: [LayoutChoice] {
        theme?.layouts.map { LayoutChoice(id: $0.id, name: $0.name) } ?? []
    }

    /// The mapping's layout in this theme; nil when it can't be found.
    public var layoutID: Layout.ID? { layout?.id }

    public var layoutName: String { layout?.name ?? current.mapping.layout.name }

    /// The layout can't be found (the check's sentence), or has no text boxes; nil otherwise.
    public var layoutProblem: String? {
        guard let theme else { return nil }
        if let layout {
            return layout.boxes.isEmpty ? "The layout \"\(layout.name)\" has no text boxes" : nil
        }
        return check?.problems.first { $0.slot == nil }.map { sentence($0, in: theme) }
    }

    /// One row per slot of the case, in slot order; none without a theme.
    public var slotRows: [SlotRow] {
        guard let theme, let check else { return [] }
        let choices = layout?.textBoxes.map(Self.choice(of:)) ?? []
        return Self.slots(languages).map { slot in
            SlotRow(slot: slot, title: Self.title(of: slot, languages: languages), boxID: boxID(for: slot),
                    boxes: choices,
                    problem: check.problems.first { $0.concerns(slot) }.map { sentence($0, in: theme) })
        }
    }

    /// The core's check of the mapping for the case; nil without a theme.
    public var check: MappingCheck? {
        theme.map { current.mapping.check(in: $0, languages: languages) }
    }

    /// The check's notes, each a sentence.
    public var notes: [String] {
        check?.notes.map(\.sentence.capitalizedSentence) ?? []
    }

    public var layoutPicture: LayoutPicture? {
        guard let layout else { return nil }
        let rows = slotRows
        let outlines = layout.textBoxes.map { named in
            let slots = rows.filter { $0.boxID == named.id }.map(\.title)
            return LayoutPicture.Outline(id: named.id, frame: named.box.frame, name: named.displayName,
                                         slots: slots.isEmpty ? nil : slots.joined(separator: ", "))
        }
        let spoken = rows.map { row in
            "\(row.title): \(outlines.first { $0.id == row.boxID }?.name ?? "no box")"
        }
        return LayoutPicture(size: layout.size, outlines: outlines, spokenMapping: spoken.joined(separator: ", "))
    }

    /// The sample slide's place when there is none: the mapping can't be used, or the sample
    /// couldn't be planned (the planner's sentence). Nil otherwise: until the sample is planned
    /// the slide's shape is shown, as for a thumbnail.
    public var sampleEmptyText: String? {
        guard theme != nil else { return nil }
        guard check?.isUsable == true else { return "No sample until every slot has its own box." }
        return sampleFailure
    }

    /// The sample slide in words, for VoiceOver: its label and its marks.
    public var sampleSpoken: String? {
        sampleSlide.map { ([$0.label] + ($0.marks.label.map { [$0] } ?? [])).joined(separator: ", ") }
    }

    // MARK: - Saving, deleting and closing

    /// `Save` is on: the mapping can be used, and it is either a saved preset with changes or a
    /// mapping not saved yet (which asks for a name). Never on a built-in preset.
    public var canSave: Bool { saveHold == nil }

    /// Why `Save` is off; nil when it is on.
    public var saveHold: String? {
        guard theme != nil, check?.isUsable == true else { return "Give every slot its own box first" }
        guard let id = current.presetID else { return nil }
        if presets.first(where: { $0.id == id })?.isBuiltIn != false {
            return "A built-in preset can't be changed: save it under a new name"
        }
        return current.isEdited ? nil : "Nothing to save"
    }

    /// The one thing said beside the buttons: that `Done` waits for a file being read, else what
    /// holds `Save` once the mapping was changed. Nil without a theme (the file row says why), on
    /// a mapping not touched, or when nothing holds `Save`.
    public var holdLine: String? {
        if readingFile != nil { return "Wait until the theme file is read" }
        guard theme != nil, current.isEdited else { return nil }
        return saveHold
    }

    /// Why `Save` is off, else what it does.
    public var saveHelp: String {
        saveHold ?? (current.presetID == nil ? "Save this mapping under a name" : "Save the changes to this preset")
    }

    /// `Save…` on a mapping not saved yet (it asks for a name), else `Save`.
    public var saveTitle: String { current.presetID == nil ? "Save…" : "Save" }

    /// `Save As…` is offered beside `Save`: a preset is chosen. On a mapping not saved yet the one
    /// `Save…` asks for the name.
    public var offersSaveAs: Bool { current.presetID != nil }

    /// `Save As…` is on: the mapping can be used.
    public var canSaveAs: Bool { check?.isUsable == true }

    /// `Delete` is on: a saved preset is chosen.
    public var canDelete: Bool { selectedSaved != nil }

    /// `Done` is on: no chosen file is being read (closing then would drop the choice).
    public var canClose: Bool { readingFile == nil }

    /// The question while `pendingDelete`: `Delete the preset "RU only"?`.
    public var deleteQuestion: String? {
        guard pendingDelete, let preset = selectedSaved else { return nil }
        return "Delete the preset \"\(preset.name)\"?"
    }

    public var deleteMessage: String? {
        guard pendingDelete, let preset = selectedSaved else { return nil }
        guard isUsedByTheList(preset.id) else { return "This can't be undone." }
        return presets.contains { $0.isBuiltIn } ? "The list uses it, so it will use the built-in preset instead."
            : "The list uses it. Without it, no preset fits this theme."
    }

    /// The question while `pendingClose`.
    public var closeQuestion: String? { pendingClose ? "Save the mapping before closing?" : nil }

    public var closeMessage: String? {
        guard pendingClose else { return nil }
        guard let preset = presets.first(where: { $0.id == current.presetID }) else {
            return "The new mapping is lost if you don't save it."
        }
        return "Your changes to the preset \"\(preset.name)\" are lost if you don't save them."
    }

    // MARK: - Actions

    /// Shows and edits the case for `languages` (1 or 2); each case keeps its edits.
    public func setLanguages(_ languages: Int) {
        precondition(languages == 1 || languages == 2, "1 or 2 languages")
        guard languages != self.languages else { return }
        self.languages = languages
        pendingName = nil
        pendingDelete = false
        pendingClose = false
        problem = nil
        planSample()
    }

    /// Edits the preset `id` of the pop-up; its unsaved changes before go.
    public func choosePreset(_ id: UUID) {
        guard id != current.presetID || drafts[languages] == nil,
              let preset = presets.first(where: { $0.id == id }) else { return }
        replace(with: Draft(presetID: preset.id, mapping: preset.preset))
    }

    /// `New Mapping`: a new mapping, filled by the first guess.
    public func newPreset() {
        replace(with: guessedDraft(languages))
        announceGuess()
    }

    /// Another layout: its boxes are guessed afresh.
    public func setLayout(_ id: Layout.ID) {
        guard let layout = theme?.layout(id: id), id != layoutID else { return }
        edit { draft in
            let name = draft.presetID == nil ? layout.name : draft.mapping.name
            draft.mapping = layout.guessedMapping(languages: languages).preset
            draft.mapping.name = name
            draft.isGuess = true
        }
        announceGuess()
    }

    /// The box for `slot`, one of the layout's; nil: none.
    public func setBox(_ id: Box.ID?, for slot: Slot) {
        guard let layout, Self.slots(languages).contains(slot) else { return }
        let box = id.flatMap(layout.box(id:))
        guard id == nil || box != nil else { return }
        edit { draft in
            draft.mapping.boxes[slot] = box.map { SlotPreset.Item(name: $0.name, id: $0.id) }
            draft.isGuess = false
        }
    }

    /// Keeps the changes to the saved preset; on a mapping not saved yet, asks for a name. The
    /// guess mark goes once the mapping is saved.
    public func save() {
        guard canSave, let model else { return }
        problem = nil
        guard let id = current.presetID else { return askForName() }
        var draft = current
        do throws(PresetStoreError) {
            try model.presetStore.replace(id, with: draft.mapping)
        } catch {
            problem = error.sentence(themeFile: model.themeFile.lastPathComponent).capitalizedSentence
            return
        }
        draft.isEdited = false
        draft.isGuess = false
        drafts[languages] = draft
        readStore()
        announce("The preset \"\(presets.first { $0.id == id }?.name ?? draft.mapping.name)\" is saved")
        if closesAfterSaving { requestClose() }
    }

    /// `Save As…`: asks for a name.
    public func requestSaveAs() {
        guard canSaveAs else { return }
        askForName()
    }

    /// Saves the mapping as a new preset named `name`, and edits that one. A name the store
    /// refuses (empty, or in use) keeps the question open and says why. So does a name the pop-up
    /// offers already: the built-in preset is offered wherever it fits, but the store counts its
    /// name only for `Basic theme`'s file.
    public func saveAs(name: String) {
        guard canSaveAs, let model else { return }
        var mapping = current.mapping
        mapping.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        do throws(PresetStoreError) {
            if presets.contains(where: { $0.name.caseInsensitiveCompare(mapping.name) == .orderedSame }) {
                throw .nameInUse(mapping.name)
            }
            let stored = try model.presetStore.add(mapping, name: name, themeFile: model.themeFile, languages: languages)
            readStore()
            replace(with: Draft(presetID: stored.id, mapping: stored.preset))
            announce("The preset \"\(stored.name)\" is saved")
        } catch {
            pendingName = name
            problem = error.sentence(themeFile: model.themeFile.lastPathComponent).capitalizedSentence
            return
        }
        if closesAfterSaving { requestClose() }
    }

    public func cancelSaveAs() {
        pendingName = nil
        problem = nil
        closesAfterSaving = false
    }

    /// `Delete`: asks first.
    public func requestDelete() {
        guard canDelete else { return }
        pendingDelete = true
    }

    /// Removes the preset from the store. A preset the list uses falls back to the built-in one
    /// at once: the list is planned again.
    public func confirmDelete() {
        guard pendingDelete, let preset = selectedSaved, let model else { return }
        pendingDelete = false
        do throws(PresetStoreError) {
            try model.presetStore.delete(preset.id)
        } catch {
            problem = error.sentence(themeFile: model.themeFile.lastPathComponent).capitalizedSentence
            return
        }
        problem = nil
        readStore()
        drafts[languages] = nil
        planSample()
        if isUsedByTheList(preset.id) { model.replan() }
    }

    public func cancelDelete() {
        pendingDelete = false
    }

    /// `Done` or ⎋: closes the sheet, unless a case has changes not saved (a changed preset, or
    /// a mapping not saved yet); then that case is shown and the sheet asks first. Nothing while
    /// a chosen file is read.
    public func requestClose() {
        guard canClose, let model else { return }
        closesAfterSaving = false
        guard let unsaved = [languages, 3 - languages].first(where: hasChangesNotSaved) else {
            return model.closeThemeSheet()
        }
        setLanguages(unsaved)
        pendingClose = true
    }

    /// `Save…`: saves the case asked about (a new mapping asks for its name first), then closes,
    /// or asks about the other case. A mapping that can't be used stays open and says why.
    public func saveBeforeClosing() {
        guard pendingClose else { return }
        pendingClose = false
        guard canSave else {
            problem = saveHold
            return
        }
        closesAfterSaving = true
        save()
    }

    /// `Don't Save`: closes; the changes not saved go.
    public func closeWithoutSaving() {
        pendingClose = false
        model?.closeThemeSheet()
    }

    public func cancelClose() {
        pendingClose = false
    }

    /// `Choose…`: reads `file` from a copy, once. A file that can be read becomes the theme file
    /// in use, handed to the model (remembered, not undone), and the sheet starts afresh on it;
    /// one that can't leaves the sheet on the old theme, and `problem` names the file.
    public func chooseThemeFile(_ file: URL) {
        guard let model else { return }
        problem = nil
        readNumber += 1
        let number = readNumber
        readingFile = file
        run { [weak self, weak model] in
            guard let read = await model?.readThemeFile(file) else { return }
            guard let self, number == readNumber else { return }
            readingFile = nil
            switch read {
            case .failure(let failure):
                problem = failure.sentence
            case .success(let theme):
                self.model?.useTheme(theme, from: file)
                themeArrived()
            }
        }
    }

    /// Returns once no read and no sample plan of the sheet is running. For tests.
    func settled() async {
        while let task = running.values.first {
            await task.value
        }
    }

    // MARK: - For the model and the walk

    /// The theme in use was read (opened while it was read) or changed: the sheet starts afresh
    /// on it.
    func themeArrived() {
        drafts = [:]
        pendingName = nil
        pendingDelete = false
        pendingClose = false
        readStore()
        planSample()
        announceGuess()
    }

    /// The screenshot walk only: shows `theme` in place of the model's (its picture of long
    /// names, which no theme file of the walk has). Nothing of it reaches the list.
    func showForPictures(_ theme: Theme) {
        pictureTheme = theme
        saved = [:]
        themeArrived()
    }

    /// The preset to choose for the list per case when the sheet closes: a saved or built-in
    /// preset the workspace doesn't hold already (the built-in by its ID when the list holds
    /// another's, so a fallen-back choice is replaced). Cases left alone, or on a mapping not
    /// saved, keep the list's choice.
    func presetsToChoose() -> (one: UUID??, two: UUID??) {
        func choice(_ languages: Int) -> UUID?? {
            guard let model, let id = drafts[languages]?.presetID else { return .none }
            let held = languages == 1 ? model.workspace.presetID1 : model.workspace.presetID2
            if id == held { return .none }
            if held == nil, id == StoredPreset.builtIns[languages - 1].id { return .none }
            return .some(id)
        }
        return (choice(1), choice(2))
    }

    // MARK: - Inside

    private var theme: Theme? { pictureTheme ?? model?.theme?.theme }

    private var current: Draft { drafts[languages] ?? startingDraft(languages) }

    /// The mapping's layout in the theme, found as the core finds it.
    private var layout: Layout? {
        guard let theme, let mapping = try? SlotPreset(name: "", layout: current.mapping.layout, boxes: [:]).resolve(in: theme)
        else { return nil }
        return theme.layout(id: mapping.layoutID)
    }

    /// The box the mapping gives `slot`, found as the core finds it; nil when it has none there.
    private func boxID(for slot: Slot) -> Box.ID? {
        guard let theme, let item = current.mapping.boxes[slot] else { return nil }
        return try? SlotPreset(name: "", layout: current.mapping.layout, boxes: [slot: item]).resolve(in: theme).boxIDs[slot]
    }

    /// The chosen preset when it is a saved one.
    private var selectedSaved: StoredPreset? {
        guard let id = current.presetID else { return nil }
        return presets.first { $0.id == id && !$0.isBuiltIn }
    }

    /// The case has changes not saved: a changed preset, or a mapping not saved yet (the one
    /// shown counts even untouched: it is the guess the sheet opened on).
    private func hasChangesNotSaved(_ languages: Int) -> Bool {
        guard theme != nil else { return false }
        guard let draft = drafts[languages] ?? (languages == self.languages ? startingDraft(languages) : nil) else {
            return false
        }
        return draft.isEdited || draft.presetID == nil
    }

    private func offered(_ languages: Int) -> [StoredPreset] {
        var list = saved[languages] ?? []
        let builtIn = StoredPreset.builtIns[languages - 1]
        if !list.contains(where: { $0.id == builtIn.id }), let theme,
           builtIn.preset.check(in: theme, languages: languages).isUsable {
            list.insert(builtIn, at: 0)
        }
        return list
    }

    /// A case not touched yet: the list's preset when offered, else the built-in one when
    /// offered, else the first guess.
    private func startingDraft(_ languages: Int) -> Draft {
        let offered = offered(languages)
        let chosen = languages == 1 ? model?.workspace.presetID1 : model?.workspace.presetID2
        let builtIn = StoredPreset.builtIns[languages - 1].id
        guard let preset = offered.first(where: { $0.id == chosen }) ?? offered.first(where: { $0.id == builtIn }) else {
            return guessedDraft(languages)
        }
        return Draft(presetID: preset.id, mapping: preset.preset)
    }

    /// The core's first guess; on a theme without a box to guess, the first layout's.
    private func guessedDraft(_ languages: Int) -> Draft {
        guard let theme else { return Draft(mapping: SlotPreset(name: "", layout: .init(name: ""), boxes: [:])) }
        let guess = theme.guessedMapping(languages: languages) ?? theme.layouts.first?.guessedMapping(languages: languages)
        return Draft(mapping: guess?.preset ?? SlotPreset(name: "", layout: .init(name: ""), boxes: [:]), isGuess: true)
    }

    private func edit(_ change: (inout Draft) -> Void) {
        var draft = current
        change(&draft)
        draft.isEdited = true
        replace(with: draft)
    }

    private func replace(with draft: Draft) {
        drafts[languages] = draft
        pendingName = nil
        pendingDelete = false
        pendingClose = false
        problem = nil
        planSample()
    }

    private func askForName() {
        let name = current.mapping.name
        let inUse = presets.contains { $0.name.caseInsensitiveCompare(name) == .orderedSame }
        pendingName = inUse ? "" : name
    }

    /// The store's presets for the theme file in use, and its problem: read here, never on a look.
    private func readStore() {
        guard let model, pictureTheme == nil else { return }
        saved = [1: model.presetsOffered(languages: 1), 2: model.presetsOffered(languages: 2)]
        storeProblem = model.presetsProblem ?? model.presetStore.load().problem?.capitalizedSentence
    }

    private func isUsedByTheList(_ id: UUID) -> Bool {
        guard let model else { return false }
        return (languages == 1 ? model.workspace.presetID1 : model.workspace.presetID2) == id
    }

    private func sentence(_ problem: MappingProblem, in theme: Theme) -> String {
        problem.sentence(themeFile: model?.themeFile.lastPathComponent ?? "").capitalizedSentence
    }

    private func announce(_ sentence: String) {
        announcement = sentence
        announcementCount += 1
    }

    private func announceGuess() {
        if isGuess { announce(Self.guessSentence) }
    }

    /// Plans the sample verse through the case's mapping off the main actor, with the list's
    /// settings and the model's planner and measurer; only the newest plan is kept.
    private func planSample() {
        sampleNumber += 1
        let number = sampleNumber
        sampleFailure = nil
        guard let model, let theme, check?.isUsable == true else {
            sampleSlide = nil
            return
        }
        var sample = model.workspace
        sample.job.entries = [ListEntry(text: Self.sampleReference)]
        sample.translationIDs = Array(Self.sampleTranslationIDs.prefix(languages))
        sample.typedInID = nil
        let workspace = sample
        let mapping = current.mapping
        let presets = languages == 1 ? (mapping, SlotPreset.basicThemeDouble) : (SlotPreset.basicThemeSingle, mapping)
        let planner = model.planner, name = model.themeFile.lastPathComponent
        run { [weak self] in
            let plan = await Task.detached {
                await planner.plan(workspace, theme: .success(theme), themeFile: name, presets: presets)
            }.value
            guard let self, number == sampleNumber, let renderer = self.model?.preview.renderer else { return }
            guard let group = plan.output?.deck.groups.first, let entry = group.entryID,
                  let slide = group.slides.first, let layout = theme.layout(id: group.layoutID) else {
                sampleSlide = nil
                sampleFailure = Self.noSample(plan.problem)
                return
            }
            sampleSlide = PreviewSlide(
                id: PreviewSlide.ID(entry: entry, index: 0), number: 1, label: slide.label,
                marks: SlideMarks(slide: slide, layout: layout, slots: plan.slots, renderer: renderer),
                slide: slide, layout: layout)
        }
    }

    private func run(_ work: @escaping @MainActor () async -> Void) {
        taskNumber += 1
        let number = taskNumber
        running[number] = Task {
            await work()
            running[number] = nil
        }
    }

    // MARK: - Words

    private static let guessSentence = "Guessed from the theme. Check the boxes."

    /// `No sample: ` and the planner's sentence, lowercase first and without a full stop.
    private static func noSample(_ problem: String?) -> String {
        var why = problem ?? "the verse gives no slide"
        while why.hasSuffix(".") { why.removeLast() }
        return "No sample: " + why.prefix(1).lowercased() + why.dropFirst()
    }

    /// The slots of a case, in slot order.
    private static func slots(_ languages: Int) -> [Slot] {
        [Slot.Language.first, .second].prefix(languages).flatMap {
            [Slot(role: .verse, language: $0), Slot(role: .reference, language: $0)]
        }
    }

    /// `Verse`; with two languages `Language 2 verse`, as a mark names its box.
    private static func title(of slot: Slot, languages: Int) -> String {
        let role = slot.role == .verse ? "verse" : "reference"
        return languages == 1 ? role.prefix(1).uppercased() + role.dropFirst() : "Language \(slot.language.rawValue) \(role)"
    }

    /// `Passage · 80 pt · 1800 × 640 at 60, 180` and its spoken form: points rounded.
    private static func choice(of named: NamedBox) -> BoxChoice {
        let frame = named.box.frame, size = named.box.style.fontSize
        let points = size == size.rounded() ? String(Int(size)) : String(format: "%.1f", size)
        func whole(_ value: CGFloat) -> Int { Int(value.rounded()) }
        let width = whole(frame.width), height = whole(frame.height), x = whole(frame.minX), y = whole(frame.minY)
        return BoxChoice(id: named.id,
                         title: "\(named.displayName) · \(points) pt · \(width) × \(height) at \(x), \(y)",
                         spokenTitle: "\(named.displayName), \(points) points, \(width) by \(height), at \(x), \(y)")
    }

    nonisolated static func themeName(of file: URL) -> String {
        file.lastPathComponent == "Theme" ? file.deletingLastPathComponent().lastPathComponent : file.lastPathComponent
    }
}

private extension MappingProblem {
    /// The slot a problem is about; nil for the layout's.
    var slot: Slot? {
        switch self {
        case .missing(let slot), .otherLayout(let slot): slot
        case .usedTwice(_, let slots): slots.first
        case .unresolved(.boxNotFound(let slot, _, _)), .unresolved(.ambiguousBox(let slot, _, _)): slot
        case .unresolved: nil
        }
    }

    func concerns(_ slot: Slot) -> Bool {
        if case .usedTwice(_, let slots) = self { return slots.contains(slot) }
        return self.slot == slot
    }
}

extension AppModel {
    /// The theme's name, as the inspector's `Theme` row shows it: `Basic theme`.
    public var themeName: String { ThemeSheet.themeName(of: themeFile) }

    /// The presets in use, as the newest plan took them, one line per language count, each
    /// saying when the chosen preset fell back: `One language: RU only`.
    public var presetsInUseText: String {
        func line(_ count: String, _ inUse: (preset: StoredPreset, fellBack: Bool)) -> String {
            "\(count): \(inUse.preset.name)" + (inUse.fellBack ? " (the chosen preset isn't saved for this theme)" : "")
        }
        return line("One language", presetsInUse.one) + "\n" + line("Two languages", presetsInUse.two)
    }

    /// The Export sheet, the theme sheet or the Translations sheet is open: nothing changes the list
    /// behind it.
    public var isShowingSheet: Bool { exportSheet != nil || themeSheet != nil || translationsSheet != nil }

    /// `Theme…` and `Edit Mapping…` are on: no sheet is open.
    public var canOpenThemeSheet: Bool { !isShowingSheet }

    /// `Theme…` in the inspector, `Edit Mapping…` in the problem bar, the app menu's `Theme…`.
    /// Opens on the list's number of languages; nothing while a sheet is open.
    public func openThemeSheet() {
        guard canOpenThemeSheet else { return }
        // As with `Export…`: an edit in progress is read first; the sheet's sample uses the list.
        commitEditing()
        themeSheet = ThemeSheet(model: self)
    }

    /// Closes the sheet and replans the list once with the presets chosen in it, as one undo
    /// step when a choice changed. Changes not saved go: the store and the list keep what they
    /// had. `ThemeSheet.requestClose` asks first when there are any; this is `Don't Save`.
    /// Nothing while a file chosen in the sheet is read.
    public func closeThemeSheet() {
        guard let sheet = themeSheet, sheet.canClose else { return }
        themeSheet = nil
        let chosen = sheet.presetsToChoose()
        let before = workspace
        change { workspace in
            if case .some(let id) = chosen.one { workspace.presetID1 = id }
            if case .some(let id) = chosen.two { workspace.presetID2 = id }
        }
        // A preset in use may have been saved with changes: the list is planned again anyway.
        if workspace == before { replan() }
    }
}
