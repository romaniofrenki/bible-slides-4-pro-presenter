import SwiftUI

/// The window's one warning mark: the system's triangle filled with the system orange, its `!` in
/// white, which reads in light and dark mode alike (the multicolor yellow nearly vanished on a
/// light background, and a hierarchical orange's pale fill too); always 18 pt wide, so the text
/// after it lines up with the text after the other marks.
struct WarningMark: View {
    var label = "Needs attention"

    var body: some View {
        Image(systemName: "exclamationmark.triangle.fill")
            .symbolRenderingMode(.palette)
            .foregroundStyle(.white, .orange)
            .frame(width: WarningMark.width)
            .accessibilityLabel(label)
    }

    /// The width every mark of a row takes, a warning or not.
    static let width: CGFloat = 18
}
