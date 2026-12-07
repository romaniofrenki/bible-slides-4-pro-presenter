import AppKit

/// A box's text laid out at full size in the measurer's container (`TextKitMeasurer.layout`):
/// what is measured, and what the preview draws. Coordinates are the box's: origin at its top
/// left, y down, in points. Every line is there, also those below the box when the text overflows.
///
/// `@unchecked Sendable`: it holds no TextKit object, only values read out of the layout, and
/// every stored property is a `let`; the attributed string, fonts and colors are never mutated.
public struct TextLayout: @unchecked Sendable {
    /// One line fragment of the layout.
    public struct Line: Equatable, Sendable {
        /// UTF-16 offsets into `string`. A text ending in a line break ends in an empty line.
        public let range: Range<Int>
        /// Where the line's text sits in the box: its used width and the line's height.
        public let rect: CGRect
        /// The y of the line's baseline in the box.
        public let baseline: Double
    }

    public let lines: [Line]
    public let fit: Fit
    /// The styler's drawn string (`Styler.drawnString`), as an immutable copy.
    public let string: NSAttributedString

    /// The glyphs as laid out, in runs of one font, color and kind, each run within one line.
    let runs: [GlyphRun]
    /// How far `draw` raises a verse number's glyphs: TextKit's raise of the written string's
    /// superscript number (`Styler.writtenString`), in points. 0 when the text has no number.
    let verseNumberRaise: Double

    struct GlyphRun {
        let font: CTFont
        let color: CGColor
        let glyphs: [CGGlyph]
        /// Each glyph's baseline origin in the box.
        var positions: [CGPoint]
        let isVerseNumber: Bool
    }

    /// The runs as `draw` draws them: verse numbers moved up by `verseNumberRaise`, nothing else moved.
    var drawnRuns: [GlyphRun] {
        runs.map { run in
            guard run.isVerseNumber else { return run }
            var raised = run
            raised.positions = run.positions.map { CGPoint(x: $0.x, y: $0.y - verseNumberRaise) }
            return raised
        }
    }

    /// Draws the laid-out text into `context`, whose user space is the box's (top left at the
    /// origin, y down, in points; scale it to draw smaller). Verse numbers are drawn raised; no
    /// line break or glyph x position differs from the layout.
    public func draw(in context: CGContext) {
        // The text matrix is not part of the graphics state: it is put back by hand.
        let textMatrix = context.textMatrix
        context.saveGState()
        defer {
            context.restoreGState()
            context.textMatrix = textMatrix
        }
        // Glyphs are drawn y up: flip once, and each baseline origin with it.
        context.scaleBy(x: 1, y: -1)
        context.textMatrix = .identity
        for run in drawnRuns {
            context.setFillColor(run.color)
            CTFontDrawGlyphs(run.font, run.glyphs, run.positions.map { CGPoint(x: $0.x, y: -$0.y) }, run.glyphs.count, context)
        }
    }
}

extension TextLayout {
    /// The layout of an empty string: no lines.
    init(empty string: NSAttributedString) {
        self.lines = []
        self.fit = Fit(height: 0, lines: 0, fits: true, tight: false)
        self.string = NSAttributedString(attributedString: string)
        self.runs = []
        self.verseNumberRaise = 0
    }

    /// Reads the lines and glyphs out of a finished TextKit layout. `origin` is the container's
    /// top left in the box.
    init(
        string: NSAttributedString, fit: Fit, layoutManager: NSLayoutManager, container: NSTextContainer,
        origin: CGPoint, verseNumberRaise: Double
    ) {
        // The storage, not `string`: TextKit puts a fallback font where the box's font lacks a letter.
        let storage = layoutManager.textStorage ?? NSTextStorage(attributedString: string)
        var lines: [Line] = []
        var runs: [GlyphRun] = []
        layoutManager.enumerateLineFragments(forGlyphRange: layoutManager.glyphRange(for: container)) {
            fragment, used, _, glyphRange, _ in
            let characters = layoutManager.characterRange(forGlyphRange: glyphRange, actualGlyphRange: nil)
            let top = origin.y + fragment.minY
            lines.append(Line(
                range: characters.location..<NSMaxRange(characters),
                rect: used.offsetBy(dx: origin.x, dy: origin.y),
                baseline: top + layoutManager.location(forGlyphAt: glyphRange.location).y
            ))
            runs += Self.glyphRuns(
                in: glyphRange, layoutManager: layoutManager, storage: storage,
                lineOrigin: CGPoint(x: origin.x + fragment.minX, y: top)
            )
        }
        if layoutManager.extraLineFragmentTextContainer != nil, let last = lines.last {
            let used = layoutManager.extraLineFragmentUsedRect.offsetBy(dx: origin.x, dy: origin.y)
            let end = string.length
            lines.append(Line(range: end..<end, rect: used, baseline: used.minY + last.baseline - last.rect.minY))
        }
        self.lines = lines
        self.fit = fit
        self.string = NSAttributedString(attributedString: string)
        self.runs = runs
        self.verseNumberRaise = runs.contains(where: \.isVerseNumber) ? verseNumberRaise : 0
    }

    /// The drawable glyphs of one line, grouped by attribute run.
    private static func glyphRuns(
        in glyphRange: NSRange, layoutManager: NSLayoutManager, storage: NSTextStorage, lineOrigin: CGPoint
    ) -> [GlyphRun] {
        var runs: [GlyphRun] = []
        var attributeRange = NSRange(location: NSNotFound, length: 0)
        var attributes: [NSAttributedString.Key: Any] = [:]
        var glyphs: [CGGlyph] = [], positions: [CGPoint] = []

        func close() {
            guard !glyphs.isEmpty, let font = attributes[.font] as? NSFont else { return }
            let color = (attributes[.foregroundColor] as? NSColor)?.cgColor ?? CGColor(gray: 0, alpha: 1)
            runs.append(GlyphRun(
                font: font as CTFont, color: color, glyphs: glyphs, positions: positions,
                isVerseNumber: attributes[.verseNumber] != nil
            ))
            glyphs = []
            positions = []
        }

        for index in glyphRange.location..<NSMaxRange(glyphRange) {
            let property = layoutManager.propertyForGlyph(at: index)
            if property.contains(.null) || property.contains(.controlCharacter) { continue }
            let character = layoutManager.characterIndexForGlyph(at: index)
            if !NSLocationInRange(character, attributeRange) {
                close()
                attributes = storage.attributes(at: character, effectiveRange: &attributeRange)
            }
            let location = layoutManager.location(forGlyphAt: index)
            glyphs.append(layoutManager.cgGlyph(at: index))
            positions.append(CGPoint(x: lineOrigin.x + location.x, y: lineOrigin.y + location.y))
        }
        close()
        return runs
    }
}
