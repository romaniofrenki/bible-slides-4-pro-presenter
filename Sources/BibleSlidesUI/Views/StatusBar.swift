import SwiftUI

/// Under the slide grid, 32 high on `pane`: the status bar's parts (`statusParts`: the theme, the
/// preset in use, the counts) with a dot between them, and at its trailing edge the thumbnails'
/// size slider between a small and a large slide icon (also ⌘+ and ⌘− in the View menu), or,
/// while a slide is shown large, the way back to the grid. Without slides there is no size to
/// set: the parts alone.
struct StatusBar: View {
    /// Back in the grid, the preview keeps the focus.
    let takeFocus: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        let preview = model.preview
        HStack(spacing: 8) {
            // Whole words or none: where all the parts don't fit (beside the inspector at the
            // smallest window) the preset goes first, then the theme; the counts stay.
            let parts = model.statusParts
            ViewThatFits(in: .horizontal) {
                line(parts)
                line(parts.count > 2 ? [parts[0], parts[parts.count - 1]] : parts)
                line(Array(parts.suffix(1)))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(parts.joined(separator: ", "))
            Spacer(minLength: 8)
            if model.previewEmptyText == nil {
                if preview.largeSlide != nil {
                    Button("Show All Slides") {
                        preview.closeLargeSlide()
                        takeFocus()
                    }
                    .controlSize(.small)
                } else {
                    HStack(spacing: 8) {
                        Image(systemName: "rectangle")
                            .imageScale(.small)
                            .accessibilityHidden(true)
                        Slider(value: Binding(get: { preview.thumbnailWidth }, set: { preview.setThumbnailWidth($0) }),
                               in: PreviewModel.thumbnailWidths) {
                            Text("Slide size")
                        }
                        .labelsHidden()
                        .controlSize(.small)
                        .frame(width: 120)
                        Image(systemName: "rectangle")
                            .imageScale(.large)
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(.tertiary)
                    .help("Slide size (⌘+ and ⌘−)")
                }
            }
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 16)
        .frame(height: 32)
        .background(Look.pane)
        .screenRegion("preview.status")
    }

    /// The parts in one line, a 3 pt dot between them, each whole.
    private func line(_ parts: [String]) -> some View {
        HStack(spacing: 8) {
            ForEach(Array(parts.enumerated()), id: \.offset) { place, part in
                if place > 0 {
                    Circle()
                        .fill(.tertiary)
                        .frame(width: 3, height: 3)
                }
                Text(part)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
    }
}
