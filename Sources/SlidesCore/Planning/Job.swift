import Foundation

/// One entry of the list as the user works on it. Its ID never changes, so moving, removing or
/// correcting an entry (IN-6, IN-8) keeps what hangs on it: its mode, its breaks and its color.
public struct ListEntry: Equatable, Sendable, Identifiable {
    public let id: UUID
    /// The entry as it would be typed on a line of its own (`ParsedEntry.standaloneText`).
    public var text: String
    /// Its own splitting mode (SPL-7); nil takes the list's default.
    public var mode: SplitMode?
    /// Its breaks set by hand (SPL-4), by verse unit.
    public var overrides: [VerseUnitID: BreakDecision]
    /// Its group's color (OUT-6); nil takes the palette's next one.
    public var color: RGBAColor?

    public init(id: UUID = UUID(), text: String, mode: SplitMode? = nil,
                overrides: [VerseUnitID: BreakDecision] = [:], color: RGBAColor? = nil) {
        self.id = id
        self.text = text
        self.mode = mode
        self.overrides = overrides
        self.color = color
    }
}

/// The list as the user works on it, and the one call that turns it into a deck. The command-line
/// tool and the app both use it. Nothing is cached: `build(with:)` computes from scratch.
public struct Job: Equatable, Sendable {
    /// The presentation's name.
    public var name: String
    public var entries: [ListEntry]
    /// The list's default splitting mode; an entry's own mode replaces it (SPL-7).
    public var mode: SplitMode = .joinIfFits
    public var referenceMode: ReferenceMode = .slide
    public var showVerseNumbers: Bool = true
    /// Each reference box moves up by the lines its verse box leaves empty (OUT-18).
    public var referenceFollowsText: Bool = true
    /// The translation's `shortName` after each reference (OUT-13).
    public var showTranslationName: Bool = false

    public init(name: String, entries: [ListEntry]) {
        self.name = name
        self.entries = entries
    }

    /// One entry per entry of the pasted list, in order, each with the text it would have on a
    /// line of its own.
    public init(name: String, list: String, names: BookNames = .standard) {
        self.init(name: name, entries: ReferenceParser(names: names).parse(list).map { ListEntry(text: $0.standaloneText) })
    }

    /// What a build needs from outside the list.
    public struct Resources: Sendable {
        /// One or two, in language order.
        public var sources: [any VerseSource]
        /// The translation whose numbering the list is typed in; nil only when there are no sources.
        public var typedIn: (any VerseSource)?
        public var theme: Theme
        public var presetForOneLanguage: SlotPreset
        public var presetForTwoLanguages: SlotPreset
        public var measurer: any Measurer
        public var palette: Palette
        /// The names each entry's book is read with.
        public var names: BookNames

        /// `typedIn` defaults to the first source.
        public init(sources: [any VerseSource], typedIn: (any VerseSource)? = nil, theme: Theme,
                    presetForOneLanguage: SlotPreset = .basicThemeSingle,
                    presetForTwoLanguages: SlotPreset = .basicThemeDouble,
                    measurer: any Measurer, palette: Palette = .standard, names: BookNames = .standard) {
            self.sources = sources
            self.typedIn = typedIn ?? sources.first
            self.theme = theme
            self.presetForOneLanguage = presetForOneLanguage
            self.presetForTwoLanguages = presetForTwoLanguages
            self.measurer = measurer
            self.palette = palette
            self.names = names
        }

        /// The preset a build over these sources uses: the one for two languages when there are two.
        var preset: SlotPreset {
            sources.count > 1 ? presetForTwoLanguages : presetForOneLanguage
        }

        /// Each box of `preset` and its slot, so the preview can name a box by its role and
        /// language; empty when the theme lacks the preset's layout or boxes. A box in two slots
        /// takes the earlier one (`Slot`'s order).
        public var boxSlots: [Box.ID: Slot] {
            guard let mapping = try? preset.resolve(in: theme) else { return [:] }
            return Dictionary(mapping.boxIDs.map { ($0.value, $0.key) }, uniquingKeysWith: min)
        }

        /// Each box's language when there are two sources, so an issue can name it
        /// (`SlideIssue.boxName`); empty for one source, or when the theme lacks the preset's boxes.
        public var boxLanguages: [Box.ID: Slot.Language] {
            sources.count > 1 ? boxSlots.mapValues(\.language) : [:]
        }
    }

    /// What became of one entry.
    public enum EntryResult: Equatable, Sendable {
        /// It has a group in the deck, planned from this passage.
        case planned(Passage)
        /// Its text is not one reference: the parser's outcome for it.
        case notRead(ParsedEntry.Outcome)
        /// It is a reference, but gives no passage.
        case failed(PassageError)
    }

    /// Why a whole build fails, besides the theme's errors.
    public enum BuildError: ExplainedError, Equatable {
        /// No verse source to read the list in.
        case noTranslation

        public func sentence(themeFile: String) -> String {
            switch self {
            case .noTranslation: "no translation to read the list in"
            }
        }
    }

    public struct Output: Equatable, Sendable {
        public var deck: Deck
        /// One per entry, by its ID.
        public var results: [ListEntry.ID: EntryResult]
    }

    /// The deck of the list: one group per planned entry, in order, and what became of every entry.
    /// An entry that isn't planned is left out and never stops the others.
    ///
    /// - Throws: problems of the resources, never of an entry: `BuildError.noTranslation` without a
    ///   source, `SlotPresetError` when the theme lacks
    ///   the preset's layout or a box, `StylerError` when a box's font isn't installed,
    ///   `SlidePlannerError` when the preset has no box for a language of the sources.
    public func build(with resources: Resources) throws -> Output {
        guard !resources.sources.isEmpty, let typedIn = resources.typedIn else { throw BuildError.noTranslation }
        let mapping = try resources.preset.resolve(in: resources.theme)
        // `resolve` found the layout and every box in this theme.
        let layout = resources.theme.layout(id: mapping.layoutID)!
        let boxes = mapping.boxIDs.mapValues { layout.box(id: $0)! }
        let parser = ReferenceParser(names: resources.names)

        var groups: [DeckGroup] = []
        var results: [ListEntry.ID: EntryResult] = [:]
        var paletteIndex = 0
        for entry in entries {
            let result = Self.read(entry.text, parser: parser, typedIn: typedIn, sources: resources.sources)
            results[entry.id] = result
            guard case .planned(let passage) = result else { continue }
            let input = SlidePlanInput(mode: entry.mode ?? mode, overrides: entry.overrides,
                                       referenceMode: referenceMode, showVerseNumbers: showVerseNumbers,
                                       referenceFollowsText: referenceFollowsText, showTranslationName: showTranslationName)
            let slides = try SlidePlanner.plan(passage, input: input, boxes: boxes, measurer: resources.measurer)
            var color = entry.color
            if color == nil {
                color = resources.palette.color(at: paletteIndex)
                paletteIndex += 1
            }
            groups.append(DeckGroup(name: passage.referenceText(translation: 0), color: color,
                                    layoutID: mapping.layoutID, slides: slides, entryID: entry.id))
        }
        return Output(deck: Deck(name: name, groups: groups), results: results)
    }

    /// An entry's text as one reference, and its passage: `.planned` when there is one.
    /// `withText` reads the list through it too, so both ask the sources the same verses.
    static func read(_ text: String, parser: ReferenceParser, typedIn: any VerseSource,
                             sources: [any VerseSource]) -> EntryResult {
        let parsed = parser.parse(text)
        guard let first = parsed.first else { return .notRead(.notAReference(.noNumbers, at: 0)) }
        guard parsed.count == 1, case .reference(let reference) = first.outcome else { return .notRead(first.outcome) }
        do {
            return .planned(try PassageBuilder.passage(for: reference, typedIn: typedIn, from: sources))
        } catch {
            return .failed(error)
        }
    }
}
