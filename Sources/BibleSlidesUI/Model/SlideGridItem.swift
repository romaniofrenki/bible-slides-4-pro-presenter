import SlidesCore

/// One item of the slide grid, in list order: an entry's group under its header, or, for an
/// entry that gives no slides, the dashed strip in its place.
public struct SlideGridItem: Identifiable, Equatable, Sendable {
    public let id: ListEntry.ID
    /// The reference as typed: the header's or the strip's first words (`Ин 3:16-17`).
    public var text: String
    /// The words after it: a header's reading and slide count (`Иоанна 3:16-17 · 2 slides`, the
    /// reading left out when it is the typed text); a strip's sentence, why it gives no slides.
    public var detail: String
    /// The entry's slides; nil for a strip.
    public var group: PreviewGroup?

    /// At a strip's trailing edge, the words beside its amber: `No slides`; nil for a group.
    public var trailingText: String? { group == nil ? "No slides" : nil }
}

extension AppModel {
    /// The grid's items, one per entry in list order, from the Review list's words (`reviewRows`)
    /// and the preview's groups; none while nothing is planned.
    public var gridItems: [SlideGridItem] {
        reviewRows.compactMap { row in
            if let group = preview.group(row.id) {
                return SlideGridItem(id: row.id, text: row.text,
                                detail: [row.reading, group.slideCount].compactMap { $0 }.joined(separator: " · "),
                                group: group)
            }
            return row.message.map { SlideGridItem(id: row.id, text: row.text, detail: $0, group: nil) }
        }
    }
}
