import SwiftUI

/// The window's one warning mark: the system's triangle filled with the new look's amber, its `!`
/// in the dark ground (the window is dark always); always 18 pt wide, so the text after it lines
/// up with the text after the other marks.
struct WarningMark: View {
    var label = "Needs attention"

    var body: some View {
        Image(systemName: "exclamationmark.triangle.fill")
            .symbolRenderingMode(.palette)
            .foregroundStyle(Look.ground, Look.amber)
            .frame(width: WarningMark.width)
            .accessibilityLabel(label)
    }

    /// The width every mark of a row takes, a warning or not.
    static let width: CGFloat = 18
}
