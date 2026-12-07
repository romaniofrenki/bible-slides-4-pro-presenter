import CoreGraphics
import SlidesCore

/// What the preview marks on one slide (PRV-2): one mark per issue of the slide, each naming its
/// box. Derived from the slide's issues and the fits the planner measured, never from a layout of
/// its own, so the model can count them without drawing anything.
///
/// The renderer draws an overflow (a red outline, the hidden lines dimmed); the view places the
/// other marks as small native overlays on `Mark.frame`, labelled with `Mark.label` for VoiceOver.
public struct SlideMarks: Equatable, Sendable {
    public struct Mark: Equatable, Sendable {
        public enum Kind: Equatable, Sendable {
            /// The text doesn't fit: `hiddenLines` of it won't show (at least one).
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
    public init(slide: DeckSlide, layout: Layout, slots: [Box.ID: Slot]) {
        let twoLanguages = slots.values.contains { $0.language == .second }
        marks = slide.issues.compactMap { issue in
            guard let themeBox = layout.box(id: issue.boxID) else { return nil }
            let deckBox = slide.boxes[issue.boxID]
            let box = themeBox.placed(deckBox)
            let kind: Mark.Kind = switch issue.kind {
            case .overflow: .overflow(hiddenLines: deckBox?.fit.map { box.hiddenLines($0) } ?? 1)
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

    /// The kinds of mark on the slide.
    public var kinds: Set<SlideIssue.Kind> { Set(marks.map(\.issue)) }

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

    /// How many lines of a text with this fit don't show whole: its lines taken as equally tall
    /// (the fit's height over its lines), placed by the box's vertical alignment as the measurer
    /// places them. At least one, since the text overflows.
    func hiddenLines(_ fit: Fit) -> Int {
        guard fit.lines > 0 else { return 1 }
        let height = fit.height / Double(fit.lines)
        let available = frame.height - style.margins.top - style.margins.bottom
        let share: Double = switch style.verticalAlignment {
        case .top: 0
        case .middle: 0.5
        case .bottom: 1
        }
        let first = style.margins.top + (available - fit.height) * share
        let hidden = (0..<fit.lines).count { line in
            !shows(lineFrom: first + Double(line) * height, to: first + Double(line + 1) * height)
        }
        return max(hidden, 1)
    }
}
