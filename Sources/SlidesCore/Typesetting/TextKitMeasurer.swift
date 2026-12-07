import AppKit

/// Measures the styler's drawn string with TextKit, as ProPresenter wraps it (SPL-6).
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
        let style = box.style
        let string = try Styler.drawnString(for: text, style: style)
        guard string.length > 0 else { return Fit(height: 0, lines: 0, fits: true, tight: false) }

        let width = box.frame.width - style.margins.left - style.margins.right - model.widthMargin
        let available = box.frame.height - style.margins.top - style.margins.bottom
        let (height, lines) = Self.layout(string, width: width)
        let fits = style.shrinksTextToFit || height <= available
        let tight = fits && !style.shrinksTextToFit
            && Self.layout(string, width: width - model.tightMargin).height > available
        return Fit(height: height, lines: lines, fits: fits, tight: tight)
    }

    /// TextKit 1, built per call: the used height and the number of line fragments. A word
    /// wider than the container is broken between letters, as TextKit does. A text ending in a
    /// line break has an empty last line (TextKit's extra line fragment), counted in both.
    private static func layout(_ string: NSAttributedString, width: Double) -> (height: Double, lines: Int) {
        let storage = NSTextStorage(attributedString: string)
        let layoutManager = NSLayoutManager()
        storage.addLayoutManager(layoutManager)
        // TextKit reads a zero width as no wrapping at all; a box with no room gets one letter a line.
        let container = NSTextContainer(size: NSSize(width: max(width, 1), height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        layoutManager.addTextContainer(container)
        var lines = 0
        layoutManager.enumerateLineFragments(forGlyphRange: layoutManager.glyphRange(for: container)) { _, _, _, _, _ in
            lines += 1
        }
        if layoutManager.extraLineFragmentTextContainer != nil { lines += 1 }
        return (layoutManager.usedRect(for: container).height, lines)
    }
}
