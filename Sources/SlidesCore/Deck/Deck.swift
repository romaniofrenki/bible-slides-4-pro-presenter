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
    /// The list entry the group was built from, so the preview knows which entry a click belongs
    /// to; nil for a group built by hand. The writer ignores it.
    public var entryID: ListEntry.ID?

    public init(name: String, color: RGBAColor? = nil, layoutID: Layout.ID, slides: [DeckSlide],
                entryID: ListEntry.ID? = nil) {
        self.name = name
        self.color = color
        self.layoutID = layoutID
        self.slides = slides
        self.entryID = entryID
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

    /// The verse units on the slide, read from its segments: each once, in order. A verse box
    /// lists every unit of its slide, a unit without a verse in its language as an empty
    /// segment, so they are read from one box: the one with the most segments that carry an ID
    /// (on a tie, the smaller box ID). A verse unit cut into parts (SPL-5) is on each of its
    /// part slides, so over a group's slides it repeats on consecutive slides.
    public var unitIDs: [VerseUnitID] {
        // `max(by:)` keeps the first of equal elements: with the boxes in ID order, the smaller ID.
        let lists = boxes.sorted { $0.key < $1.key }.map { $0.value.text.segments.compactMap(\.unitID) }
        var result: [VerseUnitID] = []
        // A unit's segments (two verses of a unit, or the parts of a split one) carry one ID.
        for unitID in lists.max(by: { $0.count < $1.count }) ?? [] where !result.contains(unitID) {
            result.append(unitID)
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
        /// The box holds a part of a verse unit that was cut because it doesn't fit an empty
        /// box (SPL-5), or to fill a slide (SPL-8).
        case split

        /// `overflow`, `tight`, `no counterpart`, `split`.
        public var sentence: String {
            switch self {
            case .overflow: "overflow"
            case .tight: "tight"
            case .noCounterpart: "no counterpart"
            case .split: "split"
            }
        }
    }

    public var kind: Kind
    public var boxID: Box.ID

    public init(kind: Kind, boxID: Box.ID) {
        self.kind = kind
        self.boxID = boxID
    }

    /// `bibleVerse_de (language 2) no counterpart`: the box as `boxName` names it, then the kind.
    public func sentence(in layout: Layout?, languages: [Box.ID: Slot.Language] = [:]) -> String {
        "\(Self.boxName(boxID, in: layout, languages: languages)) \(kind.sentence)"
    }

    /// `bibleVerse`, or `bibleVerse_de (language 2)` when the deck has two languages: a box by its
    /// name in `layout` (its ID when the layout lacks it), with its language from `languages`
    /// (`Job.Resources.boxLanguages`), since a theme's names needn't say which language a box holds.
    public static func boxName(_ id: Box.ID, in layout: Layout?, languages: [Box.ID: Slot.Language] = [:]) -> String {
        let name = layout?.box(id: id)?.name ?? id
        return languages[id].map { "\(name) (language \($0.rawValue))" } ?? name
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
