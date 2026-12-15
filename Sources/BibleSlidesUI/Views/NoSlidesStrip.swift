import SwiftUI

/// In the grid, in the place of an entry that gives no slides: a dashed amber strip, 36 high,
/// with the warning mark, the reference as typed in amber semibold, why it gives none, and
/// `No slides` at its trailing edge. A click selects the entry in the list; while it is selected
/// the strip takes the issue row's tint.
struct NoSlidesStrip: View {
    let item: SlideGridItem
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            HStack(spacing: 8) {
                WarningMark()
                Text(item.text)
                    .fontWeight(.semibold)
                    .lineLimit(1)
                    .fixedSize()
                Text(item.detail)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 8)
                if let trailing = item.trailingText {
                    Text(trailing)
                        // The system's gray, not the amber's lighter tone.
                        .foregroundStyle(Color.secondary)
                        .fixedSize()
                }
            }
            .font(.callout)
            .foregroundStyle(Look.amber)
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(isSelected ? Look.amberFill : Color.clear, in: RoundedRectangle(cornerRadius: Look.corner))
            .overlay(RoundedRectangle(cornerRadius: Look.corner).strokeBorder(Look.amberEdge, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
            .contentShape(RoundedRectangle(cornerRadius: Look.corner))
        }
        .buttonStyle(.plain)
        .help("Select the entry in the list")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([item.text, item.trailingText].compactMap { $0 }.joined(separator: ", "))
        .accessibilityValue(item.detail)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        // 8 above, as a group's header: with the stack's 8, 16 from the item before.
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }
}
