/// A layout and a box per slot, stored the way ProPresenter stores its own mapping:
/// by name and, when known, by UUID. Built-in presets carry names only; a saved one may carry both.
public struct SlotPreset: Equatable, Sendable, Codable {
    public struct Item: Equatable, Sendable, Codable {
        public var name: String
        public var id: String?

        public init(name: String, id: String? = nil) {
            self.name = name
            self.id = id
        }

        // A missing UUID is written as null, so every saved item has the same keys.
        public func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(name, forKey: .name)
            try container.encode(id, forKey: .id)
        }
    }

    public var name: String
    public var layout: Item
    public var boxes: [Slot: Item]

    public init(name: String, layout: Item, boxes: [Slot: Item]) {
        self.name = name
        self.layout = layout
        self.boxes = boxes
    }

    /// `Basic theme`, one language.
    public static let basicThemeSingle = SlotPreset(
        name: "BibleVerses Regular",
        layout: Item(name: "BibleVerses Regular"),
        boxes: [
            Slot(role: .verse, language: .first): Item(name: "bibleVerse"),
            Slot(role: .reference, language: .first): Item(name: "Reference"),
        ]
    )

    /// `Basic theme`, two languages.
    public static let basicThemeDouble = SlotPreset(
        name: "BibleVerses Double Lang",
        layout: Item(name: "BibleVerses Double Lang"),
        boxes: [
            Slot(role: .verse, language: .first): Item(name: "bibleVerse_main"),
            Slot(role: .reference, language: .first): Item(name: "reference_main"),
            Slot(role: .verse, language: .second): Item(name: "bibleVerse_de"),
            Slot(role: .reference, language: .second): Item(name: "reference_de"),
        ]
    )

    /// Finds the layout and each box: by UUID when the theme has it, otherwise by exact name.
    /// A name that matches nothing, or more than one, is an error that names it.
    public func resolve(in theme: Theme) throws(SlotPresetError) -> SlotMapping {
        let layout = try resolvedLayout(in: theme)
        var boxIDs: [Slot: Box.ID] = [:]
        // In slot order, so the same preset always reports the same error first.
        for slot in boxes.keys.sorted() {
            boxIDs[slot] = try resolvedBox(boxes[slot]!, for: slot, in: layout).id
        }
        return SlotMapping(layoutID: layout.id, boxIDs: boxIDs)
    }

    /// The preset's layout in `theme`, found as `resolve(in:)` finds it.
    func resolvedLayout(in theme: Theme) throws(SlotPresetError) -> Layout {
        switch Self.match(self.layout, among: theme.layouts, name: \.name) {
        case .one(let found): found
        case .none: throw .layoutNotFound(name: self.layout.name)
        case .many: throw .ambiguousLayout(name: self.layout.name)
        }
    }

    /// The box `item` names for `slot` in `layout`, found as `resolve(in:)` finds it.
    func resolvedBox(_ item: Item, for slot: Slot, in layout: Layout) throws(SlotPresetError) -> Box {
        switch Self.match(item, among: layout.boxes, name: \.name) {
        case .one(let box): box
        case .none: throw .boxNotFound(slot: slot, name: item.name, layout: layout.name)
        case .many: throw .ambiguousBox(slot: slot, name: item.name, layout: layout.name)
        }
    }

    // MARK: - JSON (the format of saved presets, TH-4)

    /// `{"name", "layout": {"name", "id"}, "boxes": [{"role", "language", "name", "id"}]}`,
    /// the boxes in slot order.
    private enum CodingKeys: String, CodingKey {
        case name, layout, boxes
    }

    private struct BoxEntry: Codable {
        var role: Slot.Role
        var language: Slot.Language
        var name: String
        var id: String?

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(role, forKey: .role)
            try container.encode(language, forKey: .language)
            try container.encode(name, forKey: .name)
            try container.encode(id, forKey: .id)
        }
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decode(String.self, forKey: .name)
        layout = try container.decode(Item.self, forKey: .layout)
        boxes = [:]
        for entry in try container.decode([BoxEntry].self, forKey: .boxes) {
            let slot = Slot(role: entry.role, language: entry.language)
            guard boxes[slot] == nil else {
                throw DecodingError.dataCorruptedError(
                    forKey: .boxes, in: container,
                    debugDescription: "The slot \(entry.role.rawValue) \(entry.language.rawValue) appears twice."
                )
            }
            boxes[slot] = Item(name: entry.name, id: entry.id)
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
        try container.encode(layout, forKey: .layout)
        let entries = boxes.keys.sorted().map { slot in
            BoxEntry(role: slot.role, language: slot.language, name: boxes[slot]!.name, id: boxes[slot]!.id)
        }
        try container.encode(entries, forKey: .boxes)
    }

    // MARK: - Matching

    private enum Match<Element> {
        case one(Element), none, many
    }

    private static func match<Element: Identifiable>(
        _ item: Item, among elements: [Element], name: KeyPath<Element, String>
    ) -> Match<Element> where Element.ID == String {
        if let id = item.id, let found = elements.first(where: { $0.id == id }) {
            return .one(found)
        }
        let named = elements.filter { $0[keyPath: name] == item.name }
        switch named.count {
        case 0: return .none
        case 1: return .one(named[0])
        default: return .many
        }
    }
}

/// A preset resolved against one theme: the layout and the box for each slot, by ID.
public struct SlotMapping: Equatable, Sendable {
    public var layoutID: Layout.ID
    public var boxIDs: [Slot: Box.ID]

    public init(layoutID: Layout.ID, boxIDs: [Slot: Box.ID]) {
        self.layoutID = layoutID
        self.boxIDs = boxIDs
    }
}

public enum SlotPresetError: ExplainedError, Equatable {
    case layoutNotFound(name: String)
    case ambiguousLayout(name: String)
    case boxNotFound(slot: Slot, name: String, layout: String)
    case ambiguousBox(slot: Slot, name: String, layout: String)

    public func sentence(themeFile: String) -> String {
        let why = switch self {
        case .layoutNotFound(let name): "it has no layout named \"\(name)\""
        case .ambiguousLayout(let name): "it has more than one layout named \"\(name)\""
        case .boxNotFound(_, let name, let layout): "its layout \"\(layout)\" has no box named \"\(name)\""
        case .ambiguousBox(_, let name, let layout): "its layout \"\(layout)\" has more than one box named \"\(name)\""
        }
        return "\(Explanation.themeFile(themeFile)) can't be used: \(why)"
    }
}
