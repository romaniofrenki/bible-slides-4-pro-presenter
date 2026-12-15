import SlidesCore

/// The right column's preview (E13, PRV-1): the selected slide drawn at the column's width over
/// its label bar, and the words around it.
public struct ColumnPreview: Equatable, Sendable {
    /// The selected slide: its picture, its label and marks for the label bar.
    public var slide: PreviewSlide
    /// Its group's color: the label bar's.
    public var color: RGBAColor?
    /// The layout's size, at the heading's trailing edge: `1920 × 1080`.
    public var sizeText: String
    /// Its place in its group, at the label bar's trailing edge: `Slide 1 of 2`.
    public var position: String
    /// Its group's name, under the slide: `Иоанна 3:16-18`.
    public var groupName: String
    /// The fit in words, at the trailing edge under the slide: `Fits on the slide`, else the
    /// slide's first issue (an overflow before no counterpart) as the large slide words it, else
    /// its tight fit. A part of a cut verse fits: it isn't said here (the label bar shows it).
    public var fitText: String
    /// The fit is an issue (an overflow, a verse without a counterpart): said in amber.
    public var fitWarns: Bool

    /// What VoiceOver says after the slide's spoken label: `Slide 1 of 2, Иоанна 3:16-18, Fits on
    /// the slide`.
    public var spokenValue: String { [position, groupName, fitText].joined(separator: ", ") }
}

extension AppModel {
    /// The right column's preview of the selected slide; nil while no slide is selected
    /// (`columnPreviewEmptyText` says why).
    public var columnPreview: ColumnPreview? {
        let preview = preview
        guard let id = preview.selectedSlide, let slide = preview.slide(id), let group = preview.group(id.entry),
              let position = preview.position(of: id) else { return nil }
        let marks = slide.marks.marks
        let issue = marks.first { $0.issue == .overflow } ?? marks.first { $0.issue == .noCounterpart }
        let fit = issue ?? marks.first { $0.issue == .tight }
        let size = slide.layout.size
        return ColumnPreview(slide: slide, color: group.color,
                             sizeText: "\(Int(size.width.rounded())) × \(Int(size.height.rounded()))",
                             position: position, groupName: group.name,
                             fitText: fit?.label ?? "Fits on the slide", fitWarns: issue != nil)
    }

    /// Why the column shows no slide: the preview's own empty text while it has no slides; else
    /// the selected entry that gives none, by its typed text; else that no slide is selected.
    public var columnPreviewEmptyText: String? {
        guard columnPreview == nil else { return nil }
        if let empty = previewEmptyText { return empty }
        if let selection, let entry = workspace.job.entries.first(where: { $0.id == selection }),
           preview.group(selection) == nil {
            return "\(entry.text) gives no slides."
        }
        return "No slide is selected."
    }
}
