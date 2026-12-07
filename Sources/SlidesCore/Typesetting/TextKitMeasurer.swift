import AppKit

/// Measures the styler's drawn string with TextKit, as ProPresenter wraps it (SPL-6), and lays
/// it out for the preview: one layout serves both (`layout(_:in:)`).
///
/// The container is the box's width less its margins and `model.widthMargin`, with no line
/// fragment padding and no height limit. The text fits when its height is at most the box's
/// height less its margins, or always when the box shrinks its text. It is tight when it fits
/// but wouldn't with `model.tightMargin` less width. Verse numbers come from the styler at
/// `Styler.verseNumberScale`. The numbers and their evidence:
/// docs/research/2026-12-07-fit-oracle-round-2.md.
public struct TextKitMeasurer: Measurer {
    /// The margins of the fit model, in points.
    public struct Model: Equatable, Sendable {
        /// Taken off the container's width: errors then fall on the side of splitting early.
        public var widthMargin: Double
        /// A fit is tight when it wouldn't survive this much less width again.
        public var tightMargin: Double

        public init(widthMargin: Double = 2, tightMargin: Double = 4) {
            self.widthMargin = widthMargin
            self.tightMargin = tightMargin
        }
    }

    public let model: Model

    public init(model: Model = Model()) {
        self.model = model
    }

    public func measure(_ text: BoxText, in box: Box) throws(StylerError) -> Fit {
        try typeset(text, in: box).fit
    }

    /// The box's text laid out at full size in the measurer's container, placed in the box by
    /// its margins, alignment and vertical alignment: the very layout `measure` reads its `Fit`
    /// from, with its lines and glyphs read out for drawing.
    public func layout(_ text: BoxText, in box: Box) throws(StylerError) -> TextLayout {
        let measured = try typeset(text, in: box)
        guard let typeset = measured.typeset else { return TextLayout(empty: measured.string) }
        let style = box.style

        // The container is `widthMargin` narrower than the box's text area: it sits at the
        // alignment's own edge (centered between both edges for centered text).
        let horizontal: Double = switch style.alignment {
        case .left, .justified: 0
        case .center: 0.5
        case .right: 1
        }
        let vertical: Double = switch style.verticalAlignment {
        case .top: 0
        case .middle: 0.5
        case .bottom: 1
        }
        let origin = CGPoint(
            x: style.margins.left + model.widthMargin * horizontal,
            y: style.margins.top + (measured.available - typeset.height) * vertical
        )
        let raise = text.segments.contains { $0.verseNumber != nil } ? try Self.verseNumberRaise(style: style) : 0
        return TextLayout(
            string: measured.string, fit: measured.fit, layoutManager: typeset.layoutManager,
            container: typeset.container, origin: origin, verseNumberRaise: raise
        )
    }

    /// The styler's drawn string laid out in the measurer's container, and its `Fit`: what both
    /// `measure` and `layout` start from. No layout for an empty string.
    private func typeset(
        _ text: BoxText, in box: Box
    ) throws(StylerError) -> (string: NSAttributedString, typeset: Typeset?, fit: Fit, available: Double) {
        let style = box.style
        let string = try Styler.drawnString(for: text, style: style)
        let available = box.frame.height - style.margins.top - style.margins.bottom
        guard string.length > 0 else {
            return (string, nil, Fit(height: 0, lines: 0, fits: true, tight: false), available)
        }

        let width = box.frame.width - style.margins.left - style.margins.right - model.widthMargin
        let typeset = Typeset(string, width: width)
        let fits = style.shrinksTextToFit || typeset.height <= available
        let tight = fits && !style.shrinksTextToFit
            && Typeset(string, width: width - model.tightMargin).height > available
        return (string, typeset, Fit(height: typeset.height, lines: typeset.lines, fits: fits, tight: tight), available)
    }

    /// TextKit 1, built per call: the used height and the number of line fragments. A word
    /// wider than the container is broken between letters, as TextKit does. A text ending in a
    /// line break has an empty last line (TextKit's extra line fragment), counted in both.
    private struct Typeset {
        // The storage owns the layout manager, which doesn't keep its storage alive.
        let storage: NSTextStorage
        let layoutManager = NSLayoutManager()
        let container: NSTextContainer
        let height: Double
        let lines: Int

        init(_ string: NSAttributedString, width: Double) {
            storage = NSTextStorage(attributedString: string)
            storage.addLayoutManager(layoutManager)
            // TextKit reads a zero width as no wrapping at all; a box with no room gets one letter a line.
            container = NSTextContainer(size: NSSize(width: max(width, 1), height: .greatestFiniteMagnitude))
            container.lineFragmentPadding = 0
            layoutManager.addTextContainer(container)
            var lines = 0
            layoutManager.enumerateLineFragments(forGlyphRange: layoutManager.glyphRange(for: container)) { _, _, _, _, _ in
                lines += 1
            }
            if layoutManager.extraLineFragmentTextContainer != nil { lines += 1 }
            self.lines = lines
            height = layoutManager.usedRect(for: container).height
        }
    }

    /// How far ProPresenter's written verse number sits above the line's baseline: TextKit's raise
    /// of the styler's written superscript (full size, `NSSuperScript` 1) in this style, read off
    /// a one-number written string. Drawing only; the measured layout has no raise.
    private static func verseNumberRaise(style: BoxStyle) throws(StylerError) -> Double {
        let probe = BoxText([BoxText.Segment(text: "x", verseNumber: 1)])
        let typeset = Typeset(try Styler.writtenString(for: probe, style: style), width: .greatestFiniteMagnitude)
        let layoutManager = typeset.layoutManager
        return layoutManager.location(forGlyphAt: 1).y - layoutManager.location(forGlyphAt: 0).y
    }
}
