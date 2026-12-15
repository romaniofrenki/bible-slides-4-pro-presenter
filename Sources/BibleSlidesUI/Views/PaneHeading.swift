import SwiftUI

/// A column's heading, 36 high and 16 in, over a rule: its title (a header for VoiceOver) and, at
/// its trailing edge, a count or a size in tertiary (`5 references`, `1920 × 1080`). The Review
/// column's `Review`, the right column's `Preview`.
struct PaneHeading: View {
    let title: String
    let trailing: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                if let trailing {
                    Text(trailing)
                        .font(.subheadline)
                        .foregroundStyle(.tertiary)
                        .monospacedDigit()
                }
            }
            .padding(.horizontal, 16)
            .frame(height: 36)
            PaneRule()
        }
    }
}

/// A line between parts of a pane (`Look.rule`).
struct PaneRule: View {
    var body: some View {
        Look.rule.frame(height: 1)
    }
}
