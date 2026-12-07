import SwiftUI

/// The selected slide as large as the pane allows, in place of the grid; under it its label, its
/// place in its group, and each of its marks in words. ← and → move on; Space, Esc, a double
/// click or `Show All Slides` go back.
struct LargeSlideView: View {
    let slide: PreviewSlide
    /// `Slide 2 of 3`.
    let position: String
    let close: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            GeometryReader { room in
                SlidePicture(slide: slide, size: slide.size(fitting: room.size), region: "preview.large")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .accessibilityHidden(true)
            VStack(spacing: 4) {
                HStack(spacing: 8) {
                    Text(slide.label)
                    Text(position)
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                ForEach(Array(slide.marks.marks.enumerated()), id: \.offset) { _, mark in
                    HStack(spacing: 6) {
                        MarkIcon(kind: mark.issue)
                            .accessibilityHidden(true)
                        Text(mark.label)
                    }
                    .font(.callout)
                }
            }
            .accessibilityElement(children: .combine)
        }
        .padding(20)
        .contentShape(Rectangle())
        .onTapGesture(count: 2, perform: close)
    }
}
