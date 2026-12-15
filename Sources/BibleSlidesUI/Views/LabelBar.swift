import SlidesCore
import SwiftUI

/// A slide's label bar, as ProPresenter draws it under a slide: a band of the group's color with
/// the slide's label in white semibold at its leading edge, and at its trailing edge the slide's
/// marks' icons and its pins in white before `trailing` (the slide's running number in the grid;
/// `Slide 1 of 2` under the large slide). Hidden from VoiceOver: the slide says it all itself.
struct LabelBar: View {
    let label: String
    let trailing: String
    let color: RGBAColor?
    var marks: [SlideMarks.LineMark] = []
    /// Its verses with a decision of their own.
    var pinCount = 0
    var height: CGFloat = 20

    var body: some View {
        HStack(spacing: 6) {
            Text(label)
                .fontWeight(.semibold)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 4)
            SlideMarkLine(marks: marks, onColor: true)
                .imageScale(.small)
                .fixedSize()
            PinCount(count: pinCount, onColor: true)
                .imageScale(.small)
            Text(trailing)
                .monospacedDigit()
                .foregroundStyle(Look.onColorSecondary)
                .lineLimit(1)
                .fixedSize()
        }
        // 12 pt at the least (the user's decision; the mockup's 11 is too small to read).
        .font(.callout)
        .foregroundStyle(Look.onColor)
        .padding(.horizontal, 8)
        .frame(height: height)
        .frame(maxWidth: .infinity)
        .background(color.map(Color.init(rgba:)) ?? Look.control)
        .accessibilityHidden(true)
    }
}
