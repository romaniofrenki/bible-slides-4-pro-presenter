import SlidesCore
import SwiftUI

/// One slide in the grid: its picture at the slide's proportions, its label under it, and a thin
/// bar of its group's color under the label. The selected slide has a ring in the accent color
/// (gray while the preview hasn't the focus). A click selects it and its entry; a double click
/// also shows it large.
struct SlideThumbnail: View {
    let slide: PreviewSlide
    let width: Double
    let color: RGBAColor?
    let isSelected: Bool
    let previewHasFocus: Bool
    let select: () -> Void
    let showLarge: () -> Void

    var body: some View {
        // The label clears the selection ring.
        VStack(spacing: SlidePaint.selectionRingGap + SlidePaint.selectionRingWidth + 2) {
            SlidePicture(slide: slide, size: CGSize(width: width, height: width / slide.aspectRatio))
                .overlay {
                    if isSelected {
                        RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(previewHasFocus ? Color.accentColor : Color.secondary,
                                          lineWidth: SlidePaint.selectionRingWidth)
                            .padding(-SlidePaint.selectionRingGap - SlidePaint.selectionRingWidth)
                    }
                }
                .screenRegion("preview.slide.\(slide.number)")
            Text(slide.label)
                .font(.callout)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity)
            Rectangle()
                .fill(color.map(Color.init(rgba:)) ?? Color.clear)
                .frame(height: 3)
        }
        .frame(width: width)
        .contentShape(Rectangle())
        .onTapGesture(count: 2, perform: showLarge)
        .simultaneousGesture(TapGesture().onEnded(select))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(slide.spokenLabel)
        .accessibilityValue(slide.marks.label ?? "")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, select)
    }
}

/// A slide's picture: the black slide shape at once, the picture drawn off the main actor when it
/// comes into view (and again when the size changes), and the marks that sit on the slide placed
/// on their boxes. The overflow is in the picture itself.
struct SlidePicture: View {
    let slide: PreviewSlide
    let size: CGSize
    @Environment(AppModel.self) private var model
    @Environment(\.displayScale) private var scale
    @State private var picture: CGImage?

    /// What the picture depends on: a new one is drawn when it changes.
    private struct Request: Equatable {
        var slide: PreviewSlide
        var width: Double
        var scale: Double
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color(cgColor: SlidePaint.background)
            if let picture {
                // Until a new one is drawn, the older picture stands in, stretched.
                Image(decorative: picture, scale: scale)
                    .resizable()
            }
            ForEach(slide.marks.placements, id: \.boxID) { placement in
                MarksOnBox(placement: placement, slideSize: size)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .task(id: Request(slide: slide, width: size.width, scale: scale)) {
            picture = await model.preview.picture(of: slide, width: size.width, scale: scale)
        }
    }
}

/// The marks of one box, at its top trailing corner: the caution label of a tight fit, the part
/// of a split verse (`2/3`), the empty language.
private struct MarksOnBox: View {
    let placement: SlideMarks.Placement
    let slideSize: CGSize

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(placement.marks.enumerated()), id: \.offset) { _, mark in
                MarkBadge(mark: mark)
            }
        }
        .padding(4)
        .frame(width: placement.frame.width * slideSize.width, height: placement.frame.height * slideSize.height,
               alignment: .topTrailing)
        .offset(x: placement.frame.minX * slideSize.width, y: placement.frame.minY * slideSize.height)
        .accessibilityHidden(true)
    }
}

private struct MarkBadge: View {
    let mark: SlideMarks.Mark

    var body: some View {
        switch mark.kind {
        case .tight:
            WarningMark(label: mark.label)
        case .split, .noCounterpart, .overflow:
            Group {
                if let badge = mark.badge {
                    Text(badge).monospacedDigit()
                } else {
                    MarkIcon(kind: mark.issue)
                }
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(Color(cgColor: SlidePaint.badgeText))
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(Color(cgColor: SlidePaint.badgeBackground), in: Capsule())
            .help(mark.label)
        }
    }
}

/// A kind of mark as an icon, the same in the group's header, the entry's row and on the slide.
struct MarkIcon: View {
    let kind: SlideIssue.Kind

    var body: some View {
        switch kind {
        case .overflow:
            Image(systemName: "rectangle.badge.xmark")
                .foregroundStyle(Color(cgColor: SlidePaint.overflowOutline))
        case .tight:
            WarningMark()
        case .split:
            Image(systemName: "square.split.1x2")
        case .noCounterpart:
            Image(systemName: "text.badge.xmark")
        }
    }
}

/// The counts of an entry's marks: an icon and a number per kind, only those above 0.
struct MarkCountsView: View {
    let counts: MarkCounts

    var body: some View {
        HStack(spacing: 10) {
            ForEach(counts.shown, id: \.kind) { item in
                HStack(spacing: 3) {
                    MarkIcon(kind: item.kind)
                    Text("\(item.count)")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(item.label)
                .help(item.label)
            }
        }
    }
}

extension Color {
    init(rgba: RGBAColor) {
        self.init(.sRGB, red: rgba.red, green: rgba.green, blue: rgba.blue, opacity: rgba.alpha)
    }
}
