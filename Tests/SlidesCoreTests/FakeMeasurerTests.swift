import CoreGraphics
import SlidesCore
import TestSupport
import Testing

@Suite("Fake measurer")
struct FakeMeasurerTests {
    typealias Segment = BoxText.Segment

    private func box(named name: String = "verse") -> Box {
        Box(
            id: "box", name: name, frame: CGRect(x: 0, y: 0, width: 100, height: 100),
            style: BoxStyle(fontName: "NoFontNeeded", fontSize: 10)
        )
    }

    @Test func emptyTextFitsWithNoLines() throws {
        let fit = try FakeMeasurer(charactersPerLine: 10, linesPerBox: 2).measure(.empty, in: box())

        #expect(fit == Fit(height: 0, lines: 0, fits: true, tight: false))
    }

    @Test func countsLinesByCharacters() throws {
        let measurer = FakeMeasurer(charactersPerLine: 10, linesPerBox: 2)

        // 10 characters: one line; 11: two; 21: three, which is more than the box holds.
        #expect(try measurer.measure(BoxText(plain: "abcdefghij"), in: box()) == Fit(height: 1, lines: 1, fits: true, tight: false))
        #expect(try measurer.measure(BoxText(plain: "abcdefghijk"), in: box()).lines == 2)
        let three = try measurer.measure(BoxText(plain: String(repeating: "a", count: 21)), in: box())
        #expect(three == Fit(height: 3, lines: 3, fits: false, tight: false))
    }

    @Test func numbersCountAsCharacters() throws {
        let measurer = FakeMeasurer(charactersPerLine: 10, linesPerBox: 5)
        // "12" + "abcd" + " " + "3" + "efgh" = 2 + 4 + 1 + 1 + 4 = 12 characters: two lines.
        let text = BoxText([Segment(text: "abcd", verseNumber: 12), Segment(text: "efgh", verseNumber: 3)])

        #expect(try measurer.measure(text, in: box()).lines == 2)
        // Without the numbers: 4 + 1 + 4 = 9 characters, one line.
        #expect(try measurer.measure(BoxText([Segment(text: "abcd"), Segment(text: "efgh")]), in: box()).lines == 1)
    }

    @Test func limitsBelowOneCountAsOne() throws {
        let measurer = FakeMeasurer(
            charactersPerLine: 0, linesPerBox: -1, perBoxName: ["reference": (charactersPerLine: -5, linesPerBox: 0)]
        )

        #expect(try measurer.measure(BoxText(plain: "a"), in: box()) == Fit(height: 1, lines: 1, fits: true, tight: false))
        #expect(try measurer.measure(BoxText(plain: "abc"), in: box()) == Fit(height: 3, lines: 3, fits: false, tight: false))
        #expect(try measurer.measure(BoxText(plain: "ab"), in: box(named: "reference")).lines == 2)
    }

    @Test func perBoxLimitsWin() throws {
        let measurer = FakeMeasurer(
            charactersPerLine: 10, linesPerBox: 1, perBoxName: ["reference": (charactersPerLine: 5, linesPerBox: 3)]
        )
        let text = BoxText(plain: "abcdefghijkl")

        #expect(try measurer.measure(text, in: box(named: "verse")) == Fit(height: 2, lines: 2, fits: false, tight: false))
        #expect(try measurer.measure(text, in: box(named: "reference")) == Fit(height: 3, lines: 3, fits: true, tight: false))
    }
}
