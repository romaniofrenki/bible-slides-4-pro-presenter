import SwiftUI

/// Paste: the list goes in, with as little as one paste and one key. The translation and mode
/// controls come with E06-T02.
struct PasteView: View {
    @Environment(AppModel.self) private var model
    @FocusState private var textHasFocus: Bool

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 12) {
            if let problem = model.themeProblem {
                ProblemBar(sentence: problem.sentence, file: problem.shownPath) { model.chooseThemeFile($0) }
                    .screenRegion("problem")
            }
            Text("Paste the list of references")
                .font(.headline)
            TextEditor(text: $model.pasteText)
                .font(.body)
                .focused($textHasFocus)
                .accessibilityLabel("List of references")
                .overlay(alignment: .topLeading) {
                    if model.pasteText.isEmpty {
                        Text(verbatim: "Ин 3:16; Притчи 9:1-6")
                            .foregroundStyle(.secondary)
                            .padding(.leading, 5)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .padding(6)
                .background(Color(nsColor: .textBackgroundColor), in: .rect(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.separator))
            HStack(spacing: 8) {
                // macOS may be asking whether the app may read the Documents folder meanwhile.
                if let reading = model.themeReadingText {
                    ProgressView()
                        .controlSize(.small)
                    Text(reading)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Read the List") { model.readList() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(!model.canReadList)
                    .help("Read the list (⌘↩)")
            }
        }
        .padding(20)
        .screenRegion("paste")
        .onAppear { textHasFocus = true }
    }
}
