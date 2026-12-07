import Foundation
import ProPresenterFixtures
import ProPresenterFormat
import SlidesCore
import Testing

/// TH-3 on themes read from files: the listing, the first guess and the check, pinned for the
/// `Basic theme` look-alike and for the second fixture theme.
@Suite("Guessed mappings of the fixture themes")
struct FixtureMappingTests {
    private let verse1 = Slot(role: .verse, language: .first)
    private let reference1 = Slot(role: .reference, language: .first)
    private let verse2 = Slot(role: .verse, language: .second)
    private let reference2 = Slot(role: .reference, language: .second)

    private typealias Basic = BasicThemeFixture
    private typealias Second = SecondThemeFixture

    private func basic() throws -> Theme { try ProThemeFile(data: Basic.data()).theme }
    private func second() throws -> Theme { try ProThemeFile(data: Second.data()).theme }

    private func withoutIDs(_ preset: SlotPreset) -> SlotPreset {
        SlotPreset(name: preset.name, layout: .init(name: preset.layout.name), boxes: preset.boxes.mapValues { .init(name: $0.name) })
    }

    // MARK: - Basic theme

    @Test func basicThemeGuessesAreTheBuiltInPresetsWithUUIDs() throws {
        let single = try #require(try basic().guessedMapping(languages: 1))
        let double = try #require(try basic().guessedMapping(languages: 2))

        #expect(withoutIDs(single.preset) == .basicThemeSingle)
        #expect(single.preset.layout.id == Basic.regularLayoutID)
        #expect(single.preset.boxes.mapValues(\.id) == [verse1: Basic.regularVerseID, reference1: Basic.regularReferenceID])
        #expect(withoutIDs(double.preset) == .basicThemeDouble)
        #expect(double.preset.boxes.mapValues(\.id) == [
            verse1: Basic.doubleVerseMainID, reference1: Basic.doubleReferenceMainID,
            verse2: Basic.doubleVerseSecondID, reference2: Basic.doubleReferenceSecondID,
        ])
        #expect(single.isComplete && double.isComplete)
    }

    @Test func theBuiltInPresetsCheckCleanAgainstBasicTheme() throws {
        #expect(SlotPreset.basicThemeSingle.check(in: try basic(), languages: 1) == MappingCheck(problems: [], notes: []))
        #expect(SlotPreset.basicThemeDouble.check(in: try basic(), languages: 2) == MappingCheck(problems: [], notes: []))
    }

    // MARK: - The second fixture theme

    @Test func secondThemeListsItsThreeLayoutsAndTheirBoxes() throws {
        let theme = try second()

        #expect(theme.layouts.map(\.name) == ["Announcement", "Scripture", "Scripture Two"])
        #expect(theme.layouts.map { $0.textBoxes.map(\.displayName) } == [
            ["Text box 1"],
            ["Heading", "Passage", "Source"],
            ["Lower source", "Upper text", "Upper source", "Lower text"],
        ])
        let passage = try #require(theme.layout(id: Second.scriptureLayoutID)?.textBoxes[1])
        #expect(passage.box.style.fontSize == 80)
        #expect(passage.box.frame == CGRect(x: 60, y: 180, width: 1800, height: 640))
    }

    @Test func secondThemeGuessForOneLanguageIsScripture() throws {
        let guess = try #require(try second().guessedMapping(languages: 1))

        #expect(guess.preset.layout == SlotPreset.Item(name: "Scripture", id: Second.scriptureLayoutID))
        #expect(guess.preset.boxes == [
            verse1: .init(name: "Passage", id: Second.passageID),
            reference1: .init(name: "Source", id: Second.sourceID),
        ])
        #expect(guess.isComplete)
        #expect(guess.preset.check(in: try second(), languages: 1).isUsable)
    }

    @Test func secondThemeGuessForTwoLanguagesIsScriptureTwo() throws {
        let guess = try #require(try second().guessedMapping(languages: 2))

        #expect(guess.preset.layout.id == Second.scriptureTwoLayoutID)
        #expect(guess.preset.boxes.mapValues(\.id) == [
            verse1: Second.upperTextID, reference1: Second.upperSourceID,
            verse2: Second.lowerTextID, reference2: Second.lowerSourceID,
        ])
        #expect(guess.preset.check(in: try second(), languages: 2) == MappingCheck(problems: [], notes: []))
    }

    @Test func secondThemeAnnouncementGuessesOnlyAVerseBox() throws {
        let announcement = try #require(try second().layout(id: Second.announcementLayoutID))

        let guess = announcement.guessedMapping(languages: 1)

        #expect(guess.preset.boxes == [verse1: .init(name: "", id: Second.announcementTextID)])
        #expect(guess.missing == [reference1])
        #expect(guess.preset.check(in: try second(), languages: 1).problems == [.missing(reference1)])
        #expect(guess.preset.check(in: try second(), languages: 1).notes == [.notTopAligned(verse1)])
    }

    @Test func theBuiltInPresetsDontFitTheSecondTheme() throws {
        #expect(SlotPreset.basicThemeSingle.check(in: try second(), languages: 1).problems
            == [.unresolved(.layoutNotFound(name: "BibleVerses Regular"))])
    }
}
