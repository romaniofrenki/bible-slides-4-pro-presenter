import SwiftUI

/// The workspace: the list on the left, its slides on the right, both always in view, and the
/// reference builder along the bottom while an entry is fixed or added.
///
/// `HSplitView` ignores an ideal width: the list starts at its smallest (256, the library column
/// of the new look), the slides take the rest (at least 340: with the inspector open, the window's
/// smallest width leaves 640), and the divider moves the list up to 560. The builder opens at 240 high; its top edge moves it
/// between 160 and 420, kept while the window is open.
struct WorkspaceView: View {
    @Environment(AppModel.self) private var model
    @State private var builderHeight = BuilderResizeEdge.defaultHeight

    var body: some View {
        VStack(spacing: 0) {
            HSplitView {
                ReviewPane()
                    .frame(minWidth: 256, maxWidth: 560)
                PreviewPane()
                    .frame(minWidth: 340, maxWidth: .infinity)
                    .layoutPriority(1)
            }
            if let builder = model.builder {
                BuilderResizeEdge(height: $builderHeight)
                BuilderPanel(builder: builder)
                    .frame(height: builderHeight)
            }
        }
    }
}
