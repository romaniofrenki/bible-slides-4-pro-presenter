import Foundation
import SlidesCore
import Testing

@Suite("SlotPreset")
struct SlotPresetTests {
    private let verse1 = Slot(role: .verse, language: .first)
    private let reference1 = Slot(role: .reference, language: .first)
    private let verse2 = Slot(role: .verse, language: .second)
    private let reference2 = Slot(role: .reference, language: .second)

    @Test func singlePresetResolvesByName() throws {
        let mapping = try SlotPreset.basicThemeSingle.resolve(in: basicTheme())

        #expect(mapping.layoutID == "L-REGULAR")
        #expect(mapping.boxIDs == [verse1: "B-VERSE", reference1: "B-REF"])
    }

    @Test func doublePresetResolvesAllFourSlots() throws {
        let mapping = try SlotPreset.basicThemeDouble.resolve(in: basicTheme())

        #expect(mapping.layoutID == "L-DOUBLE")
        #expect(mapping.boxIDs == [
            verse1: "B-VERSE-MAIN", reference1: "B-REF-MAIN",
            verse2: "B-VERSE-DE", reference2: "B-REF-DE",
        ])
    }

    @Test func idWinsOverName() throws {
        let theme = Theme(layouts: [
            layout("L1", "Same", boxes: [box("A", "text"), box("B", "text")]),
            layout("L2", "Same", boxes: [box("C", "text")]),
        ])
        let preset = SlotPreset(
            name: "p",
            layout: .init(name: "Same", id: "L1"),
            boxes: [verse1: .init(name: "text", id: "B")]
        )

        let mapping = try preset.resolve(in: theme)

        #expect(mapping == SlotMapping(layoutID: "L1", boxIDs: [verse1: "B"]))
    }

    @Test func staleIdFallsBackToName() throws {
        let theme = Theme(layouts: [layout("L1", "Main", boxes: [box("A", "text")])])
        let preset = SlotPreset(
            name: "p",
            layout: .init(name: "Main", id: "GONE-LAYOUT"),
            boxes: [verse1: .init(name: "text", id: "GONE-BOX")]
        )

        let mapping = try preset.resolve(in: theme)

        #expect(mapping == SlotMapping(layoutID: "L1", boxIDs: [verse1: "A"]))
    }

    @Test func missingLayoutNamesIt() {
        let theme = Theme(layouts: [layout("L1", "Other", boxes: [])])

        #expect(throws: SlotPresetError.layoutNotFound(name: "BibleVerses Regular")) {
            try SlotPreset.basicThemeSingle.resolve(in: theme)
        }
    }

    @Test func ambiguousLayoutNameWithoutIdNamesIt() {
        let theme = Theme(layouts: [
            layout("L1", "BibleVerses Regular", boxes: []),
            layout("L2", "BibleVerses Regular", boxes: []),
        ])

        #expect(throws: SlotPresetError.ambiguousLayout(name: "BibleVerses Regular")) {
            try SlotPreset.basicThemeSingle.resolve(in: theme)
        }
    }

    @Test func missingBoxNamesSlotAndLayout() {
        let theme = Theme(layouts: [
            layout("L1", "BibleVerses Regular", boxes: [box("A", "bibleVerse")]),
        ])

        #expect(throws: SlotPresetError.boxNotFound(
            slot: reference1, name: "Reference", layout: "BibleVerses Regular"
        )) {
            try SlotPreset.basicThemeSingle.resolve(in: theme)
        }
    }

    @Test func sameNameWithoutIdIsAmbiguous() {
        let theme = Theme(layouts: [
            layout("L1", "BibleVerses Regular", boxes: [
                box("A", "bibleVerse"), box("B", "bibleVerse"), box("C", "Reference"),
            ]),
        ])

        #expect(throws: SlotPresetError.ambiguousBox(
            slot: verse1, name: "bibleVerse", layout: "BibleVerses Regular"
        )) {
            try SlotPreset.basicThemeSingle.resolve(in: theme)
        }
    }

    @Test func missingBoxesReportVerseBeforeReference() {
        let theme = Theme(layouts: [layout("L1", "BibleVerses Regular", boxes: [box("A", "other")])])

        #expect(throws: SlotPresetError.boxNotFound(
            slot: verse1, name: "bibleVerse", layout: "BibleVerses Regular"
        )) {
            try SlotPreset.basicThemeSingle.resolve(in: theme)
        }
    }

    @Test func missingBoxesReportLanguageOneBeforeLanguageTwo() {
        let theme = Theme(layouts: [layout("L1", "BibleVerses Double Lang", boxes: [])])

        #expect(throws: SlotPresetError.boxNotFound(
            slot: verse1, name: "bibleVerse_main", layout: "BibleVerses Double Lang"
        )) {
            try SlotPreset.basicThemeDouble.resolve(in: theme)
        }
    }

    @Test func slotsSortLanguageFirstThenVerseBeforeReference() {
        #expect([reference2, verse2, reference1, verse1].sorted() == [verse1, reference1, verse2, reference2])
    }

    private static let singleJSON = #"{"boxes":[{"id":null,"language":1,"name":"bibleVerse","role":"verse"},{"id":null,"language":1,"name":"Reference","role":"reference"}],"layout":{"id":null,"name":"BibleVerses Regular"},"name":"BibleVerses Regular"}"#

    @Test func presetEncodesAsReadableJSON() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]

        let json = String(decoding: try encoder.encode(SlotPreset.basicThemeSingle), as: UTF8.self)

        #expect(json == Self.singleJSON)
    }

    @Test func presetDecodesFromReadableJSON() throws {
        let preset = try JSONDecoder().decode(SlotPreset.self, from: Data(Self.singleJSON.utf8))

        #expect(preset == .basicThemeSingle)
    }

    @Test func duplicateSlotIsADecodingError() {
        let json = #"{"name":"p","layout":{"name":"L","id":"X"},"boxes":[{"role":"verse","language":1,"name":"a","id":null},{"role":"verse","language":1,"name":"b","id":"B"}]}"#

        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(SlotPreset.self, from: Data(json.utf8))
        }
    }

    @Test(arguments: [SlotPreset.basicThemeSingle, SlotPreset.basicThemeDouble])
    func presetSurvivesJSONRoundTrip(preset: SlotPreset) throws {
        let data = try JSONEncoder().encode(preset)
        let decoded = try JSONDecoder().decode(SlotPreset.self, from: data)

        #expect(decoded == preset)
    }

    @Test func presetWithIdsSurvivesJSONRoundTrip() throws {
        let preset = SlotPreset(
            name: "saved",
            layout: .init(name: "Main", id: "L1"),
            boxes: [verse2: .init(name: "", id: "A"), reference1: .init(name: "Ref", id: nil)]
        )

        let data = try JSONEncoder().encode(preset)

        #expect(try JSONDecoder().decode(SlotPreset.self, from: data) == preset)
    }

    @Test func unnamedBoxesResolveById() throws {
        let theme = Theme(layouts: [
            layout("L1", "Old", boxes: [box("A", ""), box("B", "")]),
        ])
        let preset = SlotPreset(
            name: "old theme",
            layout: .init(name: "Old", id: nil),
            boxes: [verse1: .init(name: "", id: "B"), reference1: .init(name: "", id: "A")]
        )

        let mapping = try preset.resolve(in: theme)

        #expect(mapping.boxIDs == [verse1: "B", reference1: "A"])
    }

    @Test func layoutAndBoxLookUpById() {
        let theme = basicTheme()

        #expect(theme.layout(id: "L-DOUBLE")?.name == "BibleVerses Double Lang")
        #expect(theme.layout(id: "nope") == nil)
        #expect(theme.layout(id: "L-REGULAR")?.box(id: "B-REF")?.name == "Reference")
        #expect(theme.layout(id: "L-REGULAR")?.box(id: "B-VERSE-MAIN") == nil)
    }

    // MARK: - Building themes from plain values

    private func basicTheme() -> Theme {
        Theme(layouts: [
            layout("L-LYRICS", "Lyrics Regular", boxes: [box("B-LYRICS", "MainLang")]),
            layout("L-REGULAR", "BibleVerses Regular", boxes: [
                box("B-REF", "Reference"), box("B-VERSE", "bibleVerse"),
            ]),
            layout("L-DOUBLE", "BibleVerses Double Lang", boxes: [
                box("B-VERSE-MAIN", "bibleVerse_main"), box("B-REF-MAIN", "reference_main"),
                box("B-VERSE-DE", "bibleVerse_de"), box("B-REF-DE", "reference_de"),
            ]),
        ])
    }

    private func layout(_ id: String, _ name: String, boxes: [Box]) -> Layout {
        Layout(id: id, name: name, size: CGSize(width: 1920, height: 1080), boxes: boxes)
    }

    private func box(_ id: String, _ name: String) -> Box {
        Box(
            id: id,
            name: name,
            frame: CGRect(x: 0, y: 0, width: 100, height: 50),
            style: BoxStyle(fontName: "HelveticaNeue", fontSize: 90)
        )
    }
}
