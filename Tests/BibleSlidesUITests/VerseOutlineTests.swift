@testable import BibleSlidesUI
import CoreGraphics
import Testing

/// The cursor's outline: a verse's line rects drawn as one shape, never a box a line.
@Suite("Verse outline")
struct VerseOutlineTests {
    /// Points compared to a thousandth of the slide: the fractions are sums of decimals.
    private func same(_ polygons: [[CGPoint]], _ expected: [[CGPoint]]) -> Bool {
        polygons.count == expected.count && zip(polygons, expected).allSatisfy { polygon, wanted in
            polygon.count == wanted.count && zip(polygon, wanted).allSatisfy { abs($0.x - $1.x) < 0.001 && abs($0.y - $1.y) < 0.001 }
        }
    }

    @Test("One line is a plain rectangle, clockwise from the top right")
    func oneLine() {
        let outlines = VerseOutline.polygons(of: [CGRect(x: 0.1, y: 0.2, width: 0.5, height: 0.1)], growingBy: 0)
        #expect(same(outlines, [[CGPoint(x: 0.6, y: 0.2), CGPoint(x: 0.6, y: 0.3), CGPoint(x: 0.1, y: 0.3), CGPoint(x: 0.1, y: 0.2)]]))
    }

    @Test("Lines one under another are one polygon with a step where the width changes")
    func stackedLines() {
        // A verse that starts mid-line: the first line is short at the left, the last short at the right.
        let lines = [CGRect(x: 0.5, y: 0.2, width: 0.4, height: 0.1),
                     CGRect(x: 0.1, y: 0.3, width: 0.8, height: 0.1),
                     CGRect(x: 0.1, y: 0.4, width: 0.3, height: 0.1)]
        let outlines = VerseOutline.polygons(of: lines, growingBy: 0)
        #expect(same(outlines, [[CGPoint(x: 0.9, y: 0.2), CGPoint(x: 0.9, y: 0.4), CGPoint(x: 0.4, y: 0.4), CGPoint(x: 0.4, y: 0.5),
                              CGPoint(x: 0.1, y: 0.5), CGPoint(x: 0.1, y: 0.3), CGPoint(x: 0.5, y: 0.3), CGPoint(x: 0.5, y: 0.2)]]))
    }

    @Test("Lines of the same width have no steps between them")
    func sameWidth() {
        let lines = [CGRect(x: 0.1, y: 0.2, width: 0.8, height: 0.1), CGRect(x: 0.1, y: 0.3, width: 0.8, height: 0.1)]
        #expect(VerseOutline.polygons(of: lines, growingBy: 0).first?.count == 4)
    }

    @Test("A gap between lines of the same box (line spacing) is bridged")
    func lineSpacing() {
        let lines = [CGRect(x: 0.1, y: 0.2, width: 0.8, height: 0.1), CGRect(x: 0.1, y: 0.32, width: 0.8, height: 0.1)]
        let polygon = VerseOutline.polygons(of: lines, growingBy: 0)
        #expect(polygon.count == 1)
        #expect(abs((polygon[0].map(\.y).max() ?? 0) - 0.42) < 0.001)
    }

    @Test("A verse in two boxes side by side is two outlines")
    func twoBoxes() {
        let lines = [CGRect(x: 0.05, y: 0.2, width: 0.4, height: 0.1), CGRect(x: 0.55, y: 0.2, width: 0.4, height: 0.1)]
        #expect(VerseOutline.polygons(of: lines, growingBy: 0).count == 2)
    }

    @Test("Lines far apart (two boxes one over the other) are two outlines")
    func farApart() {
        let lines = [CGRect(x: 0.1, y: 0.1, width: 0.8, height: 0.1), CGRect(x: 0.1, y: 0.6, width: 0.8, height: 0.1)]
        #expect(VerseOutline.polygons(of: lines, growingBy: 0).count == 2)
    }

    @Test("Growing moves the left edges out and the right edges out, keeping the top and the bottom")
    func growing() {
        let lines = [CGRect(x: 0.2, y: 0.2, width: 0.5, height: 0.1)]
        let polygon = VerseOutline.polygons(of: lines, growingBy: 0.01)[0]
        #expect(abs((polygon.map(\.x).min() ?? 0) - 0.19) < 0.001)
        #expect(abs((polygon.map(\.x).max() ?? 0) - 0.71) < 0.001)
        #expect(abs((polygon.map(\.y).min() ?? 0) - 0.2) < 0.001)
        #expect(abs((polygon.map(\.y).max() ?? 0) - 0.3) < 0.001)
    }

    @Test("The bounds of an outline are the box round its corners")
    func bounds() {
        let polygon = VerseOutline.polygons(of: [CGRect(x: 0.5, y: 0.2, width: 0.4, height: 0.1), CGRect(x: 0.1, y: 0.3, width: 0.8, height: 0.1)],
                                            growingBy: 0)[0]
        let bounds = VerseOutline.bounds(of: polygon)
        #expect(abs(bounds.minX - 0.1) < 0.001 && abs(bounds.maxX - 0.9) < 0.001)
        #expect(abs(bounds.minY - 0.2) < 0.001 && abs(bounds.maxY - 0.4) < 0.001)
    }

    @Test("No lines, no outline")
    func nothing() {
        #expect(VerseOutline.polygons(of: [], growingBy: 0).isEmpty)
    }
}
