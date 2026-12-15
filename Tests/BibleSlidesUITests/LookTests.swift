import AppKit
@testable import BibleSlidesUI
import SwiftUI
import Testing

/// The new look's tokens (E13-T01) hold the design's values.
@MainActor
struct LookTests {
    /// The color's sRGB components and opacity, each in 0...255, rounded.
    private func bytes(_ color: Color) -> [Int] {
        guard let srgb = NSColor(color).usingColorSpace(.sRGB) else { return [] }
        return [srgb.redComponent, srgb.greenComponent, srgb.blueComponent, srgb.alphaComponent]
            .map { Int(($0 * 255).rounded()) }
    }

    @Test func theSurfacesAreTheDesignsNearBlacks() {
        #expect(bytes(Look.ground) == [0x12, 0x12, 0x14, 255])
        #expect(bytes(Look.pane) == [0x1A, 0x1A, 0x1D, 255])
        #expect(bytes(Look.raised) == [0x23, 0x23, 0x27, 255])
        #expect(bytes(Look.control) == [0x34, 0x34, 0x3A, 255])
    }

    @Test func theRuleIsWhiteAtEightPercent() {
        #expect(bytes(Look.rule) == [255, 255, 255, Int((0.08 * 255).rounded())])
    }

    @Test func amberItsFillAndItsEdge() {
        #expect(bytes(Look.amber) == [0xFF, 0xC0, 0x4D, 255])
        #expect(bytes(Look.amberFill) == [0xFF, 0xC0, 0x4D, Int((0.10 * 255).rounded())])
        #expect(bytes(Look.amberEdge) == [0xFF, 0xC0, 0x4D, Int((0.40 * 255).rounded())])
    }

    /// Each channel of `pixel` within 3 of `color`'s sRGB bytes, opaque.
    private func isColor(_ pixel: [UInt8], _ color: Color) -> Bool {
        let expected = bytes(color)
        return pixel.count == 4 && pixel[3] == 255
            && zip(pixel.prefix(3), expected.prefix(3)).allSatisfy { abs(Int($0) - $1) <= 3 }
    }

    @Test func aGroupIsRaisedWithEightCorners() throws {
        let renderer = ImageRenderer(content: Color.clear.frame(width: 40, height: 40).lookGroup())
        renderer.scale = 1
        let picture = try Picture(image: try #require(renderer.cgImage))
        // Inside, and at its edge beside the content: the group's inset is raised too.
        #expect(picture.width > 40)
        #expect(isColor(picture.pixel(picture.width / 2, picture.height / 2), Look.raised))
        #expect(isColor(picture.pixel(0, picture.height / 2), Look.raised))
        // The corner is cut by a radius of 8: a radius of 4 or less would fill this pixel.
        #expect(picture.pixel(1, 1)[3] == 0)
        #expect(isColor(picture.pixel(8, 8), Look.raised))
    }
}
