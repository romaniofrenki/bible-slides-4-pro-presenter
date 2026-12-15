import SlidesCore
import SwiftUI

/// One slide in the grid, as ProPresenter shows it: its picture at the slide's proportions over
/// its label bar (`LabelBar`: the label; the marks' icons, the pins and the running number), with
/// 4 pt corners. The selected slide has a white ring 2 pt out (gray while the preview hasn't the
/// focus). A click selects it and its entry; a double click shows it large. A slide that can join
/// back has the join handle in the gap before it (PRV-3).
struct SlideThumbnail: View {
    let slide: PreviewSlide
    let width: Double
    let color: RGBAColor?
    /// Its verses with a decision of their own.
    let pinCount: Int
    let isSelected: Bool
    let previewHasFocus: Bool
    let select: () -> Void
    let showLarge: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            SlidePicture(slide: slide, size: CGSize(width: width, height: width / slide.aspectRatio),
                         region: "preview.slide.\(slide.number)")
            LabelBar(label: slide.label, trailing: String(slide.number), color: color,
                     marks: slide.marks.line, pinCount: pinCount)
        }
        .clipShape(RoundedRectangle(cornerRadius: SlidePaint.thumbnailCorner))
        // A 1 pt edge, so an empty slide shows on the dark ground.
        .background(RoundedRectangle(cornerRadius: SlidePaint.thumbnailCorner + 1)
            .fill(Color(nsColor: .separatorColor))
            .padding(-1))
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: SlidePaint.thumbnailCorner + Self.ringOffset)
                    .strokeBorder(previewHasFocus ? Look.onColor : Color.secondary, lineWidth: SlidePaint.selectionRingWidth)
                    .padding(-Self.ringOffset)
            }
        }
        .frame(width: width)
        .contentShape(Rectangle())
        .onTapGesture(count: 2, perform: showLarge)
        .simultaneousGesture(TapGesture().onEnded(select))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(slide.spokenLabel)
        .accessibilityValue([slide.marks.label, AppModel.breaksText(pinCount)].compactMap { $0 }.joined(separator: "; "))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, select)
        .accessibilityAction(named: "Show Large", showLarge)
        // In the gap before the slide, over the picture's middle: its own element.
        .overlay(alignment: .topLeading) {
            if let unit = slide.joinUnit {
                JoinHandle(slide: slide, unit: unit)
                    .position(x: -PreviewModel.thumbnailGap / 2, y: width / slide.aspectRatio / 2)
            }
        }
    }

    /// How far the ring's outer edge is from the thumbnail's.
    private static let ringOffset = SlidePaint.selectionRingGap + SlidePaint.selectionRingWidth
}

/// The small button in the grid's gap before a slide that can join back: a click pulls its first
/// verse onto the slide before (a `joinPrevious` decision on it). None between the parts of a
/// verse cut by the box.
private struct JoinHandle: View {
    static let size: Double = 18
    let slide: PreviewSlide
    let unit: VerseUnitID
    @Environment(AppModel.self) private var model

    var body: some View {
        Button {
            model.setDecision(.joinPrevious, unit: unit, entry: slide.id.entry)
        } label: {
            Image(systemName: "link.circle.fill")
                .resizable()
                .symbolRenderingMode(.palette)
                .foregroundStyle(Color(nsColor: .textBackgroundColor), Color(nsColor: .systemGray))
                .frame(width: Self.size, height: Self.size)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help("Join with the slide before (verse \(unit.verse) moves back)")
        .accessibilityLabel("Join with the slide before")
        .screenRegion("preview.join.\(slide.number)")
    }
}

/// A slide's or an entry's verses with a decision by hand: the pin, and the count above 1;
/// secondary, or on a group's color (`onColor`, a label bar) in the color around it.
struct PinCount: View {
    let count: Int
    var onColor = false

    var body: some View {
        if count > 0 {
            HStack(spacing: 2) {
                Image(systemName: "pin.fill")
                    .imageScale(.small)
                if count > 1 {
                    Text(String(count))
                        .monospacedDigit()
                }
            }
            .foregroundStyle(onColor ? AnyShapeStyle(.foreground) : AnyShapeStyle(.secondary))
            .fixedSize()
            .help(AppModel.breaksText(count) ?? "")
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(AppModel.breaksText(count) ?? "")
        }
    }
}

/// A slide's picture: the black slide shape at once, the picture drawn off the main actor when it
/// comes into view (and again when the size changes). Nothing but the picture is on the slide:
/// an overflow is drawn in it, the other marks are under it. A 1 pt separator edge around it
/// shows an empty slide on a dark pane.
struct SlidePicture: View {
    let slide: PreviewSlide
    let size: CGSize
    /// The screenshot region of the picture alone.
    let region: String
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
        ZStack {
            Color(cgColor: SlidePaint.background)
            if let picture {
                // Until a new one is drawn, the older picture stands in, stretched.
                Image(decorative: picture, scale: scale)
                    .resizable()
            }
        }
        .frame(width: size.width, height: size.height)
        .screenRegion(region)
        .background(Color(nsColor: .separatorColor).padding(-1))
        .task(id: Request(slide: slide, width: size.width, scale: scale)) {
            // Nil when this request was replaced meanwhile: a stale picture never lands.
            if let drawn = await model.preview.picture(of: slide, width: size.width, scale: scale) {
                picture = drawn
            }
        }
    }
}

/// A slide's marks in a line: each kind's icon once, a part with its place (`2/3`); on a group's
/// color (`onColor`, a label bar) all in the color around it. Hidden from VoiceOver: the slide's
/// own value says every mark in words.
struct SlideMarkLine: View {
    let marks: [SlideMarks.LineMark]
    var onColor = false

    var body: some View {
        HStack(spacing: 6) {
            ForEach(marks, id: \.kind) { mark in
                HStack(spacing: 2) {
                    MarkIcon(kind: mark.kind, onColor: onColor)
                    if let badge = mark.badge {
                        Text(badge)
                            .font(.callout)
                            .monospacedDigit()
                            .foregroundStyle(onColor ? AnyShapeStyle(.foreground) : AnyShapeStyle(.secondary))
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// A kind of mark as an icon, the same in a slide's label bar, in the group's header and on the
/// entry's row. On a group's color (`onColor`) each takes the color around it (white): red or
/// amber would fight the group's color.
struct MarkIcon: View {
    let kind: SlideIssue.Kind
    var onColor = false

    var body: some View {
        switch kind {
        case .overflow:
            Image(systemName: "rectangle.badge.xmark")
                .foregroundStyle(onColor ? AnyShapeStyle(.foreground) : AnyShapeStyle(.red))
        case .tight:
            if onColor {
                Image(systemName: "exclamationmark.triangle.fill")
            } else {
                WarningMark(label: "Tight fit")
            }
        case .split:
            Image(systemName: "square.split.1x2")
        case .noCounterpart:
            Image(systemName: "text.badge.xmark")
        }
    }
}

/// The counts of an entry's marks on its row: an icon per kind counted above 0, and its number
/// when above 1 (`rowNumber`).
struct MarkCountsView: View {
    let counts: MarkCounts

    var body: some View {
        HStack(spacing: 10) {
            ForEach(counts.shown, id: \.kind) { item in
                HStack(spacing: 3) {
                    MarkIcon(kind: item.kind)
                        // No taller than the reference's line.
                        .imageScale(.small)
                    if let number = item.rowNumber {
                        Text(number)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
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
