/// How the planner splits a passage into slides by default (SPL-1, SPL-2).
public enum SplitMode: String, Sendable, Codable, CaseIterable {
    /// Each verse unit on its own slide (SPL-1).
    case onePerVerse
    /// The next unit joins the slide while everything still fits (SPL-2).
    case joinIfFits
    /// Like `joinIfFits`, but only units that are one line alone join, and only a slide of such units (SPL-3).
    case joinOneLiners
    /// Every slide filled: a unit that doesn't join whole puts its first words on the slide, up
    /// to the last word that fits, and continues on the next slide (SPL-8).
    case fillSlides

    /// The mode in a few words, lowercase, to stand in a sentence: `one verse per slide`.
    public var sentence: String {
        switch self {
        case .onePerVerse: "one verse per slide"
        case .joinIfFits: "as many verses as fit"
        case .joinOneLiners: "one-line verses together"
        case .fillSlides: "slides filled, verses run on"
        }
    }
}

/// A break chosen by hand for one verse unit, on top of the mode (SPL-4).
public enum BreakDecision: String, Sendable, Codable {
    /// The unit starts a new slide.
    case newSlide
    /// The unit joins the slide before it, even when it doesn't fit (then flagged).
    case joinPrevious
    /// The unit has a slide of its own: nothing joins it, before or after.
    case alone
}

/// Which verses the reference box names (OUT-8, OUT-9).
public enum ReferenceMode: String, Sendable, Codable, CaseIterable {
    /// The verses of its own slide (the default).
    case slide
    /// The whole passage, on every slide.
    case passage
    /// The whole passage, on the passage's last slide only; every other reference box is empty.
    case last
    /// No reference: every reference box is empty.
    case none
}

/// What the planner needs besides the passage and the boxes: one per entry of the list, so two
/// entries with the same reference never share overrides.
public struct SlidePlanInput: Equatable, Sendable {
    public var mode: SplitMode
    /// Keyed by verse unit ID; an ID the passage doesn't have is ignored.
    public var overrides: [VerseUnitID: BreakDecision]
    public var referenceMode: ReferenceMode
    /// Verse numbers before each verse (OUT-10). A Psalm's title never has one.
    public var showVerseNumbers: Bool
    /// Each reference box moves up by the lines its verse box leaves empty (OUT-18); off, every
    /// box keeps the layout's frame.
    public var referenceFollowsText: Bool
    /// Each language's reference box text ends with its translation's `shortName` in brackets
    /// (OUT-13), where it shows a reference; off by default.
    public var showTranslationName: Bool

    public init(mode: SplitMode = .joinIfFits, overrides: [VerseUnitID: BreakDecision] = [:],
                referenceMode: ReferenceMode = .slide, showVerseNumbers: Bool = true,
                referenceFollowsText: Bool = true, showTranslationName: Bool = false) {
        self.mode = mode
        self.overrides = overrides
        self.referenceMode = referenceMode
        self.showVerseNumbers = showVerseNumbers
        self.referenceFollowsText = referenceFollowsText
        self.showTranslationName = showTranslationName
    }
}
