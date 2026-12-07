import CoreGraphics
import SlidesCore
import Testing

/// TH-3: a layout's text boxes as the theme sheet lists them for choosing.
@Suite("Layout.textBoxes")
struct ThemeBoxesTests {
    private typealias T = MappingThemes

    @Test func namedBoxesKeepTheirNamesInTheLayoutsOrder() {
        let layout = T.basic().layouts[1]

        #expect(layout.textBoxes.map(\.displayName) == ["Reference", "bibleVerse"])
        #expect(layout.textBoxes.map(\.box) == layout.boxes)
    }

    @Test func eachEntryCarriesTheBoxWithItsFontSizeAndFrame() throws {
        let entry = try #require(T.basic().layouts[1].textBoxes.last)

        #expect(entry.box.id == "B-VERSE")
        #expect(entry.box.style.fontSize == 80)
        #expect(entry.box.frame == CGRect(x: 40, y: 54.8, width: 1840, height: 676.33))
        #expect(entry.id == "B-VERSE")
    }

    @Test func unnamedBoxesAreNumberedAmongTheLayoutsTextBoxes() {
        let layout = T.layout("L", "Old", [
            T.box("A", "Title", y: 0, height: 100),
            T.box("B", "", y: 100, height: 600),
            T.box("C", "", y: 800, height: 100),
        ])

        #expect(layout.textBoxes.map(\.displayName) == ["Title", "Text box 2", "Text box 3"])
    }

    @Test func boxesSharingANameAreNumberedToo() {
        let layout = T.layout("L", "Copied", [
            T.box("A", "Body", y: 0, height: 500),
            T.box("B", "Caption", y: 500, height: 100),
            T.box("C", "Body", y: 600, height: 400),
        ])

        #expect(layout.textBoxes.map(\.displayName) == ["Text box 1", "Caption", "Text box 3"])
        #expect(layout.textBoxes.map(\.box.id) == ["A", "B", "C"])
    }

    @Test func aLayoutWithoutBoxesListsNone() {
        #expect(T.layout("L", "Empty", []).textBoxes.isEmpty)
    }
}
