import SwiftUI

/// The layout being mapped, at the slide's proportions: every text box as a thin outline, the
/// mapped ones in the accent color; then, in a second pass over all outlines, each box named on a
/// small plate: a mapped box's slots in the primary color on an accent edge (legible whatever the
/// accent color), an unmapped box's own name in the secondary color on a gray edge. One element
/// for VoiceOver, whose value says the mapping in words.
struct LayoutPictureView: View {
    let picture: ThemeSheet.LayoutPicture
    let width: Double

    /// A plate's height: one `.caption` line and its padding. A box lower than that has its plate
    /// centred on it.
    private static let plateHeight: Double = 18

    var body: some View {
        let scale = picture.size.width > 0 ? width / picture.size.width : 0
        let height = picture.size.height * scale
        // The mapped boxes last, over the others.
        let outlines = picture.outlines.filter { $0.slots == nil } + picture.outlines.filter { $0.slots != nil }
        ZStack(alignment: .topLeading) {
            Color(nsColor: .textBackgroundColor)
            ForEach(outlines) { outline in
                let frame = scaled(outline.frame, scale)
                Rectangle()
                    .strokeBorder(outline.slots == nil ? Color.secondary : Color.accentColor,
                                  lineWidth: outline.slots == nil ? 1 : 2)
                    .frame(width: frame.width, height: frame.height)
                    .offset(x: frame.minX, y: frame.minY)
            }
            // Placed with the mapped boxes' first, drawn with them last.
            ForEach(plates(outlines, scale).reversed(), id: \.outline.id) { outline, origin in
                let mapped = outline.slots != nil
                Text(outline.slots ?? outline.name)
                    .font(.caption)
                    .foregroundStyle(mapped ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                    .lineLimit(1)
                    .padding(.horizontal, 4)
                    .frame(height: Self.plateHeight)
                    .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 3))
                    .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(mapped ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.secondary), lineWidth: 1))
                    .fixedSize()
                    .offset(x: origin.x, y: origin.y)
            }
        }
        .frame(width: width, height: height, alignment: .topLeading)
        .clipped()
        .overlay(Rectangle().strokeBorder(.separator))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Layout picture")
        .accessibilityValue(picture.spokenMapping)
    }

    /// Where each box's plate goes, the mapped boxes' first: 4 in from its top leading corner,
    /// centred on a box lower than a plate, and moved down under an earlier plate it would cover.
    private func plates(_ outlines: [ThemeSheet.LayoutPicture.Outline], _ scale: Double)
        -> [(outline: ThemeSheet.LayoutPicture.Outline, origin: CGPoint)] {
        var placed: [(outline: ThemeSheet.LayoutPicture.Outline, origin: CGPoint)] = []
        for outline in outlines.filter({ $0.slots != nil }) + outlines.filter({ $0.slots == nil }) {
            let frame = scaled(outline.frame, scale)
            let low = frame.height < Self.plateHeight + 6
            var origin = CGPoint(x: frame.minX + 4, y: low ? frame.midY - Self.plateHeight / 2 : frame.minY + 4)
            // A plate is at most about 120 wide; one that would overlap an earlier one goes under it.
            while let clash = placed.first(where: { abs($0.origin.x - origin.x) < 120 && abs($0.origin.y - origin.y) < Self.plateHeight + 2 }) {
                origin.y = clash.origin.y + Self.plateHeight + 2
            }
            placed.append((outline, origin))
        }
        return placed
    }

    private func scaled(_ rect: CGRect, _ scale: Double) -> CGRect {
        CGRect(x: rect.minX * scale, y: rect.minY * scale,
               width: max(rect.width * scale, 1), height: max(rect.height * scale, 1))
    }
}
