import CoreGraphics

/// A presentation to write: groups of slides over the layouts of one theme.
/// Layouts and boxes are named by ID, so the writer needs no slot mapping.
public struct Deck: Equatable, Sendable {
    public var name: String
    public var groups: [DeckGroup]

    public init(name: String, groups: [DeckGroup]) {
        self.name = name
        self.groups = groups
    }
}

/// One group of the presentation. Two groups with the same name stay two groups.
public struct DeckGroup: Equatable, Sendable {
    public var name: String
    /// Nil writes a group without color.
    public var color: RGBAColor?
    /// The layout every slide of the group is copied from.
    public var layoutID: Layout.ID
    public var slides: [DeckSlide]

    public init(name: String, color: RGBAColor? = nil, layoutID: Layout.ID, slides: [DeckSlide]) {
        self.name = name
        self.color = color
        self.layoutID = layoutID
        self.slides = slides
    }
}

/// One slide. A box it doesn't mention keeps the theme's content.
public struct DeckSlide: Equatable, Sendable {
    /// The label on the slide's cue (OUT-7).
    public var label: String
    public var boxes: [Box.ID: DeckBox]

    public init(label: String, boxes: [Box.ID: DeckBox]) {
        self.label = label
        self.boxes = boxes
    }
}

/// The content of one box on one slide.
public struct DeckBox: Equatable, Sendable {
    public var text: BoxText
    /// Replaces the layout's frame for this box (OUT-18); nil keeps the layout's frame.
    public var frame: CGRect?

    public init(text: BoxText, frame: CGRect? = nil) {
        self.text = text
        self.frame = frame
    }
}
