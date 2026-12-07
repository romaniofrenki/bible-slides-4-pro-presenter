import SwiftUI

/// The window's one warning mark: the system's multicolor triangle, always 18 pt wide, so the
/// text after it lines up with the text after the other marks.
struct WarningMark: View {
    var label = "Needs attention"

    var body: some View {
        Image(systemName: "exclamationmark.triangle.fill")
            .symbolRenderingMode(.multicolor)
            .frame(width: WarningMark.width)
            .accessibilityLabel(label)
    }

    /// The width every mark of a row takes, a warning or not.
    static let width: CGFloat = 18
}
