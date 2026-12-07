import SlidesCore
import Testing

/// TH-3: what a mapping must have, and the notes on one that works.
@Suite("SlotPreset.check")
struct MappingCheckTests {
    private typealias T = MappingThemes
    private let verse1 = T.verse1, reference1 = T.reference1, verse2 = T.verse2, reference2 = T.reference2

    private func preset(_ layout: SlotPreset.Item, _ boxes: [Slot: SlotPreset.Item]) -> SlotPreset {
        SlotPreset(name: "p", layout: layout, boxes: boxes)
    }

    private func pair() -> Theme {
        Theme(layouts: [
            T.layout("L1", "Main", [T.box("V", "Body", y: 50, height: 700), T.box("R", "Cite", y: 800, height: 150)]),
            T.layout("L2", "Other", [T.box("X", "Elsewhere", y: 50, height: 700)]),
        ])
    }

    // MARK: - Clean

    @Test func theBuiltInPresetsCheckClean() {
        #expect(SlotPreset.basicThemeSingle.check(in: T.basic(), languages: 1) == MappingCheck(problems: [], notes: []))
        #expect(SlotPreset.basicThemeDouble.check(in: T.basic(), languages: 2) == MappingCheck(problems: [], notes: []))
        #expect(SlotPreset.basicThemeSingle.check(in: T.basic(), languages: 1).isUsable)
    }

    @Test func aCleanMappingResolves() throws {
        let saved = preset(.init(name: "Main", id: "L1"), [verse1: .init(name: "Body", id: "V"), reference1: .init(name: "Cite", id: "R")])

        #expect(saved.check(in: pair(), languages: 1).isUsable)
        #expect(try saved.resolve(in: pair()).boxIDs == [verse1: "V", reference1: "R"])
    }

    @Test func onlyTheLanguagesAskedForAreChecked() {
        #expect(SlotPreset.basicThemeDouble.check(in: T.basic(), languages: 1).isUsable)
    }

    // MARK: - Problems

    @Test func aMissingSlotIsNamed() throws {
        let check = preset(.init(name: "Main", id: "L1"), [verse1: .init(name: "Body", id: "V")]).check(in: pair(), languages: 1)

        #expect(check.problems == [.missing(reference1)])
        #expect(!check.isUsable)
        let problem = try #require(check.problems.first)
        #expect(problem.sentence(themeFile: "Theme") == "the mapping has no box for the reference of language 1")
    }

    @Test func aOneLanguageMappingLacksBothSlotsOfLanguageTwo() {
        let check = SlotPreset.basicThemeSingle.check(in: T.basic(), languages: 2)

        #expect(check.problems == [.missing(verse2), .missing(reference2)])
    }

    @Test func oneBoxForTwoSlotsNamesTheBoxAndTheSlots() throws {
        let check = preset(.init(name: "Main", id: "L1"), [
            verse1: .init(name: "Body", id: "V"), reference1: .init(name: "Body", id: "V"),
        ]).check(in: pair(), languages: 1)

        #expect(check.problems == [.usedTwice(box: "Body", [verse1, reference1])])
        let problem = try #require(check.problems.first)
        #expect(problem.sentence(themeFile: "Theme")
            == "the box \"Body\" is used more than once: for the verse of language 1 and the reference of language 1")
    }

    @Test func aBoxOfAnotherLayoutIsNamedBySlot() throws {
        let check = preset(.init(name: "Main", id: "L1"), [
            verse1: .init(name: "Body", id: "V"), reference1: .init(name: "Elsewhere", id: "X"),
        ]).check(in: pair(), languages: 1)

        #expect(check.problems == [.otherLayout(reference1)])
        let problem = try #require(check.problems.first)
        #expect(problem.sentence(themeFile: "Theme")
            == "the box for the reference of language 1 is in another layout: a mapping's boxes must all be in one layout")
    }

    @Test func aBoxOfAnotherLayoutIsCaughtEvenWhenItsNameIsInTheMappingsLayout() {
        let theme = Theme(layouts: [
            T.layout("L1", "Regular", [T.box("V1", "Verse", y: 50, height: 700), T.box("R1", "Reference", y: 800, height: 150)]),
            T.layout("L2", "Wide", [T.box("V2", "Verse", y: 50, height: 700), T.box("R2", "Reference", y: 800, height: 150)]),
        ])
        let mixed = preset(.init(name: "Regular", id: "L1"), [
            verse1: .init(name: "Verse", id: "V1"), reference1: .init(name: "Reference", id: "R2"),
        ])

        #expect(mixed.check(in: theme, languages: 1).problems == [.otherLayout(reference1)])
    }

    @Test func anUnnamedBoxOfAnotherLayoutIsCaughtToo() {
        let theme = Theme(layouts: [
            T.layout("L1", "Old", [T.box("A", "", y: 50, height: 700)]),
            T.layout("L2", "Older", [T.box("B", "", y: 800, height: 150)]),
        ])
        let mixed = preset(.init(name: "Old", id: "L1"), [verse1: .init(name: "", id: "B"), reference1: .init(name: "", id: "A")])

        #expect(mixed.check(in: theme, languages: 1).problems == [.otherLayout(verse1)])
    }

    @Test func aStaleUUIDStillFallsBackToTheName() {
        let stale = preset(.init(name: "Main", id: "L1"), [
            verse1: .init(name: "Body", id: "GONE"), reference1: .init(name: "Cite", id: "R"),
        ])

        #expect(stale.check(in: pair(), languages: 1).isUsable)
    }

    @Test func aLayoutTheThemeLacksIsTheResolvingError() throws {
        let check = preset(.init(name: "Gone", id: "L9"), [verse1: .init(name: "Body"), reference1: .init(name: "Cite")])
            .check(in: pair(), languages: 1)

        #expect(check.problems == [.unresolved(.layoutNotFound(name: "Gone"))])
        let problem = try #require(check.problems.first)
        #expect(problem.sentence(themeFile: "Theme") == "the theme file \"Theme\" can't be used: it has no layout named \"Gone\"")
    }

    @Test func aMissingLayoutStillReportsMissingSlots() {
        let check = preset(.init(name: "Gone"), [verse1: .init(name: "Body")]).check(in: pair(), languages: 1)

        #expect(check.problems == [.unresolved(.layoutNotFound(name: "Gone")), .missing(reference1)])
    }

    @Test func aBoxTheLayoutLacksIsTheResolvingError() {
        let check = preset(.init(name: "Main"), [verse1: .init(name: "Body"), reference1: .init(name: "Gone")])
            .check(in: pair(), languages: 1)

        #expect(check.problems == [.unresolved(.boxNotFound(slot: reference1, name: "Gone", layout: "Main"))])
    }

    @Test func problemsComeInSlotOrder() {
        let theme = Theme(layouts: [
            T.layout("L1", "Main", [T.box("V", "Body", y: 50, height: 400), T.box("W", "Second", y: 500, height: 400)]),
            T.layout("L2", "Other", [T.box("X", "Elsewhere", y: 50, height: 700)]),
        ])
        let check = preset(.init(name: "Main", id: "L1"), [
            verse1: .init(name: "Body", id: "V"),
            reference1: .init(name: "Elsewhere", id: "X"),
            verse2: .init(name: "Body", id: "V"),
        ]).check(in: theme, languages: 2)

        #expect(check.problems == [.otherLayout(reference1), .missing(reference2), .usedTwice(box: "Body", [verse1, verse2])])
    }

    // MARK: - Unnamed and same-named boxes

    @Test func unnamedBoxesAreToldApartByUUID() {
        let theme = Theme(layouts: [T.layout("L", "Old", [T.box("A", "", y: 50, height: 700), T.box("B", "", y: 800, height: 150)])])
        let distinct = preset(.init(name: "Old", id: "L"), [verse1: .init(name: "", id: "A"), reference1: .init(name: "", id: "B")])
        let twice = preset(.init(name: "Old", id: "L"), [verse1: .init(name: "", id: "B"), reference1: .init(name: "", id: "B")])

        #expect(distinct.check(in: theme, languages: 1).isUsable)
        #expect(twice.check(in: theme, languages: 1).problems == [.usedTwice(box: "Text box 2", [verse1, reference1])])
    }

    @Test func sameNamedBoxesAreToldApartByUUID() {
        let theme = Theme(layouts: [T.layout("L", "Copied", [T.box("A", "Text", y: 50, height: 700), T.box("B", "Text", y: 800, height: 150)])])
        let distinct = preset(.init(name: "Copied", id: "L"), [verse1: .init(name: "Text", id: "A"), reference1: .init(name: "Text", id: "B")])
        let twice = preset(.init(name: "Copied", id: "L"), [verse1: .init(name: "Text", id: "A"), reference1: .init(name: "Text", id: "A")])

        #expect(distinct.check(in: theme, languages: 1).isUsable)
        #expect(twice.check(in: theme, languages: 1).problems == [.usedTwice(box: "Text box 1", [verse1, reference1])])
    }

    // MARK: - Notes

    @Test func aVerseBoxThatIsNotTopAlignedIsANote() throws {
        let theme = Theme(layouts: [T.layout("L", "Centred", [
            T.box("V", "Body", y: 50, height: 700, vertical: .middle), T.box("R", "Cite", y: 800, height: 150, vertical: .bottom),
        ])])
        let check = preset(.init(name: "Centred", id: "L"), [verse1: .init(name: "Body", id: "V"), reference1: .init(name: "Cite", id: "R")])
            .check(in: theme, languages: 1)

        #expect(check.problems.isEmpty)
        #expect(check.isUsable)
        #expect(check.notes == [.notTopAligned(verse1)])
        let note = try #require(check.notes.first)
        #expect(note.sentence == "the verse box of language 1 isn't top-aligned, so the reference box won't follow the text")
    }

    @Test func aShrinkingVerseBoxIsANote() throws {
        let theme = Theme(layouts: [T.layout("L", "Shrinks", [
            T.box("V", "Body", y: 50, height: 700, shrinks: true), T.box("R", "Cite", y: 800, height: 150, shrinks: true),
        ])])
        let check = preset(.init(name: "Shrinks", id: "L"), [verse1: .init(name: "Body", id: "V"), reference1: .init(name: "Cite", id: "R")])
            .check(in: theme, languages: 1)

        #expect(check.isUsable)
        #expect(check.notes == [.shrinksText(verse1)])
        let note = try #require(check.notes.first)
        #expect(note.sentence == "the verse box of language 1 shrinks its text, so the reference box won't follow the text")
    }

    @Test func notesComeInSlotOrderBothForOneBox() {
        let theme = Theme(layouts: [T.layout("L", "Both", [
            T.box("V1", "a", y: 0, height: 400, vertical: .bottom, shrinks: true), T.box("R1", "b", y: 420, height: 60),
            T.box("V2", "c", y: 500, height: 400, shrinks: true), T.box("R2", "d", y: 920, height: 60),
        ])])
        let check = preset(.init(name: "Both", id: "L"), [
            verse1: .init(name: "a", id: "V1"), reference1: .init(name: "b", id: "R1"),
            verse2: .init(name: "c", id: "V2"), reference2: .init(name: "d", id: "R2"),
        ]).check(in: theme, languages: 2)

        #expect(check.notes == [.notTopAligned(verse1), .shrinksText(verse1), .shrinksText(verse2)])
    }
}
