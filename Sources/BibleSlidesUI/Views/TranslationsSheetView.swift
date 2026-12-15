import AppKit
import SwiftUI

/// The Translations sheet (`AppModel.translationsSheet`): the sources in three sections, each
/// row with its name, abbreviation, language and numbering (or why it can't be used), the folders
/// ProPresenter's Bibles were looked for in, `Import…` and `Remove…`; then an `Online` group per
/// online service (the key, its state, the key's translations by language); then `Done`. A file chosen to import
/// turns the sheet into the import step (`ImportStepView`). It shows what the model says and
/// sends its actions; nothing here is decided.
struct TranslationsSheetView: View {
    @Environment(AppModel.self) private var model
    let sheet: TranslationsSheet
    /// Where the focus is among the key row's controls: ↩ in the field saves the key and `Done`
    /// gives up ↩ meanwhile; once the key is saved or removed the focus moves to the control that
    /// takes its place, so ↩ is `Done`'s again and VoiceOver's cursor stays in the row.
    @FocusState private var focus: KeyRowFocus?
    /// The service whose key was just saved: the focus goes to its `Remove` once it is on (it is
    /// off while the key is checked).
    @State private var focusRemoveWhenOn: String?
    /// While the sheet opens at an `Online` group: the tops of the list and of the group's title
    /// in the window, so the scroll knows when the title sits at the list's top.
    @State private var listTop: Double?
    @State private var onlineTitleTop: Double?

    /// A service's `Online` title's row, which the list scrolls to.
    private static func onlineID(_ serviceID: String) -> String {
        "translations.online.\(serviceID)"
    }

    var body: some View {
        @Bindable var sheet = sheet
        Group {
            if let step = sheet.importStep {
                ImportStepView(sheet: sheet, step: step)
            } else {
                list(selection: $sheet.selectedID)
            }
        }
        .padding(20)
        .frame(width: 640)
        .lookSheet()
        .screenRegion("translations")
        // A refusal, a failure (the same one again too) and the end of the key's check appear away
        // from the button that caused them.
        .onChange(of: sheet.announcementCount) {
            if let sentence = sheet.announcement { AccessibilityNotification.Announcement(sentence).post() }
        }
        .confirmationDialog(sheet.pendingRemoval?.title ?? "",
                            isPresented: Binding(get: { sheet.pendingRemoval != nil }, set: { if !$0 { sheet.cancelRemoval() } })) {
            Button("Remove", role: .destructive) { sheet.confirmRemoval() }
            Button("Cancel", role: .cancel) { sheet.cancelRemoval() }
        } message: {
            Text(sheet.pendingRemoval?.message ?? "")
        }
    }

    private func list(selection: Binding<String?>) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Translations")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            if let problem = sheet.storeProblem {
                NoticeLine(sentence: problem, label: "Folder refused")
                    .textSelection(.enabled)
                    .screenRegion("translations.problem")
            }
            ScrollViewReader { scroller in
                List(selection: selection) {
                    ForEach(sheet.sections) { section in
                        // The title is the section's first row, not a list header: a header is pinned
                        // and banded by the list, and only the first would be.
                        Section {
                            title(section.title)
                            ForEach(section.rows) { row in
                                TranslationRowView(sheet: sheet, row: row)
                                    .screenRegion("translations.row.\(row.id)")
                            }
                            extras(of: section)
                        }
                    }
                    OnlineSections(groups: sheet.onlineGroups[...]) { onlineSection($0) }
                }
                .listStyle(.inset)
                // The sheet's one group: the list on `raised`, its own ground hidden.
                .scrollContentBackground(.hidden)
                .background(Look.raised)
                .clipShape(.rect(cornerRadius: Look.corner))
                // Fixed: with a `minHeight`, the sheet opens at it (220, as `56` showed), not at the ideal.
                .frame(height: 440)
                .screenRegion("translations.list")
                .onGeometryChange(for: Double.self) { $0.frame(in: .global).minY } action: { listTop = $0 }
                // Once, when the sheet opens: what changes in the list later never moves it. Scrolled at
                // once, and again each time a layout pass moves the `Online` title (rows above it are
                // measured late, a long notice among them, and a scroll made while the sheet comes in
                // can be lost), until the title sits at the list's top and a pass goes by without
                // moving it. A group too near the end to reach the top stops after `scrollTime`. Then
                // the model forgets the scroll.
                .onAppear {
                    if let service = sheet.opensAtOnline { scroller.scrollTo(Self.onlineID(service), anchor: .top) }
                }
                .onChange(of: onlineTitleTop) {
                    if let service = sheet.opensAtOnline { scroller.scrollTo(Self.onlineID(service), anchor: .top) }
                }
                .task {
                    guard let service = sheet.opensAtOnline else { return }
                    let end = ContinuousClock.now + Self.scrollTime
                    while ContinuousClock.now < end {
                        scroller.scrollTo(Self.onlineID(service), anchor: .top)
                        let top = onlineTitleTop
                        // Two turns of the run loop: the layout pass of the list is one of them.
                        await nextRunLoopTurn()
                        await nextRunLoopTurn()
                        if onlineTitleTop == top, onlineTitleIsAtTop { break }
                        try? await Task.sleep(for: .milliseconds(20))
                    }
                    sheet.scrolledToOnline()
                }
            }
            // Under the list, so a refusal is in view however far the list is scrolled.
            if let refusal = sheet.importRefusal {
                NoticeLine(sentence: refusal, label: "File not taken")
                    .textSelection(.enabled)
                    .screenRegion("translations.refusal")
            }
            if let failure = sheet.failure {
                NoticeLine(sentence: failure, label: "Not done")
                    .textSelection(.enabled)
                    .screenRegion("translations.failure")
            }
            HStack(spacing: 8) {
                Spacer()
                Button("Done") { model.closeTranslationsSheet() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(focus?.isKeyField == true ? nil : .defaultAction)
                    .disabled(!sheet.canClose)
                    .help("Close (↩)")
            }
            .background {
                // ⎋ closes it too, as `Done` does: a button has one key, and `Done`'s is ↩.
                Button("Close") { model.closeTranslationsSheet() }
                    .keyboardShortcut(.cancelAction)
                    .disabled(!sheet.canClose)
                    .opacity(0)
                    .focusable(false)
                    .accessibilityHidden(true)
            }
            .screenRegion("translations.buttons")
        }
    }

    /// The longest the opening scroll goes on for a group that never reaches the list's top.
    private static let scrollTime = Duration.seconds(1)

    /// The `Online` title the sheet opens at sits at the list's top (under its top inset).
    private var onlineTitleIsAtTop: Bool {
        guard let listTop, let onlineTitleTop else { return false }
        return abs(onlineTitleTop - listTop) <= Self.topInset
    }

    /// The list's inset above its first row, and some slack.
    private static let topInset = 12.0

    /// Returns after the main run loop has gone round once: what the views asked to lay out is laid out.
    private func nextRunLoopTurn() async {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async { continuation.resume() }
        }
    }

    /// A group's title: the section's first row.
    private func title(_ title: String) -> some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.top, 8)
            .accessibilityAddTraits(.isHeader)
            .selectionDisabled()
    }

    /// A service's `Online` group: its title, the key row with the state line under it, then, once
    /// the key is checked, its translations under their languages' headings (when there are several).
    @ViewBuilder
    private func onlineSection(_ online: TranslationsSheet.OnlineGroup) -> some View {
        Section {
            title(online.title)
                // Only while the sheet opens at this group: the scroll waits on these moves.
                .onGeometryChange(for: Double.self) { $0.frame(in: .global).minY } action: { minY in
                    if sheet.opensAtOnline == online.id { onlineTitleTop = minY }
                }
                // Last, so the list's row carries the ID that `scrollTo` looks for.
                .id(Self.onlineID(online.id))
            VStack(alignment: .leading, spacing: 4) {
                OnlineKeyRow(sheet: sheet, group: online, focus: $focus, focusRemoveWhenOn: $focusRemoveWhenOn)
                    .screenRegion("translations.online.\(online.id).key")
                OnlineKeyNote(group: online)
                OnlineStateLine(sheet: sheet, group: online)
                    .screenRegion("translations.online.\(online.id).state")
            }
            .selectionDisabled()
            ForEach(online.lines) { line in
                switch line {
                case let .heading(_, text):
                    Text(text)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.top, 8)
                        .accessibilityAddTraits(.isHeader)
                        .selectionDisabled()
                case let .row(row):
                    TranslationRowView(sheet: sheet, row: row)
                        .screenRegion("translations.row.\(row.id)")
                }
            }
        }
    }

    /// What follows a section's rows: where ProPresenter's Bibles were looked for and the spinner
    /// or the empty text, `Import…` and the sentence about the last file.
    @ViewBuilder
    private func extras(of section: TranslationsSheet.Section) -> some View {
        if let listing = section.listingText {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(listing).foregroundStyle(.secondary)
            }
            .selectionDisabled()
            .screenRegion("translations.listing")
        }
        if let empty = section.emptyText {
            Text(empty)
                .foregroundStyle(.secondary)
                .selectionDisabled()
                .screenRegion("translations.empty")
        }
        if !section.folders.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text("Looked in")
                ForEach(section.folders, id: \.self) { folder in
                    Text(folder)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                        .help(folder)
                }
            }
            .font(.callout)
            .foregroundStyle(.secondary)
            .selectionDisabled()
            .screenRegion("translations.folders")
        }
        if section.title == "Imported" {
            VStack(alignment: .leading, spacing: 8) {
                Button("Import…") { chooseFile() }
                    .help("Choose a translation file, a ZIP or a folder of USFM files")
                    .disabled(!sheet.canImport)
                    .screenRegion("translations.import")
            }
            .selectionDisabled()
        }
    }

    /// The standard open panel for one file or folder, as a sheet on this sheet. It makes no
    /// folder: nothing is written from here. The file goes to the model, which says what it holds
    /// or why it can't be read.
    private func chooseFile() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.canCreateDirectories = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Choose"
        let sheet = sheet
        let chosen = { (response: NSApplication.ModalResponse) in
            if response == .OK, let file = panel.url { sheet.importFile(file) }
        }
        if let window = NSApp.keyWindow {
            panel.beginSheetModal(for: window, completionHandler: chosen)
        } else {
            chosen(panel.runModal())
        }
    }
}

/// One source: its name over its abbreviation and language, then at the trailing edge its
/// numbering (a pop-up, or plain text for a bundled translation) and `Remove…` for an imported
/// one. A source that can't be used has the warning mark and its sentence in place of the
/// numbering, and the notes of one that was loaded are under it.
private struct TranslationRowView: View {
    let sheet: TranslationsSheet
    let row: TranslationsSheet.Row

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.name)
                    if !row.detail.isEmpty {
                        Text(row.detail)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 12)
                VStack(alignment: .trailing, spacing: 2) {
                    HStack(spacing: 8) {
                        numbering
                        if let removal = row.removal { removeButton(removal) }
                    }
                    if case .off(let why)? = row.removal {
                        // Why `Remove…` is off, under the button, not only on hover.
                        Text(why)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if let warning = row.warning {
                NoticeLine(sentence: warning, label: "Can't be used")
                    .textSelection(.enabled)
            }
            if let notice = row.notice {
                // The licence's notice: shown whole, never cut or only in a tooltip.
                Text(notice)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(row.notes, id: \.self) { note in
                Text(note)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(row.name)
    }

    /// The label of the right-hand column, so `English (eng)` isn't read as a second language.
    private var numberingLabel: some View {
        Text("Numbered as").foregroundStyle(.secondary).fixedSize()
    }

    @ViewBuilder
    private var numbering: some View {
        if !row.numberingChoices.isEmpty {
            HStack(spacing: 6) {
                numberingLabel.accessibilityHidden(true)
                Picker("Numbering", selection: Binding(get: { row.scheme }, set: { sheet.setNumbering($0, for: row.id) })) {
                    ForEach(row.numberingChoices) { choice in
                        Text(choice.title).tag(choice.scheme)
                    }
                }
                .labelsHidden()
                .fixedSize()
                .accessibilityLabel("Numbering")
            }
        } else if let numbering = row.numbering {
            HStack(spacing: 4) {
                numberingLabel
                Text(numbering)
            }
            .foregroundStyle(.secondary)
            .accessibilityElement(children: .combine)
        }
    }

    private func removeButton(_ removal: TranslationsSheet.Removal) -> some View {
        let help: String
        let isOn: Bool
        switch removal {
        case .allowed: (help, isOn) = ("Delete this translation's file from the app's folder", true)
        case .off(let why): (help, isOn) = (why, false)
        }
        return Button("Remove…") { sheet.requestRemoval(of: row.id) }
            .fixedSize()
            .disabled(!isOn)
            .help(help)
    }
}

/// The `Online` groups one after the other, each its own section. Not a `ForEach`: inside one, the
/// list found a title's `id` only late, and the sheet didn't open scrolled to it (pictures `70` to
/// `73`); written out like this, each section is as if written in the list by hand.
private struct OnlineSections<Section: View>: View {
    let groups: ArraySlice<TranslationsSheet.OnlineGroup>
    @ViewBuilder let section: (TranslationsSheet.OnlineGroup) -> Section

    var body: some View {
        if let first = groups.first {
            section(first)
            OnlineSections(groups: groups.dropFirst(), section: section)
        }
    }
}

/// The key rows' controls that take the focus, by service ID.
private enum KeyRowFocus: Hashable {
    case key(String), remove(String)

    var isKeyField: Bool {
        if case .key = self { true } else { false }
    }
}

/// The `Online` group's key: its label, then a secure field with `Save` (asking for the user's own
/// key over the built-in one), or, once a key is saved, `Saved` with `Remove`; the same places in every state, so nothing moves. The key is never
/// shown, nor its length or any part of it.
private struct OnlineKeyRow: View {
    let sheet: TranslationsSheet
    let group: TranslationsSheet.OnlineGroup
    var focus: FocusState<KeyRowFocus?>.Binding
    @Binding var focusRemoveWhenOn: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            // The field is named after it; read once.
            Text(group.keyLabel)
                .fixedSize()
                .accessibilityHidden(true)
            if group.key == .typed {
                Text("Saved")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel(group.keyLabel + ", saved")
                Button("Remove") { remove() }
                    .fixedSize()
                    .focused(focus, equals: .remove(group.id))
                    .disabled(!group.canRemoveKey)
                    .help(group.removeHelp)
                    .accessibilityLabel("Remove " + group.keyLabel)
            } else {
                SecureField(group.keyLabel, text: draft, prompt: Text(group.keyPrompt))
                    .labelsHidden()
                    .textContentType(nil)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .focused(focus, equals: .key(group.id))
                    .onSubmit { save() }
                Button("Save") { save() }
                    .fixedSize()
                    .disabled(!group.canSaveKey)
                    .help("Keep the key in this Mac's Keychain")
                    .accessibilityLabel("Save " + group.keyLabel)
            }
        }
        // `Remove` is off while the key is checked: the focus goes to it when it comes on.
        .onChange(of: group.canRemoveKey) {
            if focusRemoveWhenOn == group.id, group.canRemoveKey {
                focus.wrappedValue = .remove(group.id)
                focusRemoveWhenOn = nil
            }
        }
    }

    /// The group's key field's text.
    private var draft: Binding<String> {
        let (sheet, id) = (sheet, group.id)
        return Binding(get: { sheet.keyDrafts[id] ?? "" }, set: { sheet.keyDrafts[id] = $0 })
    }

    /// `Remove`: the field is back once the key is gone, and takes the focus.
    private func remove() {
        sheet.removeKey(for: group.id)
        if !sheet.keySaved(for: group.id) { focus.wrappedValue = .key(group.id) }
    }

    /// `Save`: the field is gone once the key is kept, so the focus must not stay on it.
    private func save() {
        sheet.saveKey(for: group.id)
        if sheet.keySaved(for: group.id) {
            focus.wrappedValue = nil
            focusRemoveWhenOn = group.id
        }
    }
}

/// `Using the built-in key` under the key row while it is the one used (SRC-13); nothing
/// otherwise. A view of its own: a condition written in the group's stack kept the list from
/// drawing the rows that arrived later.
private struct OnlineKeyNote: View {
    let group: TranslationsSheet.OnlineGroup

    var body: some View {
        if let note = group.keyNote {
            // Information, as the count is: secondary.
            Text(note)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .screenRegion("translations.online.\(group.id).note")
        }
    }
}

/// The key's state in one line: the ask for a key in primary text, the count in `.secondary`, the spinner with
/// `Checking the key…`, or the failure as a notice line, with `Check Again` at the trailing edge
/// when it may pass with time.
private struct OnlineStateLine: View {
    let sheet: TranslationsSheet
    let group: TranslationsSheet.OnlineGroup

    var body: some View {
        switch group.state {
        case .checking:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small).accessibilityHidden(true)
                Text(group.stateLine).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
        case .failed:
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                NoticeLine(sentence: group.stateLine, label: "Can't list translations")
                    .textSelection(.enabled)
                Spacer(minLength: 12)
                if group.canCheckAgain {
                    Button("Check Again") { sheet.checkAgain(for: group.id) }
                        .fixedSize()
                        .help("List the key's translations again")
                }
            }
        case .noKey:
            // An instruction, so primary: the system's secondary label is under 4.5:1 on white.
            Text(group.stateLine)
                .fixedSize(horizontal: false, vertical: true)
        case .ready:
            Text(group.stateLine)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The import step: what the file holds, the form filled with its proposal, the line saying what
/// holds `Add`, and `Cancel` and `Add`. The store's refusal is one sentence over the buttons.
private struct ImportStepView: View {
    @Environment(AppModel.self) private var model
    let sheet: TranslationsSheet
    @Bindable var step: ImportStep

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Import a translation")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Form {
                LabeledContent("Contents") { Text(step.summary) }
                    .screenRegion("translations.step.summary")
                TextField("ID", text: $step.id)
                    .screenRegion("translations.step.id")
                TextField("Name", text: $step.name)
                TextField("Abbreviation", text: $step.shortName)
                TextField("Language", text: $step.language)
                Picker("Numbering", selection: $step.scheme) {
                    ForEach(step.numberingChoices) { choice in
                        Text(choice.title).tag(choice.scheme)
                    }
                }
                .fixedSize()
            }
            .formStyle(.columns)
            .lookGroup()
            .disabled(step.isAdding)
            .screenRegion("translations.step.form")
            if let refusal = step.refusal {
                NoticeLine(sentence: refusal, label: "Not added")
                    .textSelection(.enabled)
                    .screenRegion("translations.step.refusal")
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                // What holds `Add`, said where the button is.
                if let problem = step.problem {
                    Text(problem)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .screenRegion("translations.step.problem")
                }
                Spacer(minLength: 12)
                Button("Cancel") { sheet.cancelImport() }
                    .keyboardShortcut(.cancelAction)
                    .disabled(!sheet.canClose)
                Button("Add") { sheet.addImport() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!step.canAdd)
                    .help(step.problem ?? "Keep this translation in the app's folder")
            }
            .screenRegion("translations.step.buttons")
        }
        .screenRegion("translations.step")
        .onChange(of: step.refusal) {
            if let sentence = step.refusal { AccessibilityNotification.Announcement(sentence).post() }
        }
    }
}
