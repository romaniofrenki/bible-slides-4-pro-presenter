import SwiftUI

/// Paste: the list goes in, with as little as one paste and one key. The text area takes the
/// space; under it the list's settings and, at the trailing edge, `Read the List` with its key
/// (⌘↩, from the List menu). A text file dropped anywhere on it fills the text area.
struct PasteView: View {
    @Environment(AppModel.self) private var model
    /// A file is over the text area, or over the rest of the screen.
    @State private var fileOverText = false
    @State private var fileOverScreen = false
    /// The settings row is built again once the screen has appeared. Built with a window that
    /// opens at the frame macOS saved (every launch after the first), its pop-ups took a narrow
    /// size, their choice cut to a letter, and kept it until their choice changed (E13-T06).
    @State private var appeared = false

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
                // On the darkest surface, as the slide grid: the list is what the screen is for.
                .background(Look.ground, in: .rect(cornerRadius: Look.corner))
                .clipShape(.rect(cornerRadius: Look.corner))
                .overlay {
                    // The drop highlight: the system's focus ring color around the area.
                    if fileOverText || fileOverScreen {
                        RoundedRectangle(cornerRadius: Look.corner)
                            .strokeBorder(Color(nsColor: .keyboardFocusIndicatorColor), lineWidth: 3)
                    } else {
                        RoundedRectangle(cornerRadius: Look.corner).strokeBorder(Look.rule)
                    }
                }
                .screenRegion("paste.text")
            if let notice = model.pasteNotice {
                NoticeLine(sentence: notice, label: "File not taken")
                    .screenRegion("paste.notice")
            }
            // One row when it fits; in a narrow window, or beside the inspector, the settings wrap.
            HStack(alignment: .lastTextBaseline, spacing: 20) {
                FlowLayout {
                    ListSettingsControls(rows: [.translations, .typedIn, .mode])
                }
                .id(appeared)
                .onAppear { appeared = true }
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
        .background(Look.pane)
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
