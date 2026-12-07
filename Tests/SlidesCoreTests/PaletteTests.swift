import SlidesCore
import Testing

private func gray(_ level: Double) -> RGBAColor {
    RGBAColor(red: level, green: level, blue: level, alpha: 1)
}

struct PaletteTests {
    @Test func paletteCycles() {
        let palette = Palette(colors: [gray(0), gray(0.5), gray(1)])
        #expect((0..<7).map { palette.color(at: $0) } == [gray(0), gray(0.5), gray(1), gray(0), gray(0.5), gray(1), gray(0)])
    }

    @Test func emptyPaletteGivesNoColor() {
        #expect(Palette(colors: []).color(at: 0) == nil)
        #expect(Palette(colors: []).color(at: 5) == nil)
    }

    @Test func standardPaletteHasEightDistinctColors() {
        let colors = Palette.standard.colors
        #expect(colors.count == 8)
        for (index, color) in colors.enumerated() {
            #expect(!colors[..<index].contains(color), "color \(index) repeats an earlier one")
            #expect([color.red, color.green, color.blue].allSatisfy { (0...1).contains($0) })
            #expect(color.alpha == 1)
        }
    }

    @Test func standardPaletteStartsBlueOrangeGreen() {
        // #1E88E5, #FB8C00, #43A047, ... #D81B60
        #expect(Palette.standard.color(at: 0) == RGBAColor(red: 0x1E / 255.0, green: 0x88 / 255.0, blue: 0xE5 / 255.0, alpha: 1))
        #expect(Palette.standard.color(at: 1) == RGBAColor(red: 0xFB / 255.0, green: 0x8C / 255.0, blue: 0x00 / 255.0, alpha: 1))
        #expect(Palette.standard.color(at: 2) == RGBAColor(red: 0x43 / 255.0, green: 0xA0 / 255.0, blue: 0x47 / 255.0, alpha: 1))
        #expect(Palette.standard.color(at: 7) == RGBAColor(red: 0xD8 / 255.0, green: 0x1B / 255.0, blue: 0x60 / 255.0, alpha: 1))
    }

    @Test func standardPaletteCyclesAfterTheEighth() {
        #expect(Palette.standard.color(at: 8) == Palette.standard.color(at: 0))
        #expect(Palette.standard.color(at: 15) == Palette.standard.color(at: 7))
    }
}
