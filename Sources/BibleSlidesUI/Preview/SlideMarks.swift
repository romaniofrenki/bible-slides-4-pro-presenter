import CoreGraphics
import SlidesCore

/// What the preview marks on one slide (PRV-2): one mark per issue of the slide, each naming its
/// box. Derived from the slide's issues; only an overflow lays its box's text out (through the
/// renderer, the core's layout), so its count of hidden lines is the lines the picture dims.
///
/// The renderer draws an overflow (a red outline, the hidden lines dimmed); the view places the
/// other marks as small native overlays on `Mark.frame`, labelled with `Mark.label` for VoiceOver.
public struct SlideMarks: Equatable, Sendable {
    public struct Mark: Equatable, Sendable {
        public enum Kind: Equatable, Sendable {
            /// The text doesn't fit: `hiddenLines` of it won't show whole.
            case overflow(hiddenLines: Int)
            /// It fits only just: worth a look in ProPresenter.
            case tight
            /// The box holds a part of a verse cut into parts; nil when the box doesn't say which.
            case split(BoxText.Segment.Part?)
            /// A verse of the slide has no counterpart in this box's language: the box is empty.
            case noCounterpart
        }

        public var kind: Kind
        /// The issue's kind, for counting.
        public var issue: SlideIssue.Kind
        public var boxID: Box.ID
        /// The box's frame on the slide (the moved frame when the deck moved it), as fractions
        /// of the slide's size: where the view places the mark.
        public var frame: CGRect
        /// The mark in words, naming its box: `Language 2 verse box: no counterpart`.
        public var label: String
        /// The short text shown on the slide: `2/3` for a part; nil for the other kinds.
        public var badge: String?
    }

    /// In the order of the slide's issues (language 1 first, the verse box before the reference box).
    public var marks: [Mark]

    /// `slots`: each box's slot in the deck's preset (`Job.Resources.boxSlots`), to name it.
    /// `renderer`: lays out an overflowing box, to count the lines it dims.
    init(slide: DeckSlide, layout: Layout, slots: [Box.ID: Slot], renderer: SlideRenderer) {
        let twoLanguages = slots.values.contains { $0.language == .second }
        marks = slide.issues.compactMap { issue in
            guard let themeBox = layout.box(id: issue.boxID) else { return nil }
            let deckBox = slide.boxes[issue.boxID]
            let box = themeBox.placed(deckBox)
            let kind: Mark.Kind = switch issue.kind {
            case .overflow: .overflow(hiddenLines: renderer.drawn(themeBox, on: slide)?.hiddenLines.count ?? 0)
            case .tight: .tight
            case .split: .split(deckBox?.text.segments.lazy.compactMap(\.part).first)
            case .noCounterpart: .noCounterpart
            }
            let name = Self.name(of: box, slot: slots[box.id], twoLanguages: twoLanguages)
            return Mark(kind: kind, issue: issue.kind, boxID: box.id,
                        frame: CGRect(x: box.frame.minX / layout.size.width, y: box.frame.minY / layout.size.height,
                                      width: box.frame.width / layout.size.width,
                                      height: box.frame.height / layout.size.height),
                        label: "\(name): \(kind.words)", badge: kind.badge)
        }
    }

    /// Every mark in words, for VoiceOver; nil without marks.
    public var label: String? {
        marks.isEmpty ? nil : marks.map(\.label).joined(separator: "; ")
    }

    /// The kinds of mark on the slide.
    public var kinds: Set<SlideIssue.Kind> { Set(marks.map(\.issue)) }

    /// The marks a box shows on the slide, where they go.
    public struct Placement: Equatable, Sendable {
        public var boxID: Box.ID
        /// The box's frame, as fractions of the slide's size.
        public var frame: CGRect
        public var marks: [Mark]
    }

    /// The marks the view places on the slide, box by box in the order of the marks: all but an
    /// overflow, which the picture shows (a red outline, the hidden lines dimmed).
    public var placements: [Placement] {
        var placements: [Placement] = []
        for mark in marks where mark.issue != .overflow {
            if let index = placements.firstIndex(where: { $0.boxID == mark.boxID }) {
                placements[index].marks.append(mark)
            } else {
                placements.append(Placement(boxID: mark.boxID, frame: mark.frame, marks: [mark]))
            }
        }
        return placements
    }

    /// `Verse box`, `Language 2 reference box`; a box without a slot by its name in the layout.
    private static func name(of box: Box, slot: Slot?, twoLanguages: Bool) -> String {
        guard let slot else { return "\(box.name.isEmpty ? box.id : box.name) box" }
        let role = slot.role == .verse ? "verse box" : "reference box"
        return twoLanguages ? "Language \(slot.language.rawValue) \(role)" : role.prefix(1).uppercased() + role.dropFirst()
    }
}

extension SlideMarks.Mark.Kind {
    /// `overflow, 2 lines hidden`, `tight fit`, `part 2 of 3`, `no counterpart`.
    var words: String {
        switch self {
        case .overflow(let hidden): "overflow, \(hidden) \(hidden == 1 ? "line" : "lines") hidden"
        case .tight: "tight fit"
        case .split(let part?): "part \(part.index) of \(part.count)"
        case .split(nil): "part of a split verse"
        case .noCounterpart: "no counterpart"
        }
    }

    var badge: String? {
        guard case .split(let part?) = self else { return nil }
        return "\(part.index)/\(part.count)"
    }
}

extension Box {
    /// The box as the slide shows it: in the deck's frame when the deck moved it (OUT-18).
    func placed(_ deckBox: DeckBox?) -> Box {
        var box = self
        if let frame = deckBox?.frame { box.frame = frame }
        return box
    }

    /// A line from `top` to `bottom`, in the box's coordinates (y down), shows whole between the
    /// box's margins. Half a point of slack, so a line that ends exactly at the edge shows.
    func shows(lineFrom top: Double, to bottom: Double) -> Bool {
        let slack = 0.5
        return top >= style.margins.top - slack && bottom <= frame.height - style.margins.bottom + slack
    }
}
