import CoreGraphics
import SlidesCore

/// Where a slide's verse units are in its verse boxes, and the places between them where a new
/// slide can start (PRV-3): what the slide shown large marks, outlines and pins. Read from the
/// core's layout of each verse box (`TextLayout.segmentPlaces` and its lines), never laid out
/// again. Every frame is a fraction of the slide's size, as `SlideMarks`' are.
public struct SlideVerses: Equatable, Sendable {
    public struct Verse: Equatable, Sendable {
        public var unit: VerseUnitID
        /// Its text, one rect a line, in every verse box that has it (language 1 first): the
        /// cursor's outline and the context menu's place.
        public var rects: [CGRect]
        /// Where it starts in the first language that has it: the x of its first glyph, its
        /// line's top and height, no width. The pin's place.
        public var start: CGRect
        /// The x where lines of its box begin, in the first language that has it: the slide's margin
        /// beside the text, where the pin sits clear of every verse.
        public var lineLeft: CGFloat
    }

    /// The place between two verses: a click starts a new slide at `unit`.
    public struct BreakMark: Equatable, Sendable {
        /// The verse after the place: the one a new slide would start with.
        public var unit: VerseUnitID
        /// Where `unit` starts, as `Verse.start`, in the verse box of the first language that has
        /// both verses (else the first that has `unit`).
        public var frame: CGRect
        public var language: Slot.Language
    }

    /// Every unit of the slide, in order, that some language shows.
    public var verses: [Verse]
    /// One per pair of neighbouring units.
    public var marks: [BreakMark]
    /// The slide holds a part of a verse cut by the box (SPL-5) or to fill the slides (SPL-8): no
    /// break goes inside it. The marks between its other verses stay.
    public var cutByBox: Bool

    /// `slots`: each box's slot in the deck's preset, to find the verse boxes and their languages.
    /// `measurer`: the planner's, whose layout the slide is drawn from.
    init(slide: DeckSlide, layout: Layout, slots: [Box.ID: Slot], measurer: TextKitMeasurer) {
        let size = layout.size
        let verseBoxes = slots.filter { $0.value.role == .verse }.sorted { $0.value < $1.value }
        // Per language, each unit's start and rects, in the slide's fractions.
        var languages: [(language: Slot.Language, starts: [VerseUnitID: CGRect], rects: [VerseUnitID: [CGRect]], lineLeft: CGFloat)] = []
        var cut = false
        for (boxID, slot) in verseBoxes {
            guard let themeBox = layout.box(id: boxID), let deckBox = slide.boxes[boxID] else { continue }
            let box = themeBox.placed(deckBox)
            let segments = deckBox.text.segments
            cut = cut || segments.contains { $0.part != nil }
            // A font that isn't installed stops the build before there is a slide.
            guard let text = try? measurer.layout(deckBox.text, in: box) else { continue }
            let found = Self.places(of: text, segments: segments)
            func fraction(_ rect: CGRect) -> CGRect {
                CGRect(x: (box.frame.minX + rect.minX) / size.width, y: (box.frame.minY + rect.minY) / size.height,
                       width: rect.width / size.width, height: rect.height / size.height)
            }
            let left = text.lines.map(\.rect.minX).min() ?? 0
            languages.append((slot.language, found.starts.mapValues(fraction), found.rects.mapValues { $0.map(fraction) },
                              fraction(CGRect(x: left, y: 0, width: 0, height: 0)).minX))
        }

        let units = slide.unitIDs
        verses = units.compactMap { unit in
            guard let first = languages.first(where: { $0.starts[unit] != nil }), let start = first.starts[unit] else { return nil }
            return Verse(unit: unit, rects: languages.flatMap { $0.rects[unit] ?? [] }, start: start, lineLeft: first.lineLeft)
        }
        marks = zip(units, units.dropFirst()).compactMap { before, unit in
            let both = languages.first { $0.starts[before] != nil && $0.starts[unit] != nil }
            guard let language = both ?? languages.first(where: { $0.starts[unit] != nil }),
                  let frame = language.starts[unit] else { return nil }
            return BreakMark(unit: unit, frame: frame, language: language.language)
        }
        cutByBox = cut
    }

    /// Each unit's start and its rects, one a line, in the box's points: from its first segment's
    /// place to where the next unit's segment starts (or its line's end).
    private static func places(
        of text: TextLayout, segments: [BoxText.Segment]
    ) -> (starts: [VerseUnitID: CGRect], rects: [VerseUnitID: [CGRect]]) {
        var starts: [VerseUnitID: CGRect] = [:]
        var ranges: [(unit: VerseUnitID, range: Range<Int>)] = []
        for place in text.segmentPlaces {
            guard let unit = segments[place.segment].unitID else { continue }
            if starts[unit] == nil {
                let line = text.lines[place.line].rect
                starts[unit] = CGRect(x: place.start.x, y: line.minY, width: 0, height: line.height)
            }
            if let last = ranges.last, last.unit == unit {
                ranges[ranges.count - 1].range = last.range.lowerBound..<place.range.upperBound
            } else {
                ranges.append((unit, place.range))
            }
        }
        // Where each character offset that starts a segment is drawn: a verse ends there.
        let startX = Dictionary(text.segmentPlaces.map { ($0.range.lowerBound, $0.start.x) }, uniquingKeysWith: { first, _ in first })
        var rects: [VerseUnitID: [CGRect]] = [:]
        for (unit, range) in ranges {
            for line in text.lines where line.range.lowerBound < range.upperBound && range.lowerBound < line.range.upperBound {
                let minX = line.range.contains(range.lowerBound) ? startX[range.lowerBound] ?? line.rect.minX : line.rect.minX
                let maxX = range.upperBound < line.range.upperBound ? startX[range.upperBound] ?? line.rect.maxX : line.rect.maxX
                rects[unit, default: []].append(CGRect(x: minX, y: line.rect.minY, width: max(maxX - minX, 0),
                                                       height: line.rect.height))
            }
        }
        return (starts, rects)
    }
}
