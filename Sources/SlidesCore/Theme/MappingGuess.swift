import Foundation

/// The first guess of a mapping (TH-3): what fills a new mapping before anyone touches it. It is
/// a guess, and may be incomplete; `SlotPreset.check(in:languages:)` says whether it can be used.
public struct MappingGuess: Equatable, Sendable {
    /// The layout and the slots the guess could fill, each with its name and UUID. Named after
    /// the layout, as the built-in presets are.
    public var preset: SlotPreset
    /// The slots of the languages asked for that got no box, in slot order.
    public var missing: [Slot]

    public var isComplete: Bool { missing.isEmpty }

    public init(preset: SlotPreset, missing: [Slot]) {
        self.preset = preset
        self.missing = missing
    }
}

extension Theme {
    /// The first guess for `languages` (1 or 2): the first layout whose boxes carry the
    /// `Basic theme` names, taken by name; else the first layout with a box for every slot (or,
    /// without one, the first with the most text boxes), taken by shape. Only boxes with an area
    /// count. Nil when no layout has a text box with an area.
    public func guessedMapping(languages: Int) -> MappingGuess? {
        let builtIn = SlotPreset.builtIn(languages: languages)
        let needed = Slot.all(languages: languages).count
        let most = layouts.map(\.guessable.count).max() ?? 0
        let layout = layouts.first { $0.boxesNamed(as: builtIn) != nil }
            ?? layouts.first { $0.guessable.count >= needed }
            ?? layouts.first { $0.guessable.count == most }
        guard let layout, most > 0 else { return nil }
        return layout.guessedMapping(languages: languages)
    }
}

extension Layout {
    /// The guess within this layout: the boxes carrying the `Basic theme` names when all are
    /// there, each once; otherwise by shape. The largest boxes by area are the verse boxes (ties:
    /// the higher, then the one further left), in language order from the top. A verse box's
    /// reference box is the nearest box that isn't a verse box and whose top is at or below the
    /// verse box's middle, nearest measured from the verse box's bottom centre to the box's top
    /// centre; a box both could take goes to the nearer verse box. A box without an area (a line,
    /// a point) is never guessed.
    public func guessedMapping(languages: Int) -> MappingGuess {
        let slots = Slot.all(languages: languages)
        let chosen = boxesNamed(as: .builtIn(languages: languages)) ?? boxesByShape(languages: languages)
        return MappingGuess(
            preset: SlotPreset(
                name: name,
                layout: .init(name: name, id: id),
                boxes: chosen.mapValues { .init(name: $0.name, id: $0.id) }
            ),
            missing: slots.filter { chosen[$0] == nil }
        )
    }

    /// The box for each of the preset's slots by exact name, or nil when a name matches no box
    /// or more than one.
    fileprivate func boxesNamed(as preset: SlotPreset) -> [Slot: Box]? {
        var chosen: [Slot: Box] = [:]
        for (slot, item) in preset.boxes {
            let named = guessable.filter { $0.name == item.name }
            guard named.count == 1 else { return nil }
            chosen[slot] = named[0]
        }
        return chosen
    }

    /// The text boxes with an area: only these are guessed.
    fileprivate var guessable: [Box] {
        boxes.filter { $0.frame.width > 0 && $0.frame.height > 0 }
    }

    private func boxesByShape(languages: Int) -> [Slot: Box] {
        let byArea = guessable.sorted { a, b in
            let areaA = a.frame.width * a.frame.height, areaB = b.frame.width * b.frame.height
            if areaA != areaB { return areaA > areaB }
            return (a.frame.minY, a.frame.minX) < (b.frame.minY, b.frame.minX)
        }
        let verses = byArea.prefix(languages).sorted { ($0.frame.minY, $0.frame.minX) < ($1.frame.minY, $1.frame.minX) }
        var chosen: [Slot: Box] = [:]
        for (language, verse) in zip([Slot.Language.first, .second], verses) {
            chosen[Slot(role: .verse, language: language)] = verse
        }

        // Every pair of verse box and a box under its middle, nearest first; each takes its
        // nearest still free. On equal distance, language 1 first, then the box further left.
        let verseIDs = Set(verses.map(\.id))
        let candidates = guessable.filter { !verseIDs.contains($0.id) }
        var pairs: [(language: Slot.Language, box: Box, distance: Double)] = []
        for (language, verse) in zip([Slot.Language.first, .second], verses) {
            for box in candidates where box.frame.minY >= verse.frame.midY {
                let distance = hypot(box.frame.midX - verse.frame.midX, box.frame.minY - verse.frame.maxY)
                pairs.append((language, box, distance))
            }
        }
        pairs.sort { ($0.distance, $0.language.rawValue, $0.box.frame.minX) < ($1.distance, $1.language.rawValue, $1.box.frame.minX) }
        var taken = Set<Box.ID>()
        for pair in pairs {
            let slot = Slot(role: .reference, language: pair.language)
            guard chosen[slot] == nil, !taken.contains(pair.box.id) else { continue }
            chosen[slot] = pair.box
            taken.insert(pair.box.id)
        }
        return chosen
    }
}

extension Slot {
    /// The slots a mapping for `languages` (1 or 2) needs, in slot order.
    static func all(languages: Int) -> [Slot] {
        [Language.first, .second].prefix(languages).flatMap { [Slot(role: .verse, language: $0), Slot(role: .reference, language: $0)] }
    }
}

extension SlotPreset {
    /// The built-in `Basic theme` preset for `languages` (1 or 2).
    static func builtIn(languages: Int) -> SlotPreset {
        languages == 1 ? .basicThemeSingle : .basicThemeDouble
    }
}
