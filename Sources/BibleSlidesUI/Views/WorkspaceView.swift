import SwiftUI

/// The workspace: the list on the left, its slides on the right, both always in view.
///
/// `HSplitView` ignores an ideal width: the list starts at its smallest (300), the slides take
/// the rest (at least 340: with the inspector open, the window's smallest width leaves 640), and
/// the divider moves the list up to 560.
struct WorkspaceView: View {
    var body: some View {
        HSplitView {
            ReviewPane()
                .frame(minWidth: 300, idealWidth: 360, maxWidth: 560)
            PreviewPane()
                .frame(minWidth: 340, maxWidth: .infinity)
                .layoutPriority(1)
        }
    }
}
