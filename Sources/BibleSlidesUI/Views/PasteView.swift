import SwiftUI

/// Paste: the list goes in, with as little as one paste and one key. The text area takes the
/// space; under it the list's settings and, at the trailing edge, `Read the List` with its key
/// (⌘↩, from the List menu). A text file dropped anywhere on it fills the text area.
struct PasteView: View {
    @Environment(AppModel.self) private var model
    /// A file is over the text area, or over the rest of the screen.
    @State private var fileOverText = false
    @State private var fileOverScreen = false

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 12) {
            if let notice = model.problemNotice {
                ProblemBar(notice: notice) { model.chooseThemeFile($0) }
                    .screenRegion("problem")
            }
            Text("Paste the list of references")
                .font(.headline)
            PasteTextArea(text: $model.pasteText, isTargeted: $fileOverText) { model.dropFile($0) }
                .overlay(alignment: .topLeading) {
                    if model.pasteText.isEmpty {
                        // In line with the text: the text view's inset and its line's padding.
                        Text(verbatim: PasteTextArea.example)
                            .font(Font(PasteTextArea.font))
                            .foregroundStyle(.secondary)
                            .padding(.leading, PasteTextArea.inset.width + 5)
                            .padding(.top, PasteTextArea.inset.height)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .background(Color(nsColor: .textBackgroundColor), in: .rect(cornerRadius: 6))
                .clipShape(.rect(cornerRadius: 6))
                .overlay {
                    // The drop highlight: the system's focus ring color around the area.
                    if fileOverText || fileOverScreen {
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(Color(nsColor: .keyboardFocusIndicatorColor), lineWidth: 3)
                    } else {
                        RoundedRectangle(cornerRadius: 6).strokeBorder(.separator)
                    }
                }
                .screenRegion("paste.text")
            if let notice = model.pasteNotice {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    WarningMark(label: "File not taken")
                    Text(notice)
                }
                .screenRegion("paste.notice")
            }
            // One row when it fits; in a narrow window, or beside the inspector, the settings wrap.
            HStack(alignment: .lastTextBaseline, spacing: 20) {
                FlowLayout {
                    ListSettingsControls(rows: [.translations, .typedIn, .mode])
                }
                .screenRegion("paste.settings")
                Spacer(minLength: 0)
                // macOS may be asking whether the app may read the Documents folder meanwhile.
                if let reading = model.themeReadingText {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text(reading)
                            .foregroundStyle(.secondary)
                    }
                }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    // The one key, in view: the menu and the tooltip are where it would otherwise hide.
                    Text(verbatim: "⌘↩")
                        .foregroundStyle(model.canReadList ? .secondary : .tertiary)
                        .accessibilityHidden(true)
                    // The window takes ⌘↩ before the List menu's item, which has it too: the text
                    // view doesn't, so it works with the caret in the text area.
                    Button("Read the List") { model.readList() }
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.return, modifiers: .command)
                        .disabled(!model.canReadList)
                        .help("Read the list (⌘↩)")
                        .screenRegion("paste.read")
                }
            }
        }
        .padding(20)
        // VoiceOver says why a dropped file wasn't taken, each time, the same sentence again
        // included: the sentence appears away from the drop.
        .onChange(of: model.refusalCount) {
            if let notice = model.pasteNotice { AccessibilityNotification.Announcement(notice).post() }
        }
        .dropDestination(for: URL.self) { files, _ in
            guard let file = files.first else { return false }
            model.dropFile(file)
            return true
        } isTargeted: { fileOverScreen = $0 }
        .screenRegion("paste")
    }
}
