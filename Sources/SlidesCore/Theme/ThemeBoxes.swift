/// A text box as the theme sheet lists it for choosing (TH-3): the box, and the name it is shown by.
public struct NamedBox: Equatable, Sendable, Identifiable {
    public var box: Box
    /// The box's own name, or `Text box N` when it has none or shares it with another box of
    /// its layout; N counts the layout's text boxes in order, from 1.
    public var displayName: String

    public var id: Box.ID { box.id }

    public init(box: Box, displayName: String) {
        self.box = box
        self.displayName = displayName
    }
}

extension Layout {
    /// The layout's text boxes in order, each named for choosing. A mapping made from the list
    /// refers to its boxes by UUID, so unnamed and same-named boxes stay apart. A box literally
    /// named `Text box N` can share its shown name with a numbered unnamed box; they are still
    /// told apart by UUID.
    public var textBoxes: [NamedBox] {
        var counts: [String: Int] = [:]
        for box in boxes { counts[box.name, default: 0] += 1 }
        return boxes.enumerated().map { index, box in
            let unique = !box.name.isEmpty && counts[box.name] == 1
            return NamedBox(box: box, displayName: unique ? box.name : "Text box \(index + 1)")
        }
    }
}
