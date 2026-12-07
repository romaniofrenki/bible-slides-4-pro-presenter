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
    /// What the preview flags on this slide, each naming its box. The writer ignores them.
    public var issues: [SlideIssue]

    public init(label: String, boxes: [Box.ID: DeckBox], issues: [SlideIssue] = []) {
        self.label = label
        self.boxes = boxes
        self.issues = issues
    }

    /// The verse units on the slide, read from its segments: each once, in passage order. A unit
    /// that only one box has (no counterpart in the other language) sits before the next unit
    /// that box shares with the boxes read before it.
    public var unitIDs: [VerseUnitID] {
        var result: [VerseUnitID] = []
        for id in boxes.keys.sorted() {
            let ids = boxes[id]!.text.segments.compactMap(\.unitID)
            for (index, unitID) in ids.enumerated() where !result.contains(unitID) {
                let next = ids[(index + 1)...].lazy.compactMap { result.firstIndex(of: $0) }.first
                result.insert(unitID, at: next ?? result.endIndex)
            }
        }
        return result
    }
}

/// Something on a slide worth a look, in the box it names.
public struct SlideIssue: Equatable, Sendable {
    public enum Kind: String, Sendable {
        /// The text doesn't fit: ProPresenter would cut it off.
        case overflow
        /// It fits only just (`Fit.tight`).
        case tight
        /// A verse unit of the slide has no verse in this box's language (SRC-9).
        case noCounterpart
    }

    public var kind: Kind
    public var boxID: Box.ID

    public init(kind: Kind, boxID: Box.ID) {
        self.kind = kind
        self.boxID = boxID
    }
}

/// The content of one box on one slide.
public struct DeckBox: Equatable, Sendable {
    public var text: BoxText
    /// Replaces the layout's frame for this box (OUT-18); nil keeps the layout's frame.
    public var frame: CGRect?
    /// How the text sits in the box, as the planner measured it; nil when not measured.
    /// The writer ignores it.
    public var fit: Fit?

    public init(text: BoxText, frame: CGRect? = nil, fit: Fit? = nil) {
        self.text = text
        self.frame = frame
        self.fit = fit
    }
}
