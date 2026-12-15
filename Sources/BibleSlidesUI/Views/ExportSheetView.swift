import AppKit
import SwiftUI

/// The Export sheet (`AppModel.exportSheet`): before saving, the name, the folder, what will be
/// written, what needs a look first and the version line, then `Cancel` and `Save`; after saving,
/// the saved file (`SavedFileView`). A refusal, a failure and "nothing to export" are one
/// sentence each in the sheet, never an alert; replacing a file asks in a confirmation dialog.
struct ExportSheetView: View {
    @Environment(AppModel.self) private var model
    let sheet: ExportSheet

    var body: some View {
        Group {
            if let saved = sheet.saved {
                SavedFileView(file: saved, showInFinder: sheet.showInFinder) { model.closeExport() }
            } else {
                form
            }
        }
        .padding(20)
        .frame(width: 560)
        .lookSheet()
        .screenRegion("export")
        // A refusal, a failure (the same one again too) and the saved file are said: each appears
        // away from the button that caused it.
        .onChange(of: sheet.announcementCount) {
            if let sentence = sheet.announcement { AccessibilityNotification.Announcement(sentence).post() }
        }
    }

    private var form: some View {
        @Bindable var sheet = sheet
        return VStack(alignment: .leading, spacing: 20) {
            Text("Export the presentation")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Form {
                TextField("Name", text: $sheet.name)
                    .screenRegion("export.name")
                LabeledContent("Folder") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            FolderPathControl(folders: sheet.folderPath)
                                .help(sheet.shownFolder)
                            Button("Choose…") { chooseFolder() }
                                .help("Choose the folder the file is saved in")
                        }
                        if let refusal = sheet.folderRefusal {
                            NoticeLine(sentence: refusal, label: "Folder refused")
                                .screenRegion("export.refusal")
                                // Apart from the next row's label.
                                .padding(.bottom, 4)
                        }
                    }
                }
                .screenRegion("export.folder")
                LabeledContent("Contents") {
                    if let summary = sheet.summary {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(summary)
                            // Supports the counts above it.
                            if let copyright = sheet.copyrightLine {
                                Text(copyright)
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .screenRegion("export.copyright")
                            }
                        }
                    } else if let nothing = sheet.nothingToExport {
                        NoticeLine(sentence: nothing, label: "Nothing to export")
                    }
                }
                .screenRegion("export.summary")
                if !sheet.needsALook.isEmpty {
                    LabeledContent("Before you save") {
                        VStack(alignment: .leading, spacing: 8) {
                            // The entries the file leaves out, and right under them the tick that
                            // confirms it; then what is written all the same.
                            if sheet.asksToLeaveOut {
                                LookList(items: sheet.leftOutItems, firstNumber: 1) { model.goTo($0) }
                                Toggle("Leave these entries out", isOn: $sheet.leaveOutConfirmed)
                                    .padding(.top, 4)
                                    // Nearer its items than the next row.
                                    .padding(.bottom, sheet.warningItems.isEmpty ? 8 : 0)
                            }
                            if !sheet.warningItems.isEmpty {
                                LookList(items: sheet.warningItems, firstNumber: sheet.leftOutItems.count + 1) { model.goTo($0) }
                            }
                        }
                    }
                    .screenRegion("export.look")
                }
                LabeledContent("ProPresenter") {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        if sheet.versionWarning { WarningMark(label: "Warning") }
                        Text(sheet.versionLine)
                            .foregroundStyle(sheet.versionWarning ? AnyShapeStyle(Look.amber) : AnyShapeStyle(.secondary))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .screenRegion("export.version")
            }
            .formStyle(.columns)
            .lookGroup()
            if let failure = sheet.failure {
                NoticeLine(sentence: failure, label: "Not saved")
                    .textSelection(.enabled)
                    .screenRegion("export.failure")
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                // The one thing that holds `Save`, said where the button is.
                if let hold = sheet.saveHold {
                    Text(hold)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .screenRegion("export.hold")
                }
                Spacer(minLength: 12)
                Button("Cancel") { model.closeExport() }
                    .keyboardShortcut(.cancelAction)
                Button("Save") { sheet.save() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!sheet.canSave)
                    .help(sheet.saveHelp)
            }
            .screenRegion("export.buttons")
        }
        .confirmationDialog(sheet.replaceQuestion ?? "",
                            isPresented: Binding(get: { sheet.pendingReplace }, set: { if !$0 { sheet.cancelReplace() } })) {
            Button("Replace", role: .destructive) { sheet.confirmReplace() }
            Button("Cancel", role: .cancel) { sheet.cancelReplace() }
        } message: {
            Text("The file already in this folder will be replaced.")
        }
    }

    /// The standard open panel for one folder, as a sheet on the Export sheet, starting in the
    /// folder in use. It makes no folder: its `New Folder` would make one anywhere, inside
    /// ProPresenter's folders too, before the sheet's check (PL-2); a folder is made in Finder,
    /// or by saving into one that doesn't exist yet, after the check.
    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Choose"
        panel.directoryURL = sheet.folder
        let sheet = sheet
        let chosen = { (response: NSApplication.ModalResponse) in
            if response == .OK, let folder = panel.url { sheet.chooseFolder(folder) }
        }
        if let window = NSApp.keyWindow {
            panel.beginSheetModal(for: window, completionHandler: chosen)
        } else {
            chosen(panel.runModal())
        }
    }
}

/// One sentence with the warning mark, in amber: why something wasn't done, where it happened.
/// The sheets and Paste use it.
struct NoticeLine: View {
    let sentence: String
    let label: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            WarningMark(label: label)
            Text(sentence)
                .foregroundStyle(Look.amber)
                .fixedSize(horizontal: false, vertical: true)
        }
        // One stop for VoiceOver: the mark's label, then the sentence.
        .accessibilityElement(children: .combine)
    }
}

/// Items to look at: about five in view, more scroll. Each is numbered from `firstNumber` for
/// the walk's regions.
private struct LookList: View {
    let items: [ExportSheet.Item]
    let firstNumber: Int
    let goTo: (ExportSheet.Item) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    LookItemRow(item: item) { goTo(item) }
                        .screenRegion("export.item.\(firstNumber + index)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxHeight: 230)
        .fixedSize(horizontal: false, vertical: true)
        // A scroll view has no baseline: the row's label sits on the first item's, one body
        // line's ascent below the top.
        .alignmentGuide(.firstTextBaseline) { $0[.top] + NSFont.preferredFont(forTextStyle: .body).ascender }
    }
}

/// A "Before you save" item: the mark, the entry's text or the slide's label as a link to its
/// place, and why it needs a look under it, in amber.
private struct LookItemRow: View {
    let item: ExportSheet.Item
    let goTo: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            WarningMark()
            VStack(alignment: .leading, spacing: 2) {
                Button(item.text, action: goTo)
                    .buttonStyle(.link)
                    .help(item.help)
                Text(item.sentence)
                    .font(.callout)
                    .foregroundStyle(Look.amber)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// The folder as the system's path control in its pop-up style, as in the Save panel: the chosen
/// folder with its icon and name (the generic folder's icon for one that doesn't exist yet), the
/// folders above it in its menu, each with its name. A long path never cuts a name off, as the
/// standard style's row did. Never takes the focus: `Choose…` changes it.
private struct FolderPathControl: NSViewRepresentable {
    let folders: [URL]

    /// A path control that never becomes the first responder: no invisible stop for Tab.
    final class Control: NSPathControl {
        override var acceptsFirstResponder: Bool { false }
    }

    func makeNSView(context: Context) -> NSPathControl {
        let control = Control()
        control.pathStyle = .popUp
        control.isEditable = false
        control.focusRingType = .none
        control.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        control.setAccessibilityLabel("Folder")
        return control
    }

    func updateNSView(_ control: NSPathControl, context: Context) {
        let files = FileManager.default
        control.pathItems = folders.map { folder in
            let item = NSPathControlItem()
            let exists = files.fileExists(atPath: folder.path)
            item.title = exists ? files.displayName(atPath: folder.path) : folder.lastPathComponent
            let icon = exists ? NSWorkspace.shared.icon(forFile: folder.path) : NSWorkspace.shared.icon(for: .folder)
            icon.size = NSSize(width: 16, height: 16)
            item.image = icon
            return item
        }
    }
}
