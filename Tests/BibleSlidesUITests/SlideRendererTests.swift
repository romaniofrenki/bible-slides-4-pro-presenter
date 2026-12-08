@testable import BibleSlidesUI
import CoreGraphics
import ProPresenterFixtures
import SlidesCore
import Testing

/// A slide's picture: drawn from the deck and the theme alone, with the measurer's own layout.
/// Made-up words only.
@Suite("Slide renderer")
struct SlideRendererTests {
    // A renderer of its own: each test starts with an empty cache.
    private let renderer = SlideRenderer(measurer: PreviewFixtures.measurer)
    private let measurer = PreviewFixtures.measurer
    private static let canvas = CGSize(width: 1920, height: 1080)

    private static func size(_ scale: Double) -> CGSize {
        CGSize(width: canvas.width * scale, height: canvas.height * scale)
    }

    // MARK: - Break for break (review focus 1)

    /// One language with verse numbers and a cut verse; two languages with a cut verse, a missing
    /// counterpart and moved reference boxes.
    static let decks: [Deck] = [
        try! PreviewFixtures.deck(languages: 1),
        try! PreviewFixtures.deck(languages: 2),
        try! PreviewFixtures.deck(languages: 2, mode: .joinIfFits),
    ]

    @Test func theDecksHoldEachCase() {
        let slides = Self.decks.flatMap { PreviewFixtures.slides(of: $0) }.map(\.slide)
        let segments = slides.flatMap { $0.boxes.values.flatMap(\.text.segments) }
        #expect(segments.contains { $0.verseNumber != nil })
        #expect(slides.contains { $0.issues.contains { $0.kind == .split } })
        #expect(slides.contains { $0.issues.contains { $0.kind == .noCounterpart } })
        #expect(slides.contains { $0.boxes.values.contains { $0.frame != nil } })
        #expect(Self.decks[1].groups[0].layoutID == BasicThemeFixture.doubleLayoutID)
    }

    @Test(arguments: [0.1, 0.25, 0.6])
    func theLinesDrawnAreTheMeasurersAtFullSize(scale: Double) throws {
        for deck in Self.decks {
            for (slide, layout) in PreviewFixtures.slides(of: deck) {
                let drawing = renderer.drawing(of: slide, layout: layout, size: Self.size(scale))
                #expect(drawing.boxes.count == slide.boxes.count)
                for drawn in drawing.boxes {
                    // The box in its frame (the deck's when it moved), worked out here.
                    let deckBox = try #require(slide.boxes[drawn.box.id])
                    var box = try #require(layout.box(id: drawn.box.id))
                    box.frame = deckBox.frame ?? box.frame
                    #expect(drawn.box == box)
                    // The measurer's own layout at full size, made apart from the renderer, and
                    // the planner's fit.
                    let measured = try measurer.layout(deckBox.text, in: box)
                    #expect(drawn.text.lines.map(\.range) == measured.lines.map(\.range))
                    #expect(drawn.text.lines.count == deckBox.fit?.lines)
                    #expect(measured.lines.count == deckBox.fit?.lines)
                }
            }
        }
    }

    @Test func aMovedBoxIsDrawnInItsMovedFrame() throws {
        let (slide, layout) = try #require(PreviewFixtures.slides(of: Self.decks[0]).first { pair in
            pair.slide.boxes.values.contains { $0.frame != nil }
        })
        let (id, moved) = try #require(slide.boxes.first { $0.value.frame != nil })
        let drawing = renderer.drawing(of: slide, layout: layout, size: Self.size(0.25))
        #expect(drawing.boxes.first { $0.box.id == id }?.box.frame == moved.frame)
        #expect(moved.frame != layout.box(id: id)?.frame)
    }

    // MARK: - Overflow (review focus 2)

    @Test func theLinesThatWontShowAreTheMarksHiddenLines() throws {
        let (slide, layout) = try PreviewFixtures.regularSlide(PreviewFixtures.lorem(5))
        let marks = SlideMarks(slide: slide, layout: layout, slots: [:], renderer: renderer)
        guard case .overflow(let hidden) = try #require(marks.marks.first).kind else {
            Issue.record("no overflow mark")
            return
        }
        let drawn = try #require(renderer.drawing(of: slide, layout: layout, size: Self.size(0.25)).boxes.first)
        let bottom = drawn.box.frame.height - drawn.box.style.margins.bottom
        #expect(hidden >= 1)
        #expect(drawn.hiddenLines.count == hidden)
        #expect(drawn.hiddenLines == Array(drawn.text.lines.indices.suffix(hidden)))
        for index in drawn.hiddenLines {
            #expect(drawn.text.lines[index].rect.maxY > bottom)
        }
        #expect(drawn.text.lines.count == slide.boxes[drawn.box.id]?.fit?.lines)
    }

    @Test func hiddenLinesAreDrawnDimmedInsideARedOutline() throws {
        let (slide, layout) = try PreviewFixtures.regularSlide(PreviewFixtures.lorem(5))
        let scale = 0.5
        let drawn = try #require(renderer.drawing(of: slide, layout: layout, size: Self.size(scale)).boxes.first)
        let picture = try Picture(image: try #require(renderer.picture(of: slide, layout: layout, size: Self.size(scale), scale: 1)))
        let frame = drawn.box.frame
        func brightest(fromY top: Double, toY bottom: Double) -> Int {
            let rows = Int((frame.minY + top) * scale)..<min(Int((frame.minY + bottom) * scale), picture.height)
            let columns = Int(frame.minX * scale) + 4..<Int(frame.maxX * scale) - 4
            return rows.flatMap { y in columns.map { x in Int(picture.pixel(x, y)[1]) } }.max() ?? 0
        }
        let firstHidden = drawn.text.lines[try #require(drawn.hiddenLines.first)]
        let lastShown = drawn.text.lines[try #require(drawn.hiddenLines.first) - 1]
        let shown = brightest(fromY: drawn.text.lines[0].rect.minY, toY: lastShown.rect.maxY)
        let hidden = brightest(fromY: firstHidden.rect.minY + 4, toY: firstHidden.rect.maxY)
        #expect(shown > 230)
        #expect(hidden > 40)
        #expect(hidden < 160)

        // Just outside the box: the outline never covers the text at the box's edge.
        let edge = picture.pixel(Int(frame.minX * scale) - 1, Int(frame.midY * scale))
        #expect(edge[0] > 200 && edge[1] < 120 && edge[2] < 120)
        let inside = picture.pixel(Int(frame.minX * scale) + 1, Int(frame.midY * scale))
        #expect(!(inside[0] > 200 && inside[1] < 120 && inside[2] < 120), "the outline lies over the box: \(inside)")
    }

    @Test func theOutlineOfABoxAsLargeAsTheSlideStaysOnTheSlide() throws {
        // A box that fills the slide: around it is off the picture, so the outline sits just inside.
        var layout = PreviewFixtures.theme.layout(id: BasicThemeFixture.regularLayoutID)!
        layout.boxes = [layout.box(id: BasicThemeFixture.regularVerseID)!]
        layout.boxes[0].frame = CGRect(origin: .zero, size: layout.size)
        let text = PreviewFixtures.lorem(12)
        let slide = DeckSlide(label: "Label", boxes: [layout.boxes[0].id: DeckBox(text: text)],
                              issues: [SlideIssue(kind: .overflow, boxID: layout.boxes[0].id)])
        let picture = try Picture(image: try #require(renderer.picture(of: slide, layout: layout, size: Self.size(0.25), scale: 2)))
        func isRed(_ pixel: [UInt8]) -> Bool { pixel[0] > 200 && pixel[1] < 120 && pixel[2] < 120 }
        let middleX = picture.width / 2, middleY = picture.height / 2
        // Pixels taken first: an expectation never holds a `Picture` (ScreenshotTests says why).
        let (left, right) = (picture.pixel(0, middleY), picture.pixel(picture.width - 1, middleY))
        let (top, bottom) = (picture.pixel(middleX, 0), picture.pixel(middleX, picture.height - 1))
        #expect(isRed(left) && isRed(right))
        #expect(isRed(top) && isRed(bottom))
    }

    @Test func aSlideThatFitsHasNoOutlineAndHidesNothing() throws {
        let (slide, layout) = try PreviewFixtures.regularSlide(PreviewFixtures.lorem(1))
        let drawn = try #require(renderer.drawing(of: slide, layout: layout, size: Self.size(0.5)).boxes.first)
        #expect(drawn.hiddenLines.isEmpty)
        #expect(!drawn.overflows)
        let picture = try Picture(image: try #require(renderer.picture(of: slide, layout: layout, size: Self.size(0.5), scale: 1)))
        let outside = picture.pixel(Int(drawn.box.frame.minX * 0.5) - 1, Int(drawn.box.frame.midY * 0.5))
        #expect(outside == [0, 0, 0, 255])
    }

    // MARK: - Pixels

    @Test func textIsDrawnInsideEachBoxAndBlackIsAllElse() throws {
        let deck = try PreviewFixtures.deck("Ин 1:1", languages: 2)
        let (slide, layout) = try #require(PreviewFixtures.slides(of: deck).first)
        let scale = 0.25
        let image = try #require(renderer.picture(of: slide, layout: layout, size: Self.size(scale), scale: 2))
        #expect(image.width == 960 && image.height == 540)
        let picture = try Picture(image: image)
        let pixels = 2 * scale
        let frames = slide.boxes.map { id, deckBox in
            layout.box(id: id)!.placed(deckBox).frame
        }
        for frame in frames {
            let inPixels = CGRect(x: frame.minX * pixels, y: frame.minY * pixels,
                                  width: frame.width * pixels, height: frame.height * pixels)
            let flat = picture.isFlat(in: inPixels)
            #expect(flat == false, "no text in \(frame)")
        }
        // Outside every frame (less a pixel of antialiasing at the edges), only black.
        for y in 0..<picture.height {
            for x in 0..<picture.width {
                let point = CGPoint(x: (Double(x) + 0.5) / pixels, y: (Double(y) + 0.5) / pixels)
                guard !frames.contains(where: { $0.insetBy(dx: -2 / pixels, dy: -2 / pixels).contains(point) }) else { continue }
                if picture.pixel(x, y) != [0, 0, 0, 255] {
                    Issue.record("not black at \(x), \(y): \(picture.pixel(x, y))")
                    return
                }
            }
        }
    }

    @Test func aSlideWithoutBoxesIsBlack() throws {
        let layout = PreviewFixtures.theme.layout(id: BasicThemeFixture.regularLayoutID)!
        let image = try #require(renderer.picture(of: DeckSlide(label: "", boxes: [:]), layout: layout,
                                                  size: Self.size(0.1), scale: 1))
        let picture = try Picture(image: image)
        let flat = picture.isFlat(in: CGRect(x: 0, y: 0, width: image.width, height: image.height), tolerance: 0)
        let corner = picture.pixel(0, 0)
        #expect(flat)
        #expect(corner == [0, 0, 0, 255])
    }

    // MARK: - Cache

    @Test func theCacheGivesTheSameImageForTheSameSlideAndSize() throws {
        let (slide, layout) = try PreviewFixtures.regularSlide(PreviewFixtures.lorem(1))
        let first = try #require(renderer.picture(of: slide, layout: layout, size: Self.size(0.1), scale: 2))
        let again = try #require(renderer.picture(of: slide, layout: layout, size: Self.size(0.1), scale: 2))
        #expect(first === again)

        let (changed, _) = try PreviewFixtures.regularSlide(PreviewFixtures.lorem(2))
        #expect(renderer.picture(of: changed, layout: layout, size: Self.size(0.1), scale: 2) !== first)
        #expect(renderer.picture(of: slide, layout: layout, size: Self.size(0.2), scale: 2) !== first)
        #expect(renderer.picture(of: slide, layout: layout, size: Self.size(0.1), scale: 1) !== first)
        // As many pixels, at another scale: the outline is drawn in points, so it differs.
        let wider = CGSize(width: Self.size(0.1).width * 2, height: Self.size(0.1).height * 2)
        let atOne = renderer.picture(of: slide, layout: layout, size: wider, scale: 1)
        #expect(atOne?.width == first.width)
        #expect(atOne !== first)
        var moved = layout
        moved.boxes[0].frame.origin.y += 10
        #expect(renderer.picture(of: slide, layout: moved, size: Self.size(0.1), scale: 2) !== first)
    }
}
