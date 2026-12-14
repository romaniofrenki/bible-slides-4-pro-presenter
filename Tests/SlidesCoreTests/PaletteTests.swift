import Foundation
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

    @Test func standardPaletteIsTheEightProPresenterLikeColorsInOrder() {
        // Red, Blue, Green, Purple, Orange, Teal, Magenta, Olive: the new look's order.
        let hexes = [0xC62839, 0x2563D9, 0x2E7D32, 0x7B3FC4, 0xB85000, 0x00796B, 0xB0287A, 0x7D6F00]
        let expected = hexes.map {
            RGBAColor(red: Double(($0 >> 16) & 0xFF) / 255, green: Double(($0 >> 8) & 0xFF) / 255,
                      blue: Double($0 & 0xFF) / 255, alpha: 1)
        }
        #expect(Palette.standard.colors == expected)
    }

    @Test func everyStandardColorTakesWhiteTextAtLeastFourAndAHalfToOne() {
        // WCAG 2's contrast ratio of white over the color: (1 + 0.05) / (L + 0.05).
        func linear(_ channel: Double) -> Double {
            channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        for color in Palette.standard.colors {
            let luminance = 0.2126 * linear(color.red) + 0.7152 * linear(color.green) + 0.0722 * linear(color.blue)
            let contrast = 1.05 / (luminance + 0.05)
            #expect(contrast >= 4.5, "\(color) gives white text \(contrast):1")
        }
    }

    @Test func standardPaletteCyclesAfterTheEighth() {
        #expect(Palette.standard.color(at: 8) == Palette.standard.color(at: 0))
        #expect(Palette.standard.color(at: 15) == Palette.standard.color(at: 7))
    }
}
