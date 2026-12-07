import AppKit
import SlidesCore
import Testing

/// The measurer on made-up words. The two boxes are the fixture theme's verse boxes, built here
/// because this target has no format dependency: `bibleVerse` (HelveticaNeue 90) and
/// `bibleVerse_main` (HelveticaNeue 75), margins 0, tab interval 84.
@Suite("TextKit measurer")
struct TextKitMeasurerTests {
    typealias Segment = BoxText.Segment

    private let measurer = TextKitMeasurer()

    private static func box(
        width: Double, height: Double, size: Double, name: String = "bibleVerse",
        margins: BoxStyle.Margins = .zero, shrinks: Bool = false, font: String = "HelveticaNeue"
    ) -> Box {
        Box(
            id: name, name: name, frame: CGRect(x: 0, y: 0, width: width, height: height),
            style: BoxStyle(
                fontName: font, fontSize: size, margins: margins, defaultTabInterval: 84, shrinksTextToFit: shrinks
            )
        )
    }

    private static let bibleVerse = box(width: 1826.44, height: 676.33, size: 90)
    private static let bibleVerseMain = box(width: 1862.4, height: 457.56, size: 75, name: "bibleVerse_main")

    /// `count` one-word lines of made-up words.
    private static func lines(_ count: Int) -> BoxText {
        let words = ["Lorem", "ipsum", "dolor", "sitam", "consec", "adipis", "elitra", "seddo", "eiusm"]
        return BoxText(plain: (0..<count).map { words[$0 % words.count] }.joined(separator: "\n"))
    }

    private static let sentence = BoxText(plain: "Lorem ipsum dolor sit amet consectetur adipiscing elit sed do")

    /// A box one line high at 90 pt (a line is 107.5 pt, two are 215), as wide as `width`.
    private static func oneLineBox(width: Double, margins: BoxStyle.Margins = .zero) -> Box {
        box(width: width, height: 150, size: 90, margins: margins)
    }

    /// The narrowest whole-point width of `oneLineBox` in which `sentence` still fits on one line.
    /// One point less and it wraps: its fit rests on its last point of width.
    private func boundaryWidth() throws -> Double {
        var tooNarrow = 100.0, fits = 10_000.0
        #expect(try measurer.measure(Self.sentence, in: Self.oneLineBox(width: fits)).fits)
        #expect(try !measurer.measure(Self.sentence, in: Self.oneLineBox(width: tooNarrow)).fits)
        while fits - tooNarrow > 1 {
            let middle = ((tooNarrow + fits) / 2).rounded(.down)
            if try measurer.measure(Self.sentence, in: Self.oneLineBox(width: middle)).fits {
                fits = middle
            } else {
                tooNarrow = middle
            }
        }
        return fits
    }

    @Test func sixLinesFitAt90ptAndSevenDoNot() throws {
        let six = try measurer.measure(Self.lines(6), in: Self.bibleVerse)
        let seven = try measurer.measure(Self.lines(7), in: Self.bibleVerse)

        #expect(six.lines == 6)
        #expect(six.fits)
        #expect(seven.lines == 7)
        #expect(!seven.fits)
    }

    @Test func fiveLinesFitAt75ptAndSixDoNot() throws {
        let five = try measurer.measure(Self.lines(5), in: Self.bibleVerseMain)
        let six = try measurer.measure(Self.lines(6), in: Self.bibleVerseMain)

        #expect(five.lines == 5)
        #expect(five.fits)
        #expect(six.lines == 6)
        #expect(!six.fits)
    }

    @Test func lineHeightIsTextKitsDefault() throws {
        // docs/research/2026-12-07-fit-oracle-round-2.md: 107.5 pt a line at 90 pt, 89.1 at 75 pt.
        let six = try measurer.measure(Self.lines(6), in: Self.bibleVerse)
        let one = try measurer.measure(Self.lines(1), in: Self.bibleVerseMain)

        #expect(abs(six.height - 645.1) <= 0.5, "six lines at 90 pt: \(six.height)")
        #expect(abs(one.height - 89.1) <= 0.5, "one line at 75 pt: \(one.height)")
    }

    @Test func longTextWraps() throws {
        let long = BoxText(plain: Array(repeating: "Lorem ipsum dolor sit amet consectetur", count: 4).joined(separator: " "))

        #expect(try measurer.measure(long, in: Self.bibleVerse).lines > 1)
    }

    @Test func verseNumbersAreMeasuredSmall() throws {
        let text = BoxText((100..<140).map { Segment(text: "ab", verseNumber: $0) })
        let style = Self.bibleVerse.style

        let measured = try measurer.measure(text, in: Self.bibleVerse)
        // The written string carries the numbers at full size: wider, so more lines.
        let written = Self.lineCount(try Styler.writtenString(for: text, style: style), width: Self.bibleVerse.frame.width - 2)
        let drawn = Self.lineCount(try Styler.drawnString(for: text, style: style), width: Self.bibleVerse.frame.width - 2)

        #expect(measured.lines == drawn)
        #expect(measured.lines < written, "measured \(measured.lines) lines, written string \(written)")
    }

    @Test func marginsNarrowTheContainerAndTheHeight() throws {
        let width = try boundaryWidth()
        #expect(try measurer.measure(Self.sentence, in: Self.oneLineBox(width: width)).fits)
        let sides = BoxStyle.Margins(top: 0, left: 1, bottom: 0, right: 0)
        #expect(try !measurer.measure(Self.sentence, in: Self.oneLineBox(width: width, margins: sides)).fits)

        let topAndBottom = BoxStyle.Margins(top: 20, left: 0, bottom: 20, right: 0)
        var box = Self.bibleVerse
        box.style.margins = topAndBottom
        #expect(try measurer.measure(Self.lines(6), in: Self.bibleVerse).fits)
        #expect(try !measurer.measure(Self.lines(6), in: box).fits, "636.3 pt left for 645.1 pt of text")
    }

    @Test func shrinkingBoxAlwaysFits() throws {
        let box = Self.box(width: 1826.44, height: 676.33, size: 90, shrinks: true)
        let fit = try measurer.measure(Self.lines(20), in: box)

        #expect(fit.lines == 20)
        #expect(fit.fits)
        #expect(!fit.tight)
    }

    @Test func emptyTextFits() throws {
        #expect(try measurer.measure(.empty, in: Self.bibleVerse) == Fit(height: 0, lines: 0, fits: true, tight: false))
    }

    @Test func missingFontThrows() {
        let box = Self.box(width: 500, height: 500, size: 90, font: "NoSuchFont-Regular")

        #expect(throws: StylerError.fontNotFound("NoSuchFont-Regular")) {
            try measurer.measure(Self.sentence, in: box)
        }
        #expect(throws: StylerError.fontNotFound("NoSuchFont-Regular")) {
            try measurer.measure(.empty, in: box)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func aWordWiderThanTheBoxDoesNotHang() throws {
        let word = BoxText(plain: String(repeating: "m", count: 40))

        let fit = try measurer.measure(word, in: Self.box(width: 200, height: 1000, size: 90))
        #expect(fit.lines > 1)
        // Narrower than the width margin: no room at all.
        let none = try measurer.measure(word, in: Self.box(width: 1, height: 1000, size: 90))
        #expect(!none.fits)
    }

    @Test func tightWhenTheLastFourPointsDecide() throws {
        let width = try boundaryWidth()

        let atTheEdge = try measurer.measure(Self.sentence, in: Self.oneLineBox(width: width))
        #expect(atTheEdge.fits)
        #expect(atTheEdge.tight)
        let roomy = try measurer.measure(Self.sentence, in: Self.oneLineBox(width: width + 10))
        #expect(roomy.fits)
        #expect(!roomy.tight)
    }

    @Test func modelMarginsAreUsed() throws {
        let width = try boundaryWidth()

        let wider = TextKitMeasurer(model: .init(widthMargin: 3))
        #expect(try !wider.measure(Self.sentence, in: Self.oneLineBox(width: width)).fits)
        let cautious = TextKitMeasurer(model: .init(tightMargin: 20))
        let fit = try cautious.measure(Self.sentence, in: Self.oneLineBox(width: width + 10))
        #expect(fit.fits)
        #expect(fit.tight)
    }

    /// TextKit's line count for `string`, laid out as the measurer's model says.
    private static func lineCount(_ string: NSAttributedString, width: Double) -> Int {
        let storage = NSTextStorage(attributedString: string)
        let layoutManager = NSLayoutManager()
        storage.addLayoutManager(layoutManager)
        let container = NSTextContainer(size: NSSize(width: width, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        layoutManager.addTextContainer(container)
        var lines = 0
        layoutManager.enumerateLineFragments(forGlyphRange: layoutManager.glyphRange(for: container)) { _, _, _, _, _ in
            lines += 1
        }
        return lines
    }
}
