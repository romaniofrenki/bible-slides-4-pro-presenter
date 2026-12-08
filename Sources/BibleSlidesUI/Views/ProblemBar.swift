import SwiftUI
import UniformTypeIdentifiers

/// Why nothing can be planned (`AppModel.problemNotice`): the sentence, the file it looked for,
/// and `Choose Theme File…` when another theme file would help. Not a dialog: the rest of the
/// window stays usable. Inset with rounded corners on Paste; edge to edge across the top of the
/// preview, with a divider under it. It is announced to VoiceOver when it appears and when its
/// sentence changes.
struct ProblemBar: View {
    let notice: ProblemNotice
    var edgeToEdge = false
    let chooseTheme: @MainActor (URL) -> Void
    @State private var choosing = false
    @Environment(AppModel.self) private var model

    var body: some View {
        if edgeToEdge {
            VStack(spacing: 0) {
                content
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(Color.yellow.opacity(0.14))
                Divider()
            }
        } else {
            content
                .padding(12)
                .background(Color.yellow.opacity(0.14), in: .rect(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.yellow.opacity(0.55)))
        }
    }

    private var content: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            WarningMark(label: "Problem")
            VStack(alignment: .leading, spacing: 4) {
                Text(notice.sentence)
                if let detail = notice.detail {
                    // In the primary color: the secondary one is too faint on the yellow tint.
                    Text(detail)
                        .font(.callout)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                        // The whole path, when the line shortens it.
                        .help(detail)
                        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                }
            }
            Spacer(minLength: 12)
            if notice.offersThemeChoice {
                Button("Choose Theme File…") { choosing = true }
                    .fileImporter(isPresented: $choosing, allowedContentTypes: [.item]) { result in
                        if case .success(let file) = result { chooseTheme(file) }
                    }
            }
            // The preset in use doesn't fit the theme: its boxes are mapped in the theme sheet.
            if notice.offersMapping {
                Button("Edit Mapping…") { model.openThemeSheet() }
                    .help("Say which of the theme's boxes holds the verse and the reference (⇧⌘T)")
                    .disabled(!model.canOpenThemeSheet)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        // The bar appears, or says another thing, away from what caused it: VoiceOver is told.
        .onAppear { AccessibilityNotification.Announcement(notice.sentence).post() }
        .onChange(of: notice.sentence) { AccessibilityNotification.Announcement(notice.sentence).post() }
    }
}
