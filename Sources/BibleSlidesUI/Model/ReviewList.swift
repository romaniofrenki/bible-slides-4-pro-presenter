import Foundation
import SlidesCore

/// The Review list's actions (IN-6): choosing a candidate, editing an entry in place, adding from
/// the field at the foot of the list, removing the selected entry, `Next Issue`, and what each
/// plain key does while the list has the focus. Every change of the list is one undo step; the
/// focus, the selection and the fields' texts are not undone.
extension AppModel {
    // MARK: - What the pane and the menus read

    /// `Add Reference` (⌘L): in the workspace, while no sheet is open (nothing changes the list
    /// behind one, as `canStartNewList`).
    public var canAddReference: Bool { screen == .workspace && !isShowingSheet }

    /// The `Add` button by the add field (IN-8): the field has text that isn't blank, in the
    /// workspace, and no sheet is open.
    public var canCommitAdd: Bool {
        canAddReference && !addText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// `Remove`: an entry is selected, and no sheet is open.
    public var canRemoveSelection: Bool {
        guard let selection, !isShowingSheet else { return false }
        return workspace.job.entries.contains { $0.id == selection }
    }

    /// `Next Issue` (⌘'): an entry needs attention or a slide has a mark, and no sheet is open.
    public var canGoToNextIssue: Bool { !isShowingSheet && hasIssues }

    /// An entry needs attention or a slide has a mark: the toolbar shows `Next Issue`.
    public var hasIssues: Bool { !issueStops.isEmpty }

    // MARK: - Focus and keys

    /// The workspace appeared: the list takes the focus, or the add field when there is no entry.
    public func reviewAppeared() {
        reviewFocus = workspace.job.entries.isEmpty ? .addField : .list
    }

    /// A part of the pane took the window's focus or lost it, as the pane sees it. The part that
    /// takes it has the keys; a loss counts only for the part that has them (another may have
    /// taken them first). Leaving the row's field reads the edit and claims no focus: whatever
    /// took it (a slide, the inspector) keeps it.
    public func reviewFocusChanged(_ part: ReviewFocus, isFocused: Bool) {
        if isFocused {
            reviewFocus = part
            if part == .addField { builderClosed = false }
            return
        }
        if part == .editing { endEditing(reading: true, focusingList: false) }
        if reviewFocus == part { reviewFocus = nil }
    }

    /// A plain key pressed in the Review pane. It acts only while the list has the focus, and
    /// then every plain key is the list's, so none selects a row by typing: a digit chooses the
    /// selected row's candidate of that number (nothing when it has none), ⌫ (the list's delete
    /// command) removes the selected entry, ↩ edits it in place, any other character does nothing. Returns whether the key was
    /// the list's; elsewhere (a field, the preview) it isn't, and it types.
    public func handleListKey(_ key: ListKey) -> Bool {
        guard reviewFocus == .list, !isShowingSheet else { return false }
        switch key {
        case .digit(let number): if let selection { chooseCandidate(number, for: selection) }
        case .delete: removeSelection()
        case .return: if let selection { beginEditing(selection) }
        case .other: break
        }
        return true
    }

    // MARK: - Fixing

    /// The entry's text rewritten with its candidate `number`'s book name, as one undo step;
    /// nothing when the entry has no such candidate. An edit of that entry in progress ends
    /// unread: its text would be read back over the choice.
    public func chooseCandidate(_ number: Int, for entry: ListEntry.ID) {
        guard let row = reviewRows.first(where: { $0.id == entry }),
              let candidate = row.candidates.first(where: { $0.number == number }) else { return }
        if editingEntry == entry { cancelEditing() }
        fix(entry, text: candidate.text)
        announce("Changed to \(candidate.text)")
    }

    /// `Edit Reference` on a row (its context menu, a double-click, ↩): the entry is there, no sheet
    /// is open, and it isn't being edited already.
    public func canBeginEditing(_ entry: ListEntry.ID) -> Bool {
        !isShowingSheet && editingEntry != entry && workspace.job.entries.contains { $0.id == entry }
    }

    /// `Edit Reference` in the `Entry` menu: the selected entry can be edited.
    public var canEditSelection: Bool { selection.map(canBeginEditing) ?? false }

    /// The `Entry` menu's `Edit Reference`: the selected entry is edited in place.
    public func editSelection() {
        if let selection { beginEditing(selection) }
    }

    /// The `Entry` menu shows ⌘⌫ on `Delete` only while the list has the keys: in a field it deletes
    /// to the start of the line, and a menu's key equivalent would take it from the field.
    public var entryMenuShowsKeys: Bool { reviewFocus == .list }

    /// ↩ on a row, a double-click, `Edit Reference`: its text becomes editable in place, the row
    /// selected. Another entry being edited is committed first.
    public func beginEditing(_ entry: ListEntry.ID) {
        guard canBeginEditing(entry),
              let text = workspace.job.entries.first(where: { $0.id == entry })?.text else { return }
        commitEditing()
        editingEntry = entry
        editText = text
        selection = entry
        reviewFocus = .editing
    }

    /// ↩ in the row's field, or the field left: the text is read. The entry keeps its ID, color
    /// and breaks; when the text holds several references, the first is the entry's and the
    /// others are added after it, all as one undo step. Blank text leaves the entry as it was.
    /// The list takes the focus back.
    public func commitEditing() {
        endEditing(reading: true, focusingList: true)
    }

    /// Esc in the row's field: the entry keeps its text, and the list takes the focus back.
    public func cancelEditing() {
        endEditing(reading: false, focusingList: true)
    }

    private func endEditing(reading: Bool, focusingList: Bool) {
        guard let entry = editingEntry else { return }
        editingEntry = nil
        if focusingList { reviewFocus = .list }
        guard reading else { return }
        let texts = Job(name: workspace.job.name, list: editText).entries.map(\.text)
        guard let first = texts.first else { return }
        let before = workspace
        change { workspace in
            guard let index = workspace.job.entries.firstIndex(where: { $0.id == entry }) else { return }
            workspace.job.entries[index].text = first
            workspace.job.entries.insert(contentsOf: texts.dropFirst().map { ListEntry(text: $0) }, at: index + 1)
        }
        if workspace != before { announce("Changed to \(first)") }
    }

    // MARK: - Adding

    /// ⌘L: the caret goes to the add field.
    public func focusAddField() {
        guard canAddReference else { return }
        commitEditing()
        reviewFocus = .addField
        builderClosed = false
    }

    /// The adding itself: the references of `addText` (several lines, or several on a line, add
    /// several) after the selected entry, or at the end, as one undo step. The last one added is
    /// selected, `addText` is emptied and the field keeps the focus, for the next. Blank text
    /// adds nothing, and nothing is added behind a sheet.
    public func commitAdd() {
        guard canCommitAdd else { return }
        let added = add(addText, after: selection)
        guard let last = added.last else { return }
        addText = ""
        selection = last
        reviewFocus = .addField
        let text = workspace.job.entries.first { $0.id == last }?.text ?? ""
        announce(added.count == 1 ? "Added \(text)" : "Added \(added.count) entries")
    }

    /// ↩ in the add field, and a click on the `Add` button (`canCommitAdd`): `commitAdd`, then the
    /// field starts the next entry on the same book when the list is typed in a translation.
    public func addFromField() {
        let count = workspace.job.entries.count
        commitAdd()
        guard workspace.job.entries.count > count, let source = typedInTranslation,
              let added = workspace.job.entries.first(where: { $0.id == selection })?.text else { return }
        addText = Builder(text: added, source: source).nextEntryText ?? ""
    }

    /// Esc in the add field: its text goes and the builder closes; in an empty field, the list
    /// takes the focus back.
    public func cancelAdd() {
        if addText.isEmpty, !workspace.job.entries.isEmpty {
            reviewFocus = .list
        } else {
            addText = ""
        }
        builderClosed = true
    }

    // MARK: - Removing

    /// `Delete` is on for the entry: it is there, and no sheet is open.
    public func canRemoveEntry(_ entry: ListEntry.ID) -> Bool {
        !isShowingSheet && workspace.job.entries.contains { $0.id == entry }
    }

    /// ⌫ on the list, `Delete` in the `Entry` menu: the selected entry goes.
    public func removeSelection() {
        if let selection { removeEntry(selection) }
    }

    /// `Delete` in a row's context menu, and ⌫: the entry goes, as one undo step, announced. When it
    /// is the selected one the next is selected (the previous at the end), and with none left the
    /// add field takes the focus; another row removed leaves the selection where it is.
    public func removeEntry(_ entry: ListEntry.ID) {
        let entries = workspace.job.entries
        guard canRemoveEntry(entry), let index = entries.firstIndex(where: { $0.id == entry }) else { return }
        let wasSelected = selection == entry
        if editingEntry == entry { editingEntry = nil }
        let next = index + 1 < entries.count ? entries[index + 1].id : index > 0 ? entries[index - 1].id : nil
        remove(entry)
        if wasSelected { selection = next }
        if workspace.job.entries.isEmpty { reviewFocus = .addField }
        announce("Removed \(entries[index].text)")
    }

    // MARK: - Moving (IN-8)

    /// `Move Up` (⌥⌘↑): an entry is selected, it isn't the first, and no sheet is open.
    public var canMoveSelectionUp: Bool { selectedIndex.map { $0 > 0 } ?? false }

    /// `Move Down` (⌥⌘↓): an entry is selected, it isn't the last, and no sheet is open.
    public var canMoveSelectionDown: Bool { selectedIndex.map { $0 < workspace.job.entries.count - 1 } ?? false }

    /// ⌥⌘↑ (`delta` -1) or ⌥⌘↓ (+1): the selected entry moves `delta` places, as one undo step,
    /// and stays selected. Nothing past the list's ends.
    public func moveSelection(by delta: Int) {
        guard let index = selectedIndex, workspace.job.entries.indices.contains(index + delta) else { return }
        move(entries: [index], to: delta > 0 ? index + delta + 1 : index + delta)
        if let moved = selection, let text = workspace.job.entries.first(where: { $0.id == moved })?.text {
            announce("Moved \(text)")
        }
    }

    /// A drag in the list (the shape of the list's `onMove`): the entries at `offsets` go, in
    /// their order, before the entry that is at `destination` now (at the end for the count), as
    /// one undo step. Each keeps its ID and all that hangs on it: its color, mode and breaks. The
    /// moved entry is selected, unless the selection moved with it. Offsets outside the list are
    /// ignored; a move that changes nothing is no step.
    public func move(entries offsets: IndexSet, to destination: Int) {
        let entries = workspace.job.entries
        let moving = offsets.filter(entries.indices.contains)
        guard !isShowingSheet, !moving.isEmpty else { return }
        let destination = min(max(destination, 0), entries.count)
        let moved = moving.map { entries[$0] }
        change { workspace in
            var rest = entries
            for offset in moving.reversed() { rest.remove(at: offset) }
            rest.insert(contentsOf: moved, at: destination - moving.count { $0 < destination })
            workspace.job.entries = rest
        }
        if !moved.contains(where: { $0.id == selection }) { selection = moved[0].id }
    }

    /// The selected entry's place, while it can move: nil without one or behind a sheet.
    private var selectedIndex: Int? {
        guard let selection, !isShowingSheet else { return nil }
        return workspace.job.entries.firstIndex { $0.id == selection }
    }

    /// After an undo or a redo the selected entry may be gone (an addition undone): the nearest
    /// entry before it in `left`, the list as it was, that is still there is selected instead.
    func reselect(leaving left: Workspace) {
        let entries = workspace.job.entries
        guard let selected = selection, !entries.contains(where: { $0.id == selected }) else { return }
        let before = left.job.entries.prefix { $0.id != selected }
        selection = before.last { entry in entries.contains { $0.id == entry.id } }?.id ?? entries.first?.id
    }

    /// Says `sentence` to VoiceOver, even when it is the same as the last.
    private func announce(_ sentence: String) {
        reviewAnnouncement = sentence
        reviewAnnouncementCount += 1
    }

    // MARK: - Next Issue

    /// Every place `Next Issue` stops at (an entry that needs attention, a slide with a mark), in
    /// list order, each with its order: the entry's, and the slide's in its group (-1 for the
    /// entry itself).
    private var issueStops: [(place: (entry: Int, slide: Int), stop: ListPlace)] {
        guard let results = output?.results else { return [] }
        var stops: [(place: (entry: Int, slide: Int), stop: ListPlace)] = []
        for (index, entry) in workspace.job.entries.enumerated() {
            switch results[entry.id] {
            case .notRead, .failed:
                stops.append(((index, -1), .entry(entry.id)))
            case .planned, nil:
                for slide in preview.group(entry.id)?.slides ?? [] where !slide.marks.marks.isEmpty {
                    stops.append(((index, slide.id.index), .slide(entry: entry.id, index: slide.id.index)))
                }
            }
        }
        return stops
    }

    /// ⌘': the next entry that needs attention or slide with a mark after the selected entry
    /// (and its selected slide), in list order, round to the first after the last; a slide is
    /// selected in the preview, with its entry, and scrolled to. An edit in progress is read
    /// first. The list takes the keys for an entry, the preview for a slide. Nothing when there
    /// is none.
    public func nextIssue() {
        guard canGoToNextIssue else { return }
        commitEditing()
        let stops = issueStops
        let entryIndex = selection.flatMap { id in workspace.job.entries.firstIndex { $0.id == id } } ?? -1
        let slideIndex = preview.selectedSlide.flatMap { $0.entry == selection ? $0.index : nil } ?? -1
        guard let next = stops.first(where: { $0.place > (entryIndex, slideIndex) }) ?? stops.first else { return }
        reveal(next.stop)
        // The keys go where it went: the list, so a digit chooses at once, or the preview.
        switch next.stop {
        case .entry:
            reviewFocus = .list
        case .slide:
            reviewFocus = nil
            preview.requestFocus()
        case .translations:
            break // never a stop of Next Issue
        }
    }
}
