import AppKit
import SwiftUI

/// The Export sheet after saving: the saved file's icon and name, which drag into another app
/// (ProPresenter's library or a playlist) as that file; `Show in Finder`; `Done` (↩, and ⎋).
struct SavedFileView: View {
    let file: URL
    let showInFinder: () -> Void
    let done: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Saved")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 12) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: file.path))
                    .resizable()
                    .frame(width: 64, height: 64)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(file.lastPathComponent)
                    Text("Drag the file into ProPresenter's library or a playlist.")
                        .font(.callout)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            // The sheet's one group, as the form's before saving.
            .lookGroup()
            // The file itself, as Finder drags it: a file URL with the file's contents; nothing
            // once the file is gone.
            .onDrag { NSItemProvider(contentsOf: file) ?? NSItemProvider() }
            .help("Drag the file into another app")
            .accessibilityElement(children: .combine)
            .screenRegion("export.file")
            HStack(spacing: 8) {
                Button("Show in Finder", action: showInFinder)
                Spacer()
                Button("Done", action: done)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .background {
                // ⎋ closes it too, as `Done` does: a button has one key, and `Done`'s is ↩.
                Button("Close", action: done)
                    .keyboardShortcut(.cancelAction)
                    .opacity(0)
                    .focusable(false)
                    .accessibilityHidden(true)
            }
            .screenRegion("export.buttons")
        }
    }
}
