import SwiftUI
import UniformTypeIdentifiers

/// Why nothing can be planned, across the top of a pane: the sentence, the file it looked for,
/// and `Choose Theme File…` when another theme file would help. Not a dialog: the rest of the
/// window stays usable.
struct ProblemBar: View {
    let sentence: String
    /// The theme file looked for, when the theme is the problem.
    var file: String?
    /// Given when another theme file can be chosen.
    var chooseTheme: (@MainActor (URL) -> Void)?
    @State private var choosing = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .symbolRenderingMode(.multicolor)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(sentence)
                if let file {
                    Text("Looked for \(file)")
                        .font(.callout)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 12)
            if let chooseTheme {
                Button("Choose Theme File…") { choosing = true }
                    .fileImporter(isPresented: $choosing, allowedContentTypes: [.item]) { result in
                        if case .success(let file) = result { chooseTheme(file) }
                    }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.yellow.opacity(0.14), in: .rect(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.yellow.opacity(0.55)))
        .accessibilityElement(children: .contain)
    }
}
