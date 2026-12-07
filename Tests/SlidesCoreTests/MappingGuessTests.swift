import SlidesCore
import Testing

/// TH-3: the first guess of a mapping, by names, else by shape.
@Suite("Theme.guessedMapping")
struct MappingGuessTests {
    private typealias T = MappingThemes
    private let verse1 = T.verse1, reference1 = T.reference1, verse2 = T.verse2, reference2 = T.reference2

    // MARK: - By names

    @Test func basicThemeNamesGiveTheSingleBuiltInPresetWithUUIDs() throws {
        let guess = try #require(T.basic().guessedMapping(languages: 1))

        #expect(T.withoutIDs(guess.preset) == .basicThemeSingle)
        #expect(guess.preset.layout.id == "L-REGULAR")
        #expect(guess.preset.boxes.mapValues(\.id) == [verse1: "B-VERSE", reference1: "B-REF"])
        #expect(guess.isComplete)
        #expect(guess.missing.isEmpty)
    }

    @Test func basicThemeNamesGiveTheDoubleBuiltInPresetWithUUIDs() throws {
        let guess = try #require(T.basic().guessedMapping(languages: 2))

        #expect(T.withoutIDs(guess.preset) == .basicThemeDouble)
        #expect(guess.preset.layout.id == "L-DOUBLE")
        #expect(guess.preset.boxes.mapValues(\.id) == [
            verse1: "B-VERSE-MAIN", reference1: "B-REF-MAIN", verse2: "B-VERSE-DE", reference2: "B-REF-DE",
        ])
        #expect(guess.isComplete)
    }

    @Test func namesWinOverAnEarlierLayoutWithEnoughBoxes() throws {
        var theme = T.basic()
        theme.layouts.insert(T.layout("L-FIRST", "Two boxes", [
            T.box("X1", "Top", y: 0, height: 700), T.box("X2", "Bottom", y: 800, height: 200),
        ]), at: 0)

        let guess = try #require(theme.guessedMapping(languages: 1))

        #expect(guess.preset.layout.id == "L-REGULAR")
    }

    @Test func partlyMatchingNamesFallBackToShape() throws {
        let theme = Theme(layouts: [T.layout("L", "Half", [
            T.box("V", "bibleVerse", y: 0, height: 700), T.box("R", "Source", y: 800, height: 200),
        ])])

        let guess = try #require(theme.guessedMapping(languages: 1))

        #expect(guess.preset.boxes.mapValues(\.id) == [verse1: "V", reference1: "R"])
        #expect(guess.preset.boxes[reference1]?.name == "Source")
    }

    // MARK: - Choosing the layout

    @Test func theFirstLayoutWithEnoughTextBoxesIsTaken() throws {
        let theme = Theme(layouts: [
            T.layout("L0", "Blank", []),
            T.layout("L1", "One box", [T.box("A", "Text", y: 0, height: 1000)]),
            T.layout("L2", "Two boxes", [T.box("B", "Body", y: 0, height: 700), T.box("C", "Cite", y: 800, height: 100)]),
            T.layout("L3", "Also two", [T.box("D", "Body", y: 0, height: 700), T.box("E", "Cite", y: 800, height: 100)]),
        ])

        let guess = try #require(theme.guessedMapping(languages: 1))

        #expect(guess.preset.name == "Two boxes")
        #expect(guess.preset.layout == SlotPreset.Item(name: "Two boxes", id: "L2"))
    }

    @Test func withoutEnoughBoxesAnywhereTheLayoutWithTheMostIsTaken() throws {
        let theme = Theme(layouts: [
            T.layout("L1", "One box", [T.box("A", "Text", y: 0, height: 1000)]),
            T.layout("L2", "Three", [
                T.box("B", "a", y: 0, height: 300), T.box("C", "b", y: 400, height: 300), T.box("D", "c", y: 800, height: 100),
            ]),
            T.layout("L3", "Also three", [
                T.box("E", "a", y: 0, height: 300), T.box("F", "b", y: 400, height: 300), T.box("G", "c", y: 800, height: 100),
            ]),
        ])

        let guess = try #require(theme.guessedMapping(languages: 2))

        #expect(guess.preset.layout.id == "L2")
        #expect(!guess.isComplete)
    }

    @Test func noTextBoxAnywhereGivesNoGuess() {
        #expect(Theme(layouts: [T.layout("L", "Blank", [])]).guessedMapping(languages: 1) == nil)
        #expect(Theme(layouts: []).guessedMapping(languages: 2) == nil)
    }

    // MARK: - By shape: 1, 2, 3 and 5 text boxes

    @Test func oneTextBoxIsTheVerseBoxAndTheGuessIsIncomplete() throws {
        let theme = Theme(layouts: [T.layout("L", "Single", [T.box("A", "Text", y: 40, height: 1000)])])

        let guess = try #require(theme.guessedMapping(languages: 1))

        #expect(guess.preset.boxes == [verse1: .init(name: "Text", id: "A")])
        #expect(guess.missing == [reference1])
        #expect(!guess.isComplete)
    }

    @Test func twoTextBoxesAreTheVerseAndTheReferenceBelowIt() throws {
        let theme = Theme(layouts: [T.layout("L", "Pair", [
            T.box("R", "Small", y: 800, height: 150),
            T.box("V", "Large", y: 50, height: 700),
        ])])

        let guess = try #require(theme.guessedMapping(languages: 1))

        #expect(guess.preset.boxes == [verse1: .init(name: "Large", id: "V"), reference1: .init(name: "Small", id: "R")])
        #expect(guess.isComplete)
    }

    @Test func aBoxAboveTheVerseBoxIsNoReference() throws {
        let theme = Theme(layouts: [T.layout("L", "Heading", [
            T.box("H", "Heading", y: 20, height: 150),
            T.box("V", "Body", y: 200, height: 800),
        ])])

        let guess = try #require(theme.guessedMapping(languages: 1))

        #expect(guess.preset.boxes.mapValues(\.id) == [verse1: "V"])
        #expect(guess.missing == [reference1])
    }

    @Test func threeTextBoxesForTwoLanguagesGiveTheReferenceToTheNearerVerseBox() throws {
        let theme = Theme(layouts: [T.layout("L", "Three", [
            T.box("R", "c", y: 950, height: 100),
            T.box("V2", "b", y: 500, height: 400),
            T.box("V1", "a", y: 50, height: 400),
        ])])

        let guess = try #require(theme.guessedMapping(languages: 2))

        #expect(guess.preset.boxes.mapValues(\.id) == [verse1: "V1", verse2: "V2", reference2: "R"])
        #expect(guess.missing == [reference1])
        #expect(!guess.isComplete)
    }

    @Test func threeTextBoxesWithTheReferenceBetweenGiveItToLanguageOne() throws {
        let theme = Theme(layouts: [T.layout("L", "Three", [
            T.box("V1", "a", y: 50, height: 400),
            T.box("R", "c", y: 460, height: 60),
            T.box("V2", "b", y: 600, height: 400),
        ])])

        let guess = try #require(theme.guessedMapping(languages: 2))

        #expect(guess.preset.boxes.mapValues(\.id) == [verse1: "V1", reference1: "R", verse2: "V2"])
        #expect(guess.missing == [reference2])
    }

    @Test func fiveTextBoxesForTwoLanguagesLeaveTheTitleOut() throws {
        let theme = Theme(layouts: [T.layout("L", "Five", [
            T.box("R2", "e", y: 1000, height: 60),
            T.box("V1", "b", y: 100, height: 380),
            T.box("T", "a", y: 10, height: 80),
            T.box("V2", "d", y: 560, height: 380),
            T.box("R1", "c", y: 485, height: 60),
        ])])

        let guess = try #require(theme.guessedMapping(languages: 2))

        #expect(guess.preset.boxes.mapValues(\.id) == [verse1: "V1", reference1: "R1", verse2: "V2", reference2: "R2"])
        #expect(guess.isComplete)
    }

    @Test func fiveTextBoxesForOneLanguageTakeTheLargestAndTheNearestBelow() throws {
        let theme = Theme(layouts: [T.layout("L", "Five", [
            T.box("A", "a", y: 10, height: 80),
            T.box("B", "b", y: 100, height: 600),
            T.box("C", "c", y: 900, height: 60),
            T.box("D", "d", y: 720, height: 60),
            T.box("E", "e", y: 990, height: 60),
        ])])

        let guess = try #require(theme.guessedMapping(languages: 1))

        #expect(guess.preset.boxes.mapValues(\.id) == [verse1: "B", reference1: "D"])
    }

    // MARK: - Ties

    @Test func equalAreasAreOrderedByTop() throws {
        let theme = Theme(layouts: [T.layout("L", "Equal", [
            T.box("LOW", "low", y: 560, height: 400),
            T.box("HIGH", "high", y: 100, height: 400),
        ])])

        let guess = try #require(theme.guessedMapping(languages: 1))

        #expect(guess.preset.boxes.mapValues(\.id) == [verse1: "HIGH", reference1: "LOW"])
    }

    @Test func equalAreasAtTheSameTopAreOrderedByLeft() throws {
        let theme = Theme(layouts: [T.layout("L", "Side by side", [
            T.box("RIGHT", "right", x: 1000, y: 100, width: 800, height: 800),
            T.box("LEFT", "left", x: 40, y: 100, width: 800, height: 800),
        ])])

        let guess = try #require(theme.guessedMapping(languages: 1))

        #expect(guess.preset.boxes.mapValues(\.id) == [verse1: "LEFT"])
        #expect(guess.missing == [reference1])
    }

    @Test func aReferenceBoxExactlyAtTheVerseBoxsMiddleCountsAsBelow() throws {
        let theme = Theme(layouts: [T.layout("L", "Middle", [
            T.box("V", "v", y: 100, height: 800),
            T.box("R", "r", x: 1000, y: 500, width: 800, height: 100),
        ])])

        let guess = try #require(theme.guessedMapping(languages: 1))

        #expect(guess.preset.boxes.mapValues(\.id) == [verse1: "V", reference1: "R"])
    }

    @Test func aReferenceBoxJustAboveTheMiddleIsNotTaken() throws {
        let theme = Theme(layouts: [T.layout("L", "Middle", [
            T.box("V", "v", y: 100, height: 800),
            T.box("R", "r", x: 1000, y: 499.5, width: 800, height: 100),
        ])])

        let guess = try #require(theme.guessedMapping(languages: 1))

        #expect(guess.preset.boxes.mapValues(\.id) == [verse1: "V"])
    }

    // MARK: - Unnamed and same-named boxes (told apart by UUID)

    @Test func unnamedBoxesAreGuessedByUUID() throws {
        let theme = Theme(layouts: [T.layout("L", "Old", [
            T.box("A", "", y: 800, height: 150),
            T.box("B", "", y: 50, height: 700),
        ])])

        let guess = try #require(theme.guessedMapping(languages: 1))

        #expect(guess.preset.boxes == [verse1: .init(name: "", id: "B"), reference1: .init(name: "", id: "A")])
        #expect(try guess.preset.resolve(in: theme).boxIDs == [verse1: "B", reference1: "A"])
    }

    @Test func sameNamedBoxesAreGuessedByUUID() throws {
        let theme = Theme(layouts: [T.layout("L", "Copied", [
            T.box("A", "Text", y: 800, height: 150),
            T.box("B", "Text", y: 50, height: 700),
        ])])

        let guess = try #require(theme.guessedMapping(languages: 1))

        #expect(try guess.preset.resolve(in: theme).boxIDs == [verse1: "B", reference1: "A"])
    }

    // MARK: - One layout

    @Test func aLayoutGuessesItsOwnBoxes() {
        let layout = T.basic().layouts[2]

        let guess = layout.guessedMapping(languages: 1)

        #expect(guess.preset.layout.id == "L-DOUBLE")
        #expect(guess.preset.boxes.mapValues(\.id) == [verse1: "B-VERSE-MAIN", reference1: "B-REF-MAIN"])
    }

    // MARK: - Nearest in both directions

    @Test func sideBySideVerseBoxesTakeTheReferenceBoxUnderEach() throws {
        // Measured only downwards, the right reference box (higher by 10) is nearer to both verse
        // boxes, and language 1 would take it.
        let theme = Theme(layouts: [T.layout("L", "Side by side", [
            T.box("V1", "a", x: 40, y: 50, width: 900, height: 800),
            T.box("V2", "b", x: 980, y: 50, width: 900, height: 800),
            T.box("R1", "c", x: 40, y: 880, width: 900, height: 100),
            T.box("R2", "d", x: 980, y: 870, width: 900, height: 100),
        ])])

        let guess = try #require(theme.guessedMapping(languages: 2))

        #expect(guess.preset.boxes.mapValues(\.id) == [verse1: "V1", reference1: "R1", verse2: "V2", reference2: "R2"])
    }

    // MARK: - Boxes without area

    @Test func aBoxWithoutAreaIsNeverTheReferenceBox() throws {
        let theme = Theme(layouts: [T.layout("L", "Line", [
            T.box("V", "v", y: 50, height: 700),
            T.box("LINE", "line", y: 760, height: 0),
            T.box("R", "r", y: 850, height: 100),
        ])])

        let guess = try #require(theme.guessedMapping(languages: 1))

        #expect(guess.preset.boxes.mapValues(\.id) == [verse1: "V", reference1: "R"])
    }

    @Test func aBoxWithoutAreaIsNeverTheVerseBox() throws {
        let theme = Theme(layouts: [
            T.layout("L1", "Lines", [T.box("A", "a", y: 50, width: 0, height: 700), T.box("B", "b", y: 800, height: 0)]),
            T.layout("L2", "One box", [T.box("C", "c", y: 50, height: 700)]),
        ])

        let guess = try #require(theme.guessedMapping(languages: 1))

        #expect(guess.preset.layout.id == "L2")
        #expect(guess.preset.boxes.mapValues(\.id) == [verse1: "C"])
    }

    @Test func onlyBoxesWithoutAreaGiveNoGuess() {
        let theme = Theme(layouts: [T.layout("L", "Lines", [T.box("A", "a", y: 50, height: 0)])])

        #expect(theme.guessedMapping(languages: 1) == nil)
    }
}
