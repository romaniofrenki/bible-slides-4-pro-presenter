import CoreGraphics
import SlidesCore

/// What the preview marks on one slide (PRV-2): one mark per issue of the slide, each naming its
/// box. Derived from the slide's issues; only an overflow lays its box's text out (through the
/// renderer, the core's layout), so its count of hidden lines is the lines the picture dims.
///
/// The renderer draws an overflow (a red outline, the hidden lines dimmed) and nothing else on the
/// slide; the view shows each kind under the thumbnail (`line`) and each mark in words
/// (`Mark.label`) under the large slide and for VoiceOver.
public struct SlideMarks: Equatable, Sendable {
    public struct Mark: Equatable, Sendable {
        public enum Kind: Equatable, Sendable {
            /// The text doesn't fit: `hiddenLines` of it won't show whole.
            case overflow(hiddenLines: Int)
            /// It fits only just: worth a look in ProPresenter.
            case tight
            /// The box holds a part of a verse cut into parts, or two: the rest of one verse and
            /// the head of the next (SPL-8). Each part once, in the box's order; none when the box
            /// doesn't say which.
            case split([Place])
            /// A verse of the slide has no counterpart in this box's language: the box is empty.
            case noCounterpart
        }

        /// A part of a cut verse in the box: which part, of which verse (nil when the segment
        /// carries no unit).
        public struct Place: Equatable, Sendable {
            public var verse: Int?
            public var part: BoxText.Segment.Part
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
        /// The short text shown on the slide: `2/3` for a part, `2/2 · 1/3` for two; nil for the other kinds.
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
            case .split: .split(Self.parts(in: deckBox?.text))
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

    /// The parts the box holds, in order, one for each unit (a unit of several verses has a part's
    /// segment on each).
    private static func parts(in text: BoxText?) -> [Mark.Place] {
        var found: [(unit: VerseUnitID?, place: Mark.Place)] = []
        for segment in text?.segments ?? [] {
            guard let part = segment.part else { continue }
            if let last = found.last, last.unit == segment.unitID, last.place.part == part { continue }
            found.append((segment.unitID, Mark.Place(verse: segment.unitID?.verse, part: part)))
        }
        return found.map(\.place)
    }

    /// Every mark in words, for VoiceOver; nil without marks.
    public var label: String? {
        marks.isEmpty ? nil : marks.map(\.label).joined(separator: "; ")
    }

    /// The kinds of mark on the slide.
    public var kinds: Set<SlideIssue.Kind> { Set(marks.map(\.issue)) }

    /// A kind of mark as the line under a thumbnail shows it: its icon, and a part's place.
    public struct LineMark: Equatable, Sendable {
        public var kind: SlideIssue.Kind
        /// `2/3` for a part of a split verse; nil for the other kinds.
        public var badge: String?
    }

    /// The slide's marks under its thumbnail: each kind once, in `MarkCounts.kinds` order. Nothing
    /// but an overflow is drawn on the picture itself, so no mark covers the slide's text.
    public var line: [LineMark] {
        MarkCounts.kinds.compactMap { kind in
            guard let first = marks.first(where: { $0.issue == kind }) else { return nil }
            let badge = marks.lazy.filter { $0.issue == kind }.compactMap(\.badge).first
            return LineMark(kind: first.issue, badge: badge)
        }
    }

    /// `Verse box`, `Language 2 reference box`; a box without a slot by its name in the layout.
    private static func name(of box: Box, slot: Slot?, twoLanguages: Bool) -> String {
        guard let slot else { return "\(box.name.isEmpty ? box.id : box.name) box" }
        let role = slot.role == .verse ? "verse box" : "reference box"
        return twoLanguages ? "Language \(slot.language.rawValue) \(role)" : role.prefix(1).uppercased() + role.dropFirst()
    }
}

extension SlideMarks.Mark.Kind {
    /// `overflow, 2 lines hidden`, `tight fit`, `verse 5 part 2 of 3`,
    /// `verse 5 part 2 of 2, verse 8 part 1 of 3` (`part 2 of 3` where the verse isn't known),
    /// `no counterpart`.
    var words: String {
        switch self {
        case .overflow(let hidden): "overflow, \(hidden) \(hidden == 1 ? "line" : "lines") hidden"
        case .tight: "tight fit"
        case .split(let places) where !places.isEmpty:
            places.map { place in
                (place.verse.map { "verse \($0) " } ?? "") + "part \(place.part.index) of \(place.part.count)"
            }.joined(separator: ", ")
        case .split: "part of a split verse"
        case .noCounterpart: "no counterpart"
        }
    }

    var badge: String? {
        guard case .split(let parts) = self, !parts.isEmpty else { return nil }
        return parts.map { "\($0.part.index)/\($0.part.count)" }.joined(separator: " · ")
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
