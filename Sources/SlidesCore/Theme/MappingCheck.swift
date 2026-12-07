/// What stops a mapping from being used (TH-3). Each says itself in one sentence.
public enum MappingProblem: ExplainedError, Equatable, Sendable {
    /// The mapping has no box for this slot of a language it serves.
    case missing(Slot)
    /// One box, by its shown name (`Layout.textBoxes`), for these slots, in slot order.
    case usedTwice(box: String, [Slot])
    /// The slot's box, by UUID, belongs to another layout than the mapping's.
    case otherLayout(Slot)
    /// The layout or a box can't be found in the theme, as `SlotPreset.resolve(in:)` says.
    case unresolved(SlotPresetError)

    public func sentence(themeFile: String) -> String {
        switch self {
        case .missing(let slot):
            "the mapping has no box for \(slot.words)"
        case .usedTwice(let box, let slots):
            "the box \"\(box)\" is used more than once: for \(Self.list(slots.map(\.words)))"
        case .otherLayout(let slot):
            "the box for \(slot.words) is in another layout: a mapping's boxes must all be in one layout"
        case .unresolved(let error):
            error.sentence(themeFile: themeFile)
        }
    }

    /// `A`, `A and B`, `A, B and C`.
    private static func list(_ items: [String]) -> String {
        guard let last = items.last, items.count > 1 else { return items.first ?? "" }
        return items.dropLast().joined(separator: ", ") + " and " + last
    }
}

/// What works but deserves a word: the reference box won't follow the text (OUT-18).
public enum MappingNote: Equatable, Sendable {
    case notTopAligned(Slot)
    case shrinksText(Slot)

    /// The note in one sentence, starting lowercase.
    public var sentence: String {
        switch self {
        case .notTopAligned(let slot):
            "the verse box of language \(slot.language.rawValue) isn't top-aligned, so the reference box won't follow the text"
        case .shrinksText(let slot):
            "the verse box of language \(slot.language.rawValue) shrinks its text, so the reference box won't follow the text"
        }
    }
}

/// A mapping checked against a theme: what stops it, and the notes on it.
public struct MappingCheck: Equatable, Sendable {
    /// Layout first, then each slot in slot order, then the boxes used twice.
    public var problems: [MappingProblem]
    /// In slot order; for one box, not top-aligned before shrinking.
    public var notes: [MappingNote]

    /// No problems: the mapping resolves, a different box of one layout for every slot.
    public var isUsable: Bool { problems.isEmpty }

    public init(problems: [MappingProblem], notes: [MappingNote]) {
        self.problems = problems
        self.notes = notes
    }
}

extension SlotPreset {
    /// Checks the mapping for `languages` (1 or 2): a verse box and a reference box for each,
    /// all different boxes of one layout. Slots of other languages are ignored. Boxes are found
    /// as `resolve(in:)` finds them, by UUID and then by name, so a mapping that checks clean
    /// resolves to the boxes it was checked with; but a UUID that belongs to another layout's box
    /// is `otherLayout`, never replaced by a box of the same name.
    public func check(in theme: Theme, languages: Int) -> MappingCheck {
        var problems: [MappingProblem] = []
        var found: [(slot: Slot, box: NamedBox)] = []

        let layout: Layout?
        do {
            layout = try resolvedLayout(in: theme)
        } catch {
            problems.append(.unresolved(error))
            layout = nil
        }

        for slot in Slot.all(languages: languages) {
            guard let item = boxes[slot] else {
                problems.append(.missing(slot))
                continue
            }
            guard let layout else { continue }
            // A UUID of another layout's box is that box, even when a box of the same name is
            // in this layout: it is never taken by its name instead.
            if let id = item.id, layout.box(id: id) == nil,
               theme.layouts.contains(where: { $0.id != layout.id && $0.box(id: id) != nil }) {
                problems.append(.otherLayout(slot))
                continue
            }
            do {
                let box = try resolvedBox(item, for: slot, in: layout)
                found.append((slot, layout.textBoxes.first { $0.id == box.id }!))
            } catch {
                problems.append(.unresolved(error))
            }
        }

        var seen: [Box.ID] = []
        for (_, box) in found where !seen.contains(box.id) {
            seen.append(box.id)
            let slots = found.filter { $0.box.id == box.id }.map(\.slot)
            if slots.count > 1 { problems.append(.usedTwice(box: box.displayName, slots)) }
        }

        var notes: [MappingNote] = []
        for (slot, named) in found where slot.role == .verse {
            if named.box.style.verticalAlignment != .top { notes.append(.notTopAligned(slot)) }
            if named.box.style.shrinksTextToFit { notes.append(.shrinksText(slot)) }
        }
        return MappingCheck(problems: problems, notes: notes)
    }
}

private extension Slot {
    /// `the verse of language 1`.
    var words: String {
        "the \(role.rawValue) of language \(language.rawValue)"
    }
}
