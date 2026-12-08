import AppKit
@testable import SlidesCore
import Testing

/// The measurer's layout of a box's text, as the preview draws it. Made-up words only.
@Suite("Text layout")
struct TextLayoutTests {
    typealias Segment = BoxText.Segment

    private let measurer = TextKitMeasurer()

    private static func box(
        width: Double = 1826.44, height: Double = 676.33, size: Double = 90,
        alignment: BoxStyle.Alignment = .left, vertical: BoxStyle.VerticalAlignment = .top,
        margins: BoxStyle.Margins = .zero
    ) -> Box {
        Box(
            id: "b", name: "bibleVerse", frame: CGRect(x: 40, y: 60, width: width, height: height),
            style: BoxStyle(
                fontName: "HelveticaNeue", fontSize: size, alignment: alignment, verticalAlignment: vertical,
                margins: margins, defaultTabInterval: 84
            )
        )
    }

    private static func lines(_ count: Int) -> BoxText {
        let words = ["Lorem", "ipsum", "dolor", "sitam", "consec", "adipis", "elitra", "seddo", "eiusm"]
        return BoxText(plain: (0..<count).map { words[$0 % words.count] }.joined(separator: "\n"))
    }

    private static let numbered = BoxText((1...14).map { Segment(text: "lorem ipsum dolor sit amet", verseNumber: $0) })
    private static let paragraph = BoxText(plain: Array(repeating: "Lorem ipsum dolor sit amet, consectetur elit.", count: 6)
        .joined(separator: " "))
    private static let margins = BoxStyle.Margins(top: 13, left: 27, bottom: 31, right: 19)

    // MARK: - Lines

    @Test func linesCoverTheStringOnceInOrder() throws {
        let cases: [(BoxText, Box)] = [
            (Self.paragraph, Self.box()),
            (Self.numbered, Self.box(alignment: .center, margins: Self.margins)),
            (Self.lines(7), Self.box()),
            (BoxText(plain: "Lorem ipsum\n"), Self.box()),
            (BoxText(plain: String(repeating: "m", count: 40)), Self.box(width: 300, height: 1000)),
        ]
        for (text, box) in cases {
            let layout = try measurer.layout(text, in: box)
            #expect(!layout.lines.isEmpty)
            #expect(layout.lines.first?.range.lowerBound == 0)
            #expect(layout.lines.last?.range.upperBound == layout.string.length)
            for (earlier, later) in zip(layout.lines, layout.lines.dropFirst()) {
                #expect(earlier.range.upperBound == later.range.lowerBound)
                #expect(earlier.rect.minY < later.rect.minY)
            }
            #expect(layout.lines.count == layout.fit.lines)
        }
    }

    @Test func aTrailingLineBreakEndsInAnEmptyLine() throws {
        let layout = try measurer.layout(BoxText(plain: "Lorem ipsum\n"), in: Self.box())

        #expect(layout.lines.count == 2)
        #expect(layout.lines[1].range == layout.string.length..<layout.string.length)
    }

    @Test func fitEqualsMeasure() throws {
        for text in MeasurerPinTests.texts.values {
            for box in MeasurerPinTests.boxes.values {
                #expect(try measurer.layout(text, in: box).fit == measurer.measure(text, in: box))
            }
        }
    }

    @Test func theStringIsAnImmutableCopy() throws {
        for text in [Self.paragraph, BoxText.empty] {
            let layout = try measurer.layout(text, in: Self.box())
            #expect(!(layout.string is NSMutableAttributedString))
        }
    }

    @Test func emptyTextGivesNoLines() throws {
        let layout = try measurer.layout(.empty, in: Self.box())

        #expect(layout.lines.isEmpty)
        #expect(layout.fit == Fit(height: 0, lines: 0, fits: true, tight: false))
        #expect(layout.string.length == 0)
    }

    @Test func overflowingLinesAreLaidOutBelowTheBox() throws {
        let box = Self.box()
        let layout = try measurer.layout(Self.lines(7), in: box)

        #expect(!layout.fit.fits)
        #expect(layout.lines.count == 7)
        #expect(layout.lines[5].rect.maxY <= box.frame.height)
        #expect(layout.lines[6].rect.maxY > box.frame.height)
    }

    @Test func missingFontThrows() {
        var box = Self.box()
        box.style.fontName = "NoSuchFont-Regular"

        #expect(throws: StylerError.fontNotFound("NoSuchFont-Regular")) {
            try measurer.layout(.empty, in: box)
        }
    }

    // MARK: - Where the lines sit in the box

    @Test func aTopBoxStartsAtItsTopMargin() throws {
        let layout = try measurer.layout(Self.lines(3), in: Self.box(margins: Self.margins))

        #expect(Double(layout.lines[0].rect.minY) == Self.margins.top)
        #expect(abs(layout.lines[0].rect.minX - Self.margins.left) < 0.001)
    }

    @Test func aMiddleBoxCentersTheUsedHeight() throws {
        let box = Self.box(vertical: .middle, margins: Self.margins)
        let layout = try measurer.layout(Self.lines(3), in: box)
        let available = box.frame.height - Self.margins.top - Self.margins.bottom

        #expect(abs(layout.lines[0].rect.minY - (Self.margins.top + (available - layout.fit.height) / 2)) < 0.001)
    }

    @Test func aBottomBoxEndsAtItsBottomMargin() throws {
        let box = Self.box(vertical: .bottom, margins: Self.margins)
        let layout = try measurer.layout(Self.lines(3), in: box)

        #expect(abs(layout.lines[2].rect.maxY - (box.frame.height - Self.margins.bottom)) < 0.001)
    }

    @Test func rightAlignedLinesEndAtTheRightMargin() throws {
        let box = Self.box(alignment: .right, margins: Self.margins)
        let layout = try measurer.layout(Self.lines(3), in: box)

        for line in layout.lines {
            #expect(abs(line.rect.maxX - (box.frame.width - Self.margins.right)) < 0.5, "\(line.rect)")
        }
    }

    @Test func aLinesBaselineIsInsideItsRect() throws {
        let layout = try measurer.layout(Self.paragraph, in: Self.box(margins: Self.margins))

        for line in layout.lines {
            #expect(line.baseline > line.rect.minY && line.baseline < line.rect.maxY)
        }
        // HelveticaNeue 90: TextKit's baseline is 86 pt below a line's top.
        #expect(layout.lines[0].baseline == Self.margins.top + 86)
    }

    // MARK: - Where each segment starts (PRV-3)

    /// Each place lies on its line: its y is the line's top, its x inside the line's used width,
    /// and the line's range holds the segment's first character.
    private static func expectOnItsLines(_ layout: TextLayout, _ note: String) {
        for place in layout.segmentPlaces {
            let line = layout.lines[place.line]
            #expect(Double(place.start.y) == Double(line.rect.minY), "\(note): segment \(place.segment)")
            #expect(place.start.x >= line.rect.minX - 0.001 && place.start.x < line.rect.maxX, "\(note): segment \(place.segment)")
            #expect(line.range.contains(place.range.lowerBound), "\(note): segment \(place.segment)")
        }
    }

    @Test func segmentPlacesCoverTheStringInOrder() throws {
        let cases: [(String, BoxText, Box)] = [
            ("numbered", Self.numbered, Self.box(alignment: .center, margins: Self.margins)),
            ("numbers off", BoxText((1...9).map { _ in Segment(text: "lorem ipsum dolor sit amet") }), Self.box()),
            ("right", Self.numbered, Self.box(alignment: .right, vertical: .bottom)),
        ]
        for (note, text, box) in cases {
            let layout = try measurer.layout(text, in: box)
            #expect(layout.segmentPlaces.map(\.segment) == Array(text.segments.indices), "\(note)")
            #expect(layout.segmentPlaces.first?.range.lowerBound == 0, "\(note)")
            #expect(layout.segmentPlaces.last?.range.upperBound == layout.string.length, "\(note)")
            for (earlier, later) in zip(layout.segmentPlaces, layout.segmentPlaces.dropFirst()) {
                #expect(earlier.range.upperBound == later.range.lowerBound, "\(note)")
            }
            Self.expectOnItsLines(layout, note)
        }
    }

    @Test func aSegmentStartsWithItsNumberWhereItsFirstGlyphIs() throws {
        let layout = try measurer.layout(Self.numbered, in: Self.box(margins: Self.margins))
        let numberStarts = layout.runs.filter(\.isVerseNumber).map { $0.positions[0] }

        // Every segment's start is its number's first glyph: the same x, on the same line.
        #expect(numberStarts.count == Self.numbered.segments.count)
        for (place, glyph) in zip(layout.segmentPlaces, numberStarts) {
            #expect(abs(place.start.x - glyph.x) < 0.001)
            #expect(Double(glyph.y) == layout.lines[place.line].baseline)
        }
        // 14 segments over several lines: some start mid-line, and more than one line is used.
        #expect(Set(layout.segmentPlaces.map(\.line)).count > 1)
        #expect(layout.segmentPlaces.contains { $0.start.x > layout.lines[$0.line].rect.minX + 1 })
    }

    @Test func emptySegmentsHaveNoPlaceAndKeepTheOthersIndices() throws {
        // A unit with no verse in the language is an empty segment: it draws nothing.
        let text = BoxText([Segment(text: "lorem", verseNumber: 1), Segment(text: ""),
                            Segment(text: "ipsum", verseNumber: 3), Segment(text: "dolor")])
        let layout = try measurer.layout(text, in: Self.box())

        #expect(layout.segmentPlaces.map(\.segment) == [0, 2, 3])
        Self.expectOnItsLines(layout, "with an empty segment")
    }

    @Test func aSplitPartHasItsPlace() throws {
        // A later part of a cut verse: no number, a `part`, the next verse after it.
        let part = BoxText.Segment.Part(index: 2, count: 3)
        let text = BoxText([Segment(text: String(repeating: "lorem ipsum ", count: 12), part: part),
                            Segment(text: "dolor sit", verseNumber: 5)])
        let layout = try measurer.layout(text, in: Self.box())

        #expect(layout.segmentPlaces.map(\.segment) == [0, 1])
        #expect(layout.segmentPlaces[0].start.x == layout.lines[0].rect.minX)
        Self.expectOnItsLines(layout, "a part")
    }

    @Test func allCapsKeepsTheRangesOfTheDrawnString() throws {
        var box = Self.box()
        box.style.capitalization = .allCaps
        // `ß` is drawn as `SS`: the ranges are the drawn string's, not the typed text's.
        let text = BoxText([Segment(text: "straße", verseNumber: 1), Segment(text: "fuß", verseNumber: 2)])
        let layout = try measurer.layout(text, in: box)

        // `1STRASSE ` and `2FUSS`.
        #expect(layout.segmentPlaces.map(\.range) == [0..<9, 9..<14])
    }

    @Test func emptyTextHasNoPlaces() throws {
        #expect(try measurer.layout(.empty, in: Self.box()).segmentPlaces.isEmpty)
    }

    // MARK: - Verse numbers raised

    /// TextKit's own raise of a full-size superscript in the styler's written string: the
    /// baseline of `x` less the baseline of the `1` before it.
    private static func writtenRaise(style: BoxStyle) throws -> Double {
        let written = try Styler.writtenString(for: BoxText([Segment(text: "x", verseNumber: 1)]), style: style)
        let storage = NSTextStorage(attributedString: written)
        let layoutManager = NSLayoutManager()
        storage.addLayoutManager(layoutManager)
        let container = NSTextContainer(size: NSSize(width: 10_000, height: 10_000))
        layoutManager.addTextContainer(container)
        layoutManager.ensureLayout(for: container)
        return layoutManager.location(forGlyphAt: 1).y - layoutManager.location(forGlyphAt: 0).y
    }

    @Test func verseNumbersAreRaisedAsTheWrittenSuperscript() throws {
        let box = Self.box()
        let layout = try measurer.layout(Self.numbered, in: box)

        let raise = try Self.writtenRaise(style: box.style)
        #expect(raise > 0)
        #expect(layout.verseNumberRaise == raise)
    }

    @Test func theRaiseMovesNumbersUpOnlyAndKeepsEveryX() throws {
        let layout = try measurer.layout(Self.numbered, in: Self.box(alignment: .justified, margins: Self.margins))
        let laidOut = layout.runs, drawn = layout.drawnRuns

        #expect(laidOut.count == drawn.count)
        // Digits of 1...14: 9 + 2 × 5.
        #expect(laidOut.filter(\.isVerseNumber).map(\.glyphs.count).reduce(0, +) == 19)
        for (run, drawnRun) in zip(laidOut, drawn) {
            #expect(run.glyphs == drawnRun.glyphs)
            #expect(run.positions.map { Double($0.x) } == drawnRun.positions.map { Double($0.x) })
            let shift = run.isVerseNumber ? layout.verseNumberRaise : 0
            #expect(drawnRun.positions.map { Double($0.y) } == run.positions.map { Double($0.y) - shift })
        }
    }

    @Test func eachGlyphSitsOnItsLinesBaseline() throws {
        let layout = try measurer.layout(Self.numbered, in: Self.box(alignment: .center, margins: Self.margins))
        let baselines = Set(layout.lines.map(\.baseline))

        for run in layout.runs {
            for position in run.positions {
                #expect(baselines.contains(Double(position.y)))
            }
        }
    }

    @Test func noRaiseWithoutVerseNumbers() throws {
        let layout = try measurer.layout(Self.paragraph, in: Self.box())

        #expect(layout.runs.allSatisfy { !$0.isVerseNumber })
        #expect(layout.verseNumberRaise == 0)
    }

    // MARK: - Drawing

    /// Draws `layout` into a black bitmap of the box at `scale`, y down, and returns the white
    /// pixels' rows and columns in box points.
    private static func inkedPoints(_ layout: TextLayout, box: Box, scale: Double) throws -> [(x: Double, y: Double)] {
        let width = Int((box.frame.width * scale).rounded(.up)), height = Int((box.frame.height * scale).rounded(.up))
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(CGColor(gray: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.translateBy(x: 0, y: Double(height))
        context.scaleBy(x: scale, y: -scale)
        layout.draw(in: context)
        let pixels = try #require(context.data).bindMemory(to: UInt8.self, capacity: width * height * 4)
        var points: [(x: Double, y: Double)] = []
        for row in 0..<height {
            for column in 0..<width where pixels[(row * width + column) * 4] > 128 {
                // Bitmap memory starts at the top row.
                points.append(((Double(column) + 0.5) / scale, (Double(row) + 0.5) / scale))
            }
        }
        return points
    }

    @Test func drawingPutsTextInsideTheLinesRects() throws {
        let box = Self.box(vertical: .middle, margins: Self.margins)
        let layout = try measurer.layout(Self.paragraph, in: box)
        let points = try Self.inkedPoints(layout, box: box, scale: 0.5)

        #expect(points.count > 1000)
        let slack = 2.0 / 0.5
        let rects = layout.lines.map { $0.rect.insetBy(dx: -slack, dy: -slack) }
        let outside = points.filter { point in !rects.contains { $0.contains(CGPoint(x: point.x, y: point.y)) } }
        #expect(outside.isEmpty, "\(outside.count) inked pixels outside every line")
        for line in layout.lines {
            #expect(points.contains { line.rect.contains(CGPoint(x: $0.x, y: $0.y)) }, "nothing drawn in \(line.rect)")
        }
    }

    @Test func drawingLeavesTheContextAsItWas() throws {
        let layout = try measurer.layout(Self.numbered, in: Self.box())
        let context = try #require(CGContext(
            data: nil, width: 10, height: 10, bitsPerComponent: 8, bytesPerRow: 40,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        let textMatrix = CGAffineTransform(a: 2, b: 0, c: 0, d: 3, tx: 4, ty: 5)
        context.textMatrix = textMatrix
        let transform = context.ctm

        layout.draw(in: context)

        #expect(context.textMatrix == textMatrix)
        #expect(context.ctm == transform)
    }

    @Test func drawnVerseNumbersSitAboveTheirLinesBaseline() throws {
        // One number and no text: every inked pixel is the number's.
        let box = Self.box()
        let layout = try measurer.layout(BoxText([Segment(text: "", verseNumber: 7)]), in: box)
        let points = try Self.inkedPoints(layout, box: box, scale: 1)
        let lowest = try #require(points.map(\.y).max())

        #expect(abs(lowest - (layout.lines[0].baseline - layout.verseNumberRaise)) < 2)
    }
}
