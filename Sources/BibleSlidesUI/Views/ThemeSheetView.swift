import AppKit
import SlidesCore
import SwiftUI

/// The theme sheet (`AppModel.themeSheet`), top to bottom: the theme file, one or two languages,
/// the preset, the layout and a box per slot; beside them the layout's boxes and a sample slide;
/// then the save buttons and `Done`. A problem is one sentence in the sheet, never an alert;
/// naming a preset is a small sheet on this one; deleting one, and closing with changes not
/// saved, ask in a dialog.
struct ThemeSheetView: View {
    @Environment(AppModel.self) private var model
    let sheet: ThemeSheet

    /// The pictures' width: the layout's boxes and the sample slide, one over the other.
    private static let pictureWidth: Double = 300
    /// The pop-ups' one width: a long name truncates inside it instead of widening the form.
    static let popUpWidth: Double = 360

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Theme and boxes")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            HStack(alignment: .top, spacing: 20) {
                form
                pictures
            }
            if let problem = sheet.problem, sheet.pendingName == nil {
                NoticeLine(sentence: problem, label: "Not done")
                    .textSelection(.enabled)
                    .screenRegion("theme.problem")
            }
            buttons
        }
        .padding(20)
        .frame(width: 860)
        .lookSheet()
        .screenRegion("theme")
        // A problem, a save and a new guess (the same one again too) are said.
        .onChange(of: sheet.announcementCount) {
            if let sentence = sheet.announcement { AccessibilityNotification.Announcement(sentence).post() }
        }
        .sheet(isPresented: Binding(get: { sheet.pendingName != nil }, set: { if !$0 { sheet.cancelSaveAs() } })) {
            PresetNameSheet(sheet: sheet)
        }
        .confirmationDialog(sheet.deleteQuestion ?? "",
                            isPresented: Binding(get: { sheet.pendingDelete }, set: { if !$0 { sheet.cancelDelete() } })) {
            Button("Delete", role: .destructive) { sheet.confirmDelete() }
            Button("Cancel", role: .cancel) { sheet.cancelDelete() }
        } message: {
            Text(sheet.deleteMessage ?? "")
        }
        .confirmationDialog(sheet.closeQuestion ?? "",
                            isPresented: Binding(get: { sheet.pendingClose }, set: { if !$0 { sheet.cancelClose() } })) {
            Button("Save…") { sheet.saveBeforeClosing() }
            Button("Don't Save", role: .destructive) { sheet.closeWithoutSaving() }
            Button("Cancel", role: .cancel) { sheet.cancelClose() }
        } message: {
            Text(sheet.closeMessage ?? "")
        }
    }

    // MARK: - The form

    private var form: some View {
        Form {
            themeFileRow
                .screenRegion("theme.file")
            Picker("Languages", selection: Binding(get: { sheet.languages }, set: { sheet.setLanguages($0) })) {
                Text("One Language").tag(1)
                Text("Two Languages").tag(2)
            }
            .pickerStyle(.segmented)
            .fixedSize()
            .screenRegion("theme.languages")
            // Without a theme there is no preset or mapping to show: the file row says why.
            if !sheet.slotRows.isEmpty {
                presetRow
                    .screenRegion("theme.preset")
                layoutRow
                    // The mapping is a group of its own.
                    .padding(.top, 12)
                    .screenRegion("theme.layout")
                ForEach(Array(sheet.slotRows.enumerated()), id: \.element.id) { index, row in
                    SlotRowView(row: row) { sheet.setBox($0, for: row.slot) }
                        .screenRegion("theme.slot.\(index + 1)")
                }
                if !sheet.notes.isEmpty {
                    LabeledContent("Notes") {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(sheet.notes, id: \.self) { note in
                                Text(note)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .frame(width: Self.popUpWidth, alignment: .leading)
                    }
                    .screenRegion("theme.notes")
                }
            }
        }
        .formStyle(.columns)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private var themeFileRow: some View {
        LabeledContent("Theme file") {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(sheet.themeName)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Button("Choose…") { chooseThemeFile() }
                        .help("Choose the theme file the slides are made from")
                        .disabled(sheet.isReadingTheme)
                }
                if let reading = sheet.readingText {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(reading).foregroundStyle(.secondary)
                    }
                } else if let problem = sheet.fileProblem {
                    NoticeLine(sentence: problem, label: "Theme file problem")
                } else {
                    Text(sheet.themePath)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(sheet.themePath)
                }
                if let lookedFor = sheet.lookedFor {
                    Text(lookedFor)
                        .font(.callout)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                        .help(lookedFor)
                }
            }
            .frame(width: Self.popUpWidth, alignment: .leading)
            // Apart from the next row's label.
            .padding(.bottom, 4)
        }
    }

    /// The pop-up's items: the presets, the mapping not saved yet, and `New Mapping`.
    private enum PresetItem: Hashable {
        case preset(UUID)
        case unsaved
        case new
    }

    private var presetRow: some View {
        LabeledContent("Preset") {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Picker("Preset", selection: Binding(
                        get: { sheet.selectedPresetID.map(PresetItem.preset) ?? .unsaved },
                        set: { item in
                            switch item {
                            case .preset(let id): sheet.choosePreset(id)
                            case .new: sheet.newPreset()
                            case .unsaved: break
                            }
                        })) {
                        ForEach(sheet.presets) { preset in
                            Text(preset.name).tag(PresetItem.preset(preset.id))
                        }
                        if let unsaved = sheet.unsavedTitle {
                            Text(unsaved).tag(PresetItem.unsaved)
                        }
                        Divider()
                        Text("New Mapping").tag(PresetItem.new)
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity)
                    Button("Delete") { sheet.requestDelete() }
                        .help("Delete this saved preset")
                        .disabled(!sheet.canDelete)
                }
                .frame(width: Self.popUpWidth)
                if let guess = sheet.guessText {
                    Text(guess)
                        .font(.callout)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let storeProblem = sheet.storeProblem {
                    NoticeLine(sentence: storeProblem, label: "Presets problem")
                        .frame(width: Self.popUpWidth, alignment: .leading)
                }
            }
        }
    }

    private var layoutRow: some View {
        LabeledContent("Layout") {
            VStack(alignment: .leading, spacing: 4) {
                Picker("Layout", selection: Binding(
                    get: { sheet.layoutID },
                    set: { if let id = $0 { sheet.setLayout(id) } })) {
                    if sheet.layoutID == nil {
                        Text(sheet.layoutName).tag(SlidesCore.Layout.ID?.none)
                    }
                    ForEach(sheet.layouts) { layout in
                        Text(layout.name).tag(SlidesCore.Layout.ID?.some(layout.id))
                    }
                }
                .labelsHidden()
                .frame(width: Self.popUpWidth)
                if let problem = sheet.layoutProblem {
                    NoticeLine(sentence: problem, label: "Layout problem")
                        .frame(width: Self.popUpWidth, alignment: .leading)
                }
            }
        }
    }

    // MARK: - The pictures

    private var pictures: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let picture = sheet.layoutPicture {
                Text("Boxes")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                LayoutPictureView(picture: picture, width: Self.pictureWidth)
                    .screenRegion("theme.picture")
                Text("Sample slide")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
                    .accessibilityHidden(true)
                sample(aspectRatio: picture.size.width / max(picture.size.height, 1))
            }
        }
        .frame(width: Self.pictureWidth, alignment: .leading)
    }

    @ViewBuilder
    private func sample(aspectRatio: Double) -> some View {
        let size = CGSize(width: Self.pictureWidth, height: Self.pictureWidth / aspectRatio)
        if let slide = sheet.sampleSlide {
            SlidePicture(slide: slide, size: CGSize(width: Self.pictureWidth, height: Self.pictureWidth / slide.aspectRatio),
                         region: "theme.sample")
                // One element: what is on the slide, in words.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Sample slide")
                .accessibilityValue(sheet.sampleSpoken ?? "")
        } else if let empty = sheet.sampleEmptyText {
            Text(empty)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(20)
                .frame(width: size.width, height: size.height)
                .overlay(Rectangle().strokeBorder(.separator))
                .screenRegion("theme.sample")
        } else {
            // Being planned: the slide's shape, as a thumbnail before it is drawn.
            Color(cgColor: SlidePaint.background)
                .frame(width: size.width, height: size.height)
                .accessibilityHidden(true)
        }
    }

    // MARK: - The buttons

    private var buttons: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            // What holds `Save` once the mapping was changed, or why `Done` waits.
            if let hold = sheet.holdLine {
                Text(hold)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .screenRegion("theme.hold")
            }
            Spacer(minLength: 12)
            if sheet.offersSaveAs {
                Button("Save As…") { sheet.requestSaveAs() }
                    .help("Save this mapping as a new preset")
                    .disabled(!sheet.canSaveAs)
            }
            Button(sheet.saveTitle) { sheet.save() }
                .help(sheet.saveHelp)
                .disabled(!sheet.canSave)
            Button("Done") { sheet.requestClose() }
                .keyboardShortcut(.defaultAction)
                .help("Close and use the chosen presets (↩)")
                .disabled(!sheet.canClose)
        }
        .background {
            // ⎋ closes it too, as `Done` does: a button has one key, and `Done`'s is ↩.
            Button("Close") { sheet.requestClose() }
                .keyboardShortcut(.cancelAction)
                .opacity(0)
                .focusable(false)
                .accessibilityHidden(true)
        }
        .screenRegion("theme.buttons")
    }

    /// The standard open panel for one file, as a sheet on this sheet, starting in the theme's
    /// folder. It makes no folder: nothing is written from here, and its `New Folder` would make
    /// one anywhere, inside ProPresenter's folders too.
    private func chooseThemeFile() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.canCreateDirectories = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Choose"
        panel.directoryURL = model.themeFile.deletingLastPathComponent()
        let sheet = sheet
        let chosen = { (response: NSApplication.ModalResponse) in
            if response == .OK, let file = panel.url { sheet.chooseThemeFile(file) }
        }
        if let window = NSApp.keyWindow {
            panel.beginSheetModal(for: window, completionHandler: chosen)
        } else {
            chosen(panel.runModal())
        }
    }
}

/// One slot's row: its label, the pop-up of the layout's boxes (`None` first; a long name
/// truncates) and the check's sentence about it under the pop-up. VoiceOver reads the row's
/// name once, and each box in words.
private struct SlotRowView: View {
    let row: ThemeSheet.SlotRow
    let choose: (Box.ID?) -> Void

    var body: some View {
        LabeledContent {
            VStack(alignment: .leading, spacing: 4) {
                Picker(row.title, selection: Binding(get: { row.boxID }, set: { choose($0) })) {
                    Text("None").tag(Box.ID?.none)
                    ForEach(row.boxes) { box in
                        Text(box.title)
                            .accessibilityLabel(box.spokenTitle)
                            .tag(Box.ID?.some(box.id))
                    }
                }
                .labelsHidden()
                .frame(width: ThemeSheetView.popUpWidth)
                .accessibilityLabel(row.title)
                if let problem = row.problem {
                    NoticeLine(sentence: problem, label: "Slot problem")
                        .frame(width: ThemeSheetView.popUpWidth, alignment: .leading)
                }
            }
        } label: {
            Text(row.title)
                .fixedSize()
                .accessibilityHidden(true)
        }
    }
}

/// `Save…` or `Save As…`: a small sheet on the theme sheet asking for the preset's name. A name
/// the store refuses keeps it open, with the store's sentence.
private struct PresetNameSheet: View {
    let sheet: ThemeSheet
    @State private var name = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Save the mapping as a preset")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Form {
                TextField("Name", text: $name)
                    .onSubmit { sheet.saveAs(name: name) }
            }
            .formStyle(.columns)
            if let problem = sheet.problem {
                NoticeLine(sentence: problem, label: "Not saved")
                    .screenRegion("theme.name.problem")
            }
            HStack(spacing: 8) {
                Spacer()
                Button("Cancel") { sheet.cancelSaveAs() }
                    .keyboardShortcut(.cancelAction)
                Button("Save") { sheet.saveAs(name: name) }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 400)
        .lookSheet()
        .screenRegion("theme.name")
        .onAppear { name = sheet.pendingName ?? "" }
    }
}
