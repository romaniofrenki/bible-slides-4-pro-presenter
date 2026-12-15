import CoreGraphics
import Observation
import SlidesCore

/// One group of the Preview pane: an entry's slides.
public struct PreviewGroup: Identifiable, Equatable, Sendable {
    /// The entry it was built from: one group per entry.
    public let id: ListEntry.ID
    public var name: String
    public var color: RGBAColor?
    /// The color as the color well names it (its check mark, and VoiceOver's value): `Automatic`
    /// when the entry has none of its own, else the palette color's name, else `Custom`.
    public var colorName: String
    /// `2 slides`.
    public var slideCount: String
    /// The marks on its slides, counted.
    public var markCounts: MarkCounts
    public var slides: [PreviewSlide]
}

/// One slide of the preview: its label, its marks, and what its picture is drawn from.
public struct PreviewSlide: Identifiable, Equatable, Sendable {
    /// The slide's entry and its place in the entry's group: stays while a replan keeps the slide.
    public struct ID: Hashable, Sendable {
        public let entry: ListEntry.ID
        public let index: Int

        public init(entry: ListEntry.ID, index: Int) {
            self.entry = entry
            self.index = index
        }
    }

    public let id: ID
    /// Its place in the deck, from 1.
    public var number: Int
    public var label: String
    public var marks: SlideMarks
    /// The verse the join handle before this slide pulls back onto the slide before it (PRV-3):
    /// its first unit, when the slide isn't its group's first and doesn't go on with a verse cut
    /// into parts (no handle between the parts); nil otherwise.
    public var joinUnit: VerseUnitID?
    /// The deck's slide and the layout it is copied from: all its picture depends on.
    public let slide: DeckSlide
    public let layout: Layout

    /// The slide's width over its height.
    public var aspectRatio: Double { layout.size.width / layout.size.height }

    /// `Slide 5, Ин 3:16`: what VoiceOver says for it.
    public var spokenLabel: String { "Slide \(number), \(label)" }

    /// As large as fits in `room`, at the slide's proportions.
    public func size(fitting room: CGSize) -> CGSize {
        guard room.width > 0, room.height > 0 else { return .zero }
        let width = min(room.width, room.height * aspectRatio)
        return CGSize(width: width, height: width / aspectRatio)
    }
}

/// A color the color well offers, by name.
public struct ColorChoice: Equatable, Sendable {
    public var name: String
    public var color: RGBAColor
}

/// How many slides carry each kind of mark: what a group's header and an entry's row show.
public struct MarkCounts: Equatable, Sendable {
    /// The order the kinds are shown in.
    public static let kinds: [SlideIssue.Kind] = [.overflow, .tight, .split, .noCounterpart]

    private var slides: [SlideIssue.Kind: Int] = [:]

    public init() {}

    /// The slides with a mark of this kind (a slide counts once, however many of its boxes have one).
    public subscript(kind: SlideIssue.Kind) -> Int { slides[kind] ?? 0 }

    public var total: Int { slides.values.reduce(0, +) }

    /// One kind's count, and its words: `2 slides overflow`.
    public struct Item: Equatable, Sendable {
        public var kind: SlideIssue.Kind
        public var count: Int
        public var label: String

        /// The number beside its icon on an entry's row: only above 1, where a bare `1` would
        /// read as part of the reference.
        public var rowNumber: String? { count > 1 ? String(count) : nil }
    }

    /// The kinds counted above 0, in `kinds` order.
    public var shown: [Item] {
        Self.kinds.compactMap { kind in
            self[kind] > 0 ? Item(kind: kind, count: self[kind], label: Self.words(self[kind], kind)) : nil
        }
    }

    /// Every count above 0 in words, for VoiceOver; nil when there is none.
    public var label: String? {
        shown.isEmpty ? nil : shown.map(\.label).joined(separator: ", ")
    }

    mutating func add(_ marks: SlideMarks) {
        for kind in marks.kinds { add(kind) }
    }

    /// One more slide with a mark of `kind`.
    mutating func add(_ kind: SlideIssue.Kind) {
        slides[kind, default: 0] += 1
    }

    /// `1 slide overflows`, `2 slides are a tight fit`. English only, as `AppModel.counted`.
    private static func words(_ count: Int, _ kind: SlideIssue.Kind) -> String {
        let one = count == 1
        let what = switch kind {
        case .overflow: one ? "overflows" : "overflow"
        case .tight: one ? "is a tight fit" : "are a tight fit"
        case .split: one ? "holds a part of a verse" : "hold a part of a verse"
        case .noCounterpart: one ? "has a verse without a counterpart" : "have a verse without a counterpart"
        }
        return "\(AppModel.counted(count, "slide")) \(what)"
    }

    mutating func add(_ counts: MarkCounts) {
        slides.merge(counts.slides, uniquingKeysWith: +)
    }
}

/// The Preview pane's state (PRV-1, PRV-2): the newest plan's groups with their slides and marks,
/// the thumbnails' size, the selected slide, the slide shown large and where the pane should
/// scroll. Owned by `AppModel`, which hands it every plan (`show`) and every change of the entry
/// selection (`entrySelected`); selecting a slide selects its entry back (`selectEntry`).
@MainActor @Observable
public final class PreviewModel {
    public static let thumbnailWidths: ClosedRange<Double> = 120...480
    public static let defaultThumbnailWidth: Double = 200
    /// What ⌘+ and ⌘− change the width by.
    public static let thumbnailStep: Double = 40
    /// Between thumbnails across a row: wider than the join handle (18) that sits in it.
    public static let thumbnailGap: Double = 20
    /// The color well's colors: the palette's, by name.
    public static let colorChoices: [ColorChoice] = zip(
        ["Red", "Blue", "Green", "Purple", "Orange", "Teal", "Magenta", "Olive"], Palette.standard.colors
    ).map { ColorChoice(name: $0, color: $1) }

    /// Where the pane should scroll: an entry's group (its entry was selected) or a slide (the
    /// arrows walked to it). The view scrolls, then calls `scrolled()`.
    public enum ScrollTarget: Hashable, Sendable {
        case group(ListEntry.ID)
        case slide(PreviewSlide.ID)
    }

    /// The newest plan's groups, in list order; none while nothing is planned.
    public private(set) var groups: [PreviewGroup] = []
    /// The thumbnails' width in points, within `thumbnailWidths`; remembered.
    public private(set) var thumbnailWidth: Double
    public private(set) var selectedSlide: PreviewSlide.ID?
    public private(set) var scrollTarget: ScrollTarget?
    /// Grows each time the pane should take the keys (`Next Issue` went to a slide); the pane
    /// takes the focus when it changes.
    public private(set) var focusRequestCount = 0
    /// The pane has the window's focus, as it last said (`focusChanged`): the large view's keys
    /// and the `Slide` menu act only then.
    public private(set) var isFocused = false
    private var showsLargeSlide = false
    /// The verse the cursor was put on (PRV-3); counts only while it is on the selected slide.
    private var cursorUnit: VerseUnitID?

    /// Selects an entry in the list; set by the owner.
    @ObservationIgnored var selectEntry: (ListEntry.ID?) -> Void = { _ in }
    /// The entry selected in the list, as the owner last said.
    @ObservationIgnored private var selectedEntry: ListEntry.ID?
    /// Every slide's ID in order, and each one's place in it: the walk in O(1).
    @ObservationIgnored private var order: [PreviewSlide.ID] = []
    @ObservationIgnored private var places: [PreviewSlide.ID: Int] = [:]
    @ObservationIgnored private var groupIndex: [ListEntry.ID: Int] = [:]
    @ObservationIgnored private let preferences: Preferences
    @ObservationIgnored let renderer: SlideRenderer
    /// Each box's slot in the newest plan's preset: which boxes are verse boxes, in which language.
    @ObservationIgnored private var slots: [Box.ID: Slot] = [:]
    /// The last slide's verses, so a redraw of the large slide doesn't lay its boxes out again.
    @ObservationIgnored private var lastVerses: (slide: PreviewSlide, verses: SlideVerses)?

    init(preferences: Preferences, renderer: SlideRenderer) {
        self.preferences = preferences
        self.renderer = renderer
        thumbnailWidth = (preferences.thumbnailWidth ?? Self.defaultThumbnailWidth).clamped(to: Self.thumbnailWidths)
    }

    // MARK: - What the pane shows

    /// The selected slide while it is shown large; nil when the grid shows.
    public var largeSlide: PreviewSlide? {
        showsLargeSlide ? selectedSlide.flatMap(slide) : nil
    }

    /// `Slide 2 of 3`: where the slide is in its group, under the large slide.
    public func position(of id: PreviewSlide.ID) -> String? {
        guard slide(id) != nil, let group = group(id.entry) else { return nil }
        return "Slide \(id.index + 1) of \(group.slides.count)"
    }

    /// The entry's group; nil when the entry gives no slides.
    public func group(_ entry: ListEntry.ID) -> PreviewGroup? {
        groupIndex[entry].map { groups[$0] }
    }

    public func slide(_ id: PreviewSlide.ID) -> PreviewSlide? {
        guard let group = groupIndex[id.entry], groups[group].slides.indices.contains(id.index) else { return nil }
        return groups[group].slides[id.index]
    }

    /// The marks of the entry's slides, counted: for its row in the Review pane.
    public func markCounts(for entry: ListEntry.ID) -> MarkCounts {
        groupIndex[entry].map { groups[$0].markCounts } ?? MarkCounts()
    }

    /// Where the slide's verses are and the places between them (PRV-3), from the core's layout
    /// of its verse boxes; nil for a slide that isn't there.
    public func verses(of id: PreviewSlide.ID) -> SlideVerses? {
        guard let slide = slide(id) else { return nil }
        if let last = lastVerses, last.slide == slide { return last.verses }
        let verses = SlideVerses(slide: slide.slide, layout: slide.layout, slots: slots, measurer: renderer.measurer)
        lastVerses = (slide, verses)
        return verses
    }

    /// The verse the large view's cursor is on: the one put there, while it is on the selected
    /// slide, else the slide's first; nil without a selected slide.
    public var verseCursor: VerseUnitID? {
        guard let units = selectedSlide.flatMap(slide)?.slide.unitIDs else { return nil }
        return cursorUnit.flatMap { units.contains($0) ? $0 : nil } ?? units.first
    }

    /// The size items (⌘+ ⌘−) are on only while the grid shows slides, and within the bounds.
    public var canEnlargeThumbnails: Bool { showsGrid && thumbnailWidth < Self.thumbnailWidths.upperBound }
    public var canShrinkThumbnails: Bool { showsGrid && thumbnailWidth > Self.thumbnailWidths.lowerBound }

    /// The width a thumbnail is drawn at in a pane `paneWidth` wide: `thumbnailWidth`, but never
    /// wider than the pane less its 20 pt edges.
    public func thumbnailWidth(inPane paneWidth: Double) -> Double {
        max(min(thumbnailWidth, paneWidth - 40), 1)
    }

    /// View ▸ the large slide (⌘Y): on while there are slides.
    public var canToggleLargeSlide: Bool { !order.isEmpty }
    public var largeSlideMenuTitle: String { showsLargeSlide ? "Show All Slides" : "Show Slide Large" }

    /// How many thumbnails a row of the grid holds in a pane `paneWidth` wide: between the 20 pt
    /// edges, `thumbnailGap` apart, at least one.
    public func columns(inPane paneWidth: Double) -> Int {
        let width = thumbnailWidth(inPane: paneWidth)
        return max(Int((paneWidth - 40 + Self.thumbnailGap) / (width + Self.thumbnailGap)), 1)
    }

    private var showsGrid: Bool { !groups.isEmpty && !showsLargeSlide }

    /// The slide drawn `width` points wide at its own proportions, `scale` pixels a point: drawn
    /// off the main actor, from the cache when it was drawn before. Nil when the asking task was
    /// cancelled (the thumbnail went, or asks for another size): a picture no longer wanted is
    /// never handed back, and one not yet started is never drawn.
    public nonisolated func picture(of slide: PreviewSlide, width: Double, scale: Double) async -> CGImage? {
        let renderer = renderer
        let size = CGSize(width: width, height: width / slide.aspectRatio)
        let drawing = Task.detached { () -> CGImage? in
            guard !Task.isCancelled else { return nil }
            return renderer.picture(of: slide.slide, layout: slide.layout, size: size, scale: scale)
        }
        let picture = await withTaskCancellationHandler { await drawing.value } onCancel: { drawing.cancel() }
        return Task.isCancelled ? nil : picture
    }

    // MARK: - Actions

    /// The slider: the width, kept within `thumbnailWidths`, and remembered.
    public func setThumbnailWidth(_ width: Double) {
        thumbnailWidth = width.clamped(to: Self.thumbnailWidths)
        preferences.thumbnailWidth = thumbnailWidth
    }

    /// ⌘+.
    public func enlargeThumbnails() {
        setThumbnailWidth(thumbnailWidth + Self.thumbnailStep)
    }

    /// ⌘−.
    public func shrinkThumbnails() {
        setThumbnailWidth(thumbnailWidth - Self.thumbnailStep)
    }

    /// A click on a slide: selects it and its entry. The pane doesn't scroll: the slide is in view.
    public func select(_ slide: PreviewSlide.ID) {
        guard self.slide(slide) != nil else { return }
        selectedSlide = slide
        cursorUnit = nil
        selectEntry(slide.entry)
    }

    /// → : the next slide, into the next group at a group's end; the first without a selection.
    public func selectNextSlide() {
        walk(to: selectedSlide.flatMap { places[$0] }.map { min($0 + 1, order.count - 1) } ?? 0)
    }

    /// ← : the previous slide, into the previous group at a group's start; the last without a selection.
    public func selectPreviousSlide() {
        walk(to: selectedSlide.flatMap { places[$0] }.map { max($0 - 1, 0) } ?? order.count - 1)
    }

    /// ↓ and ↑ in the grid: `rowsDown` rows (1 or -1) in the same column, rows of `columns`
    /// slides in each group. From a group's last row on to the next group's first (from its first
    /// row to the previous group's last), where the column gives way to the row's last slide when
    /// the row is shorter. The first slide without a selection for ↓, the last for ↑; nothing at
    /// the deck's ends.
    public func selectSlide(rowsDown: Int, columns: Int) {
        guard let current = selectedSlide, let group = groupIndex[current.entry], columns > 0 else {
            return rowsDown > 0 ? selectNextSlide() : selectPreviousSlide()
        }
        let count = groups[group].slides.count
        let (row, column) = (current.index / columns, current.index % columns)
        let target: PreviewSlide.ID?
        if rowsDown > 0 {
            if (row + 1) * columns < count {
                target = PreviewSlide.ID(entry: current.entry, index: min((row + 1) * columns + column, count - 1))
            } else {
                target = groups.dropFirst(group + 1).first { !$0.slides.isEmpty }
                    .map { PreviewSlide.ID(entry: $0.id, index: min(column, columns - 1, $0.slides.count - 1)) }
            }
        } else if row > 0 {
            target = PreviewSlide.ID(entry: current.entry, index: (row - 1) * columns + column)
        } else {
            target = groups.prefix(group).last { !$0.slides.isEmpty }.map { previous in
                let lastRow = (previous.slides.count - 1) / columns
                return PreviewSlide.ID(entry: previous.id, index: min(lastRow * columns + column, previous.slides.count - 1))
            }
        }
        if let target, let place = places[target] { walk(to: place) }
    }

    /// Space: shows the selected slide large (the first when none is selected), or the grid again.
    public func toggleLargeSlide() {
        if showsLargeSlide { return closeLargeSlide() }
        if selectedSlide == nil { selectNextSlide() }
        showsLargeSlide = selectedSlide != nil
    }

    /// Esc: the grid again.
    public func closeLargeSlide() {
        guard showsLargeSlide else { return }
        showsLargeSlide = false
        // Back in the grid, where the slide is.
        if let selectedSlide { scrollTarget = .slide(selectedSlide) }
    }

    /// A double click on a slide, or VoiceOver's `Show Large`: that slide, large.
    public func showLarge(_ slide: PreviewSlide.ID) {
        guard self.slide(slide) != nil else { return }
        select(slide)
        showsLargeSlide = true
    }

    /// ↓ and ↑ in the large view: the cursor to the next or previous verse of the slide, and on
    /// from its last verse to the next slide's first (from its first to the previous slide's
    /// last), across groups; a verse cut into parts is on each of its slides. Nothing at the
    /// deck's ends.
    public func moveVerseCursor(by step: Int) {
        guard let current = selectedSlide, let place = places[current], let units = slide(current)?.slide.unitIDs,
              let cursor = verseCursor, let index = units.firstIndex(of: cursor) else { return }
        if units.indices.contains(index + step) {
            cursorUnit = units[index + step]
            return
        }
        let next = place + (step > 0 ? 1 : -1)
        guard order.indices.contains(next), let nextUnits = slide(order[next])?.slide.unitIDs else { return }
        reveal(order[next])
        cursorUnit = step > 0 ? nextUnits.first : nextUnits.last
    }

    /// A click on a verse of the large slide: the cursor goes to it, when it is on the slide.
    public func setVerseCursor(_ unit: VerseUnitID) {
        guard let units = selectedSlide.flatMap(slide)?.slide.unitIDs, units.contains(unit) else { return }
        cursorUnit = unit
    }

    /// The pane took the window's focus or lost it.
    public func focusChanged(_ focused: Bool) {
        isFocused = focused
        if focused { self.focused() }
    }

    /// The pane takes the keys.
    func requestFocus() {
        focusRequestCount += 1
    }

    /// `Next Issue` stopped at the slide: selects it and its entry, and scrolls to it.
    func reveal(_ slide: PreviewSlide.ID) {
        guard self.slide(slide) != nil else { return }
        selectedSlide = slide
        cursorUnit = nil
        scrollTarget = .slide(slide)
        selectEntry(slide.entry)
    }

    /// The pane took the focus: with no slide selected, the first is, so the keys have one to act on.
    public func focused() {
        if selectedSlide == nil, let first = order.first { select(first) }
    }

    /// The pane scrolled to `scrollTarget`.
    public func scrolled() {
        scrollTarget = nil
    }

    // MARK: - From the owner

    /// The newest plan's deck over the theme it was built with, each box's slot (to name a
    /// marked box) and the colors the entries chose (to name a group's); nil while nothing is planned. Lays out only the boxes that overflow, to count
    /// their hidden lines. Keeps the selected slide while it is there, else the nearest slide of
    /// its entry, else the first slide of an entry selected before it had any.
    func show(_ deck: Deck?, theme: Theme? = nil, slots: [Box.ID: Slot] = [:],
              ownColors: [ListEntry.ID: RGBAColor] = [:]) {
        // The large view's cursor stays on its verse, on whichever slide the new plan puts it.
        let cursor = showsLargeSlide ? verseCursor : nil
        self.slots = slots
        lastVerses = nil
        var groups: [PreviewGroup] = []
        var number = 0
        for group in deck?.groups ?? [] {
            // The app's deck comes from `Job.build`, which gives every group its entry and a
            // layout of the theme it was built over.
            guard let entry = group.entryID, let layout = theme?.layout(id: group.layoutID) else { continue }
            var counts = MarkCounts()
            let slides = group.slides.enumerated().map { index, slide in
                let marks = SlideMarks(slide: slide, layout: layout, slots: slots, renderer: renderer)
                counts.add(marks)
                number += 1
                return PreviewSlide(id: PreviewSlide.ID(entry: entry, index: index), number: number, label: slide.label,
                                    marks: marks, joinUnit: Self.joinUnit(of: slide, after: index > 0 ? group.slides[index - 1] : nil),
                                    slide: slide, layout: layout)
            }
            let colorName = ownColors[entry].map { color in Self.colorChoices.first { $0.color == color }?.name ?? "Custom" }
            groups.append(PreviewGroup(id: entry, name: group.name, color: group.color, colorName: colorName ?? "Automatic",
                                       slideCount: AppModel.counted(slides.count, "slide"),
                                       markCounts: counts, slides: slides))
        }
        self.groups = groups
        groupIndex = Dictionary(groups.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
        order = groups.flatMap { $0.slides.map(\.id) }
        places = Dictionary(order.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })

        if let selected = selectedSlide, let group = groupIndex[selected.entry], !groups[group].slides.isEmpty {
            selectedSlide = PreviewSlide.ID(entry: selected.entry, index: min(selected.index, groups[group].slides.count - 1))
        } else if let entry = selectedEntry, let first = firstSlide(of: entry) {
            // The entry was selected before it had slides: now they are there to scroll to.
            selectedSlide = first
            scrollTarget = .group(entry)
        } else {
            selectedSlide = nil
        }
        if let cursor, let selected = selectedSlide, let group = groupIndex[selected.entry],
           slide(selected)?.slide.unitIDs.contains(cursor) != true,
           let holding = groups[group].slides.first(where: { $0.slide.unitIDs.contains(cursor) }) {
            selectedSlide = holding.id
        }
        cursorUnit = cursor
        if selectedSlide == nil { showsLargeSlide = false }
    }

    /// The entry selected in the list changed: its first slide is selected and its group
    /// scrolled to, unless the selected slide is already one of its own (it was clicked).
    func entrySelected(_ entry: ListEntry.ID?) {
        selectedEntry = entry
        guard selectedSlide?.entry != entry || entry == nil else { return }
        selectedSlide = entry.flatMap { firstSlide(of: $0) }
        cursorUnit = nil
        if let entry, selectedSlide != nil { scrollTarget = .group(entry) }
        if selectedSlide == nil { showsLargeSlide = false }
    }

    // MARK: - Helpers

    /// The first unit of `slide`, when there is a slide before it in the group that doesn't end
    /// with that same unit (a verse cut into parts).
    private static func joinUnit(of slide: DeckSlide, after previous: DeckSlide?) -> VerseUnitID? {
        guard let previous, let first = slide.unitIDs.first, previous.unitIDs.last != first else { return nil }
        return first
    }

    private func firstSlide(of entry: ListEntry.ID) -> PreviewSlide.ID? {
        groupIndex[entry].flatMap { groups[$0].slides.first?.id }
    }

    private func walk(to place: Int) {
        guard order.indices.contains(place), order[place] != selectedSlide else { return }
        reveal(order[place])
    }
}

private extension Double {
    func clamped(to range: ClosedRange<Double>) -> Double {
        Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}
