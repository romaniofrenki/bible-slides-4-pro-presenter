import SlidesCore
import SwiftUI

/// The right column's top (E13, PRV-1): `Preview` with the layout's size, then the selected slide
/// drawn at the column's width over its label bar (`Ин 3:16` … `Slide 1 of 2`, 24 high), and under
/// them the group's name and the fit in words, in amber when it is an issue. With no slide
/// selected, in the slide's place, why (`columnPreviewEmptyText`). The grid's large slide and its
/// breaks by hand stay in the grid: this picture is only to look at.
struct ColumnPreviewPart: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let preview = model.columnPreview
        VStack(spacing: 0) {
            PaneHeading(title: "Preview", trailing: preview?.sizeText)
            Group {
                if let preview {
                    SelectedSlide(preview: preview)
                } else {
                    Text(model.columnPreviewEmptyText ?? "")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(16)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        // The slide's shape, so the settings under it stay where they are.
                        .aspectRatio(16 / 9, contentMode: .fit)
                        .background(Look.ground, in: RoundedRectangle(cornerRadius: 4))
                        .screenRegion("inspector.preview.empty")
                }
            }
            .padding(16)
        }
        .screenRegion("inspector.preview")
    }
}

/// The slide over its label bar, both with 4 pt corners, and the line under them.
private struct SelectedSlide: View {
    let preview: ColumnPreview
    @Environment(AppModel.self) private var model

    var body: some View {
        let slide = preview.slide
        VStack(alignment: .leading, spacing: 8) {
            VStack(spacing: 0) {
                Color.clear
                    .aspectRatio(slide.aspectRatio, contentMode: .fit)
                    .overlay {
                        GeometryReader { room in
                            SlidePicture(slide: slide, size: room.size, region: "inspector.preview.slide")
                        }
                    }
                LabelBar(label: slide.label, trailing: preview.position, color: preview.color,
                         marks: slide.marks.line, pinCount: model.pins(for: slide.id).count, height: 24)
            }
            .clipShape(RoundedRectangle(cornerRadius: 4))
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(preview.groupName)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 8)
                Text(preview.fitText)
                    .foregroundStyle(preview.fitWarns ? AnyShapeStyle(Look.amber) : AnyShapeStyle(.secondary))
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
                    .layoutPriority(1)
                    .screenRegion("inspector.preview.fit")
            }
            .font(.callout)
        }
        // One VoiceOver stop: the slide, its place, its group and its fit.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(slide.spokenLabel)
        .accessibilityValue([preview.position, preview.groupName, preview.fitText].joined(separator: ", "))
    }
}
