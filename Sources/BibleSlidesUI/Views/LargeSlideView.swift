import SwiftUI

/// The selected slide as large as the pane allows, in place of the grid, with its label and its
/// place in its group under it. ← and → move on, Space or Esc go back (the pane's keys).
struct LargeSlideView: View {
    let slide: PreviewSlide
    /// `Slide 2 of 3`.
    let position: String

    /// Under the slide: the 12 pt gap and one line of text.
    private static let captionHeight: CGFloat = 36

    var body: some View {
        GeometryReader { room in
            VStack(spacing: 12) {
                SlidePicture(slide: slide, size: slide.size(fitting: CGSize(
                    width: room.size.width, height: room.size.height - Self.captionHeight)))
                    .screenRegion("preview.large")
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(slide.spokenLabel)
                    .accessibilityValue(slide.marks.label ?? "")
                HStack(spacing: 8) {
                    Text(slide.label)
                    Text(position)
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(20)
    }
}
