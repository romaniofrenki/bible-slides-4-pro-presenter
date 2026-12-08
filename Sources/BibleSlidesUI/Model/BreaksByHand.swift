import Foundation
import SlidesCore

/// A choice of the large view's keys, the `Slide` menu and a verse's context menu (PRV-3): what
/// it decides for the verse, its plain key and its menu title.
public enum BreakChoice: CaseIterable, Sendable {
    case newSlide, join, alone, automatic

    /// The decision it sets on the verse; `automatic` gives the verse back to the rule.
    public var decision: BreakDecision? {
        switch self {
        case .newSlide: .newSlide
        case .join: .joinPrevious
        case .alone: .alone
        case .automatic: nil
        }
    }

    /// The plain key in the large view, as the line under the slide names it.
    public var key: String {
        switch self {
        case .newSlide: "B"
        case .join: "J"
        case .alone: "A"
        case .automatic: "⌫"
        }
    }

    /// The menu item's title; the `Slide` menu adds ⌥⌘ and the key.
    public var title: String {
        switch self {
        case .newSlide: "Start New Slide Here"
        case .join: "Join to Slide Before"
        case .alone: "Give Verse Its Own Slide"
        case .automatic: "Break Automatically"
        }
    }

    /// The key's job in a few words, for the line under the slide.
    var shortName: String {
        switch self {
        case .newSlide: "new slide"
        case .join: "join"
        case .alone: "alone"
        case .automatic: "automatic"
        }
    }

    /// `B new slide · J join · A alone · ⌫ automatic`: the line under the large slide.
    public static let keysLine = allCases.map { "\($0.key) \($0.shortName)" }.joined(separator: " · ")

    /// `Keys: B new slide, J join, A alone, Delete automatic`: the line as VoiceOver says it.
    public static let spokenKeysLine = "Keys: " + allCases.map { choice in
        "\(choice == .automatic ? "Delete" : choice.key) \(choice.shortName)"
    }.joined(separator: ", ")
}

/// The modifier keys held with a key press, as the view reads them.
public struct KeyModifiers: OptionSet, Sendable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let command = KeyModifiers(rawValue: 1 << 0)
    public static let option = KeyModifiers(rawValue: 1 << 1)
    public static let control = KeyModifiers(rawValue: 1 << 2)
    public static let shift = KeyModifiers(rawValue: 1 << 3)
}

/// A plain key of the large view (PRV-3), made by the view from the key pressed.
public enum SlideKey: Equatable, Sendable {
    case up, down, newSlide, join, alone, automatic

    /// The letter keys `B`, `J` and `A`, in either case, and the letters a Russian keyboard
    /// types on those keys (`И`, `О`, `Ф`): the key counts, not the layout. Nil for any other.
    public init?(character: Character) {
        switch character.lowercased() {
        case "b", "и": self = .newSlide
        case "j", "о": self = .join
        case "a", "ф": self = .alone
        default: return nil
        }
    }
}

/// A verse with a decision of its own on a slide: its pin (PRV-3).
public struct BreakPin: Equatable, Sendable {
    public var unit: VerseUnitID
    public var decision: BreakDecision
    /// Removing the decision would leave the entry's slides as they are: the pin is dimmed.
    public var changesNothing: Bool
    /// `Verse 3: new slide`, `…, changes nothing`: VoiceOver's name and the pin's help.
    public var label: String
}

/// Breaks by hand (SPL-4, PRV-3): setting and clearing one verse unit's decision on an entry, and
/// all of an entry's; the large view's cursor actions, keys and menu items; the pins and the
/// marks the preview shows. Each change is one undo step and hangs on the entry, so it stays
/// through fixes of its text. Nothing changes while a sheet is open.
extension AppModel {
    // MARK: - Decisions on an entry

    /// The unit's decision on the entry, replacing the one it had; nil gives the unit back to the
    /// automatic rule. One undo step. When the unit is on the slide shown large, the cursor goes
    /// to it and stays with it once the deck is planned again.
    public func setDecision(_ decision: BreakDecision?, unit: VerseUnitID, entry: ListEntry.ID) {
        guard !isShowingSheet else { return }
        preview.setVerseCursor(unit)
        change { workspace in
            guard let index = workspace.job.entries.firstIndex(where: { $0.id == entry }) else { return }
            workspace.job.entries[index].overrides[unit] = decision
        }
    }

    /// `Clear Breaks`: every decision of the entry goes, in one undo step.
    public func clearBreaks(entry: ListEntry.ID) {
        guard canClearBreaks(entry: entry) else { return }
        setOverrides([:], for: entry)
    }

    /// `Clear Breaks` is on: the entry has decisions (also ones its text no longer reaches), and no
    /// sheet is open.
    public func canClearBreaks(entry: ListEntry.ID) -> Bool {
        !isShowingSheet && workspace.job.entries.contains { $0.id == entry && !$0.overrides.isEmpty }
    }

    /// The `Entry` menu's `Clear Breaks`: on while the selected entry has decisions.
    public var canClearBreaksOfSelection: Bool {
        selection.map(canClearBreaks) ?? false
    }

    /// The `Entry` menu's `Clear Breaks`, on the selected entry.
    public func clearBreaksOfSelection() {
        if let selection { clearBreaks(entry: selection) }
    }

    /// `1 break set by hand`, `3 breaks set by hand`: a slide's or an entry's pins counted, for
    /// VoiceOver and the help; nil for none.
    public static func breaksText(_ count: Int) -> String? {
        count > 0 ? "\(counted(count, "break")) set by hand" : nil
    }

    /// `Verse 3`: a verse of the large slide for VoiceOver, by its number in the list's numbering.
    public func verseLabel(_ unit: VerseUnitID) -> String {
        "Verse \(unit.verse)"
    }

    /// `Start a new slide at verse 3`: a mark's name and help.
    public func markLabel(_ unit: VerseUnitID) -> String {
        "Start a new slide at verse \(unit.verse)"
    }

    /// The entry's whole set of decisions as one undo step. Internal: the screenshot walk and the
    /// tests set several at once.
    func setOverrides(_ overrides: [VerseUnitID: BreakDecision], for entry: ListEntry.ID) {
        change { workspace in
            guard let index = workspace.job.entries.firstIndex(where: { $0.id == entry }) else { return }
            workspace.job.entries[index].overrides = overrides
        }
    }

    /// The entry's decisions in play: on units its newest plan has. Ones its text no longer
    /// reaches are kept, but not counted. For its row.
    public func decisionCount(for entry: ListEntry.ID) -> Int {
        guard case .planned(let passage) = output?.results[entry],
              let overrides = workspace.job.entries.first(where: { $0.id == entry })?.overrides else { return 0 }
        return passage.units.count { overrides[$0.id] != nil }
    }

    /// The slide's verses with a decision of their own, in order: the pins of the large view, and
    /// their count on the thumbnail.
    public func pins(for slide: PreviewSlide.ID) -> [BreakPin] {
        guard let units = preview.slide(slide)?.slide.unitIDs,
              let overrides = workspace.job.entries.first(where: { $0.id == slide.entry })?.overrides else { return [] }
        let idle = idleDecisions[slide.entry] ?? []
        return units.compactMap { unit in
            guard let decision = overrides[unit] else { return nil }
            let changesNothing = idle.contains(unit)
            return BreakPin(unit: unit, decision: decision, changesNothing: changesNothing,
                            label: "Verse \(unit.verse): \(decision.words)" + (changesNothing ? ", changes nothing" : ""))
        }
    }

    /// The unit can join the slide before: it is the slide's first and the slide isn't its
    /// group's first, nor a later part of a verse cut into parts.
    public func canJoin(_ unit: VerseUnitID, on slide: PreviewSlide.ID) -> Bool {
        preview.slide(slide)?.joinUnit == unit
    }

    // MARK: - The slide shown large

    /// The places between the slide's verses, each with the verse a click there starts a new slide at.
    public func breakMarks(for slide: PreviewSlide.ID) -> [SlideVerses.BreakMark] {
        preview.verses(of: slide)?.marks ?? []
    }

    /// The line above the slide shown large when it holds a part of a verse: no break goes inside
    /// a verse. It says why the verse was cut, wherever the cut was made, whatever the entry's
    /// mode: to fill the slides (SPL-8) when a part is the head of a verse after other text on its
    /// slide, or the rest after such a head; by the box (SPL-5) otherwise, as a verse too long for
    /// an empty box is, in every mode. Nil when the slide holds no part.
    public var cutByBoxNote: String? {
        guard let large = preview.largeSlide, preview.verses(of: large.id)?.cutByBox == true,
              let slide = preview.slide(large.id) else { return nil }
        let parts = slide.slide.boxes.values.flatMap(\.text.segments).filter { $0.part != nil }
        let toFill = Set(parts.compactMap { part -> Int? in
            guard let unit = part.unitID, let index = part.part?.index, index <= 2,
                  headIsCutToFill(unit, in: large.id.entry) else { return nil }
            return unit.verse
        }).sorted()
        guard !toFill.isEmpty else { return "A long verse is cut into parts by the box, not by hand" }
        let verses = toFill.map(String.init)
        return toFill.count == 1 ? "Verse \(verses[0]) is cut to fill the slides"
                                 : "Verses \(verses.dropLast().joined(separator: ", ")) and \(verses[verses.count - 1]) are cut to fill the slides"
    }

    /// The verse's first part follows other text on its slide: it was cut there to fill the slide
    /// (SPL-8); on an empty slide the box cut it.
    private func headIsCutToFill(_ unit: VerseUnitID, in entry: ListEntry.ID) -> Bool {
        guard let group = preview.groups.first(where: { $0.id == entry }) else { return false }
        return group.slides.contains { slide in
            slide.slide.boxes.values.contains { box in
                box.text.segments.enumerated().contains { $0.offset > 0 && $0.element.unitID == unit && $0.element.part?.index == 1 }
            }
        }
    }

    /// The large view has the keys, with a verse under the cursor; no sheet is open, no row is
    /// edited and the builder is closed (its fields own the keys): its plain keys and the `Slide`
    /// menu's items act.
    public var canSetBreaks: Bool {
        !isShowingSheet && editingEntry == nil && preview.isFocused && preview.largeSlide != nil
            && preview.verseCursor != nil && builder == nil
    }

    /// `J` and `Join to Slide Before` are on: the cursor's verse is its slide's first, after the
    /// group's first slide.
    public var canJoin: Bool {
        guard canSetBreaks, let large = preview.largeSlide, let cursor = preview.verseCursor else { return false }
        return canJoin(cursor, on: large.id)
    }

    /// Whether the choice's menu item is on.
    public func canChoose(_ choice: BreakChoice) -> Bool {
        choice == .join ? canJoin : canSetBreaks
    }

    /// `B`: a new slide starts at the cursor's verse.
    public func breakHere() { choose(.newSlide) }
    /// `J`: the cursor's verse joins the slide before.
    public func joinPrevious() { choose(.join) }
    /// `A`: the cursor's verse gets a slide of its own.
    public func alone() { choose(.alone) }
    /// `⌫`: the cursor's verse goes back to the automatic rule.
    public func automatic() { choose(.automatic) }

    /// The choice for the verse under the cursor; nothing while it is off.
    public func choose(_ choice: BreakChoice) {
        guard canChoose(choice), let large = preview.largeSlide, let cursor = preview.verseCursor else { return }
        setDecision(choice.decision, unit: cursor, entry: large.id.entry)
    }

    /// A key in the preview: the large view's while it has the keys (`canSetBreaks`) and it is a
    /// plain key (no ⌘, ⌥ or ⌃; ⇧ is fine), and then every one of them is its own, `J` too when it
    /// is off. Returns false otherwise, so the key goes on (to a menu, or types in a field).
    public func handleSlideKey(_ key: SlideKey, modifiers: KeyModifiers = []) -> Bool {
        guard modifiers.isDisjoint(with: [.command, .option, .control]), canSetBreaks else { return false }
        switch key {
        case .up: preview.moveVerseCursor(by: -1)
        case .down: preview.moveVerseCursor(by: 1)
        case .newSlide: breakHere()
        case .join: joinPrevious()
        case .alone: alone()
        case .automatic: automatic()
        }
        return true
    }
}

extension BreakDecision {
    /// `new slide`, `joined to the slide before`, `alone`.
    var words: String {
        switch self {
        case .newSlide: "new slide"
        case .joinPrevious: "joined to the slide before"
        case .alone: "alone"
        }
    }
}
