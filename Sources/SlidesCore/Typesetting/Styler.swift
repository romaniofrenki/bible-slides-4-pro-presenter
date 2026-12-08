import AppKit

/// The one place that turns a box's content and style into attributed strings.
///
/// Both results join the segments into one paragraph: each segment's verse number (if any)
/// directly before its text, one space between segments (OUT-11), the space ending the earlier
/// segment's run. An empty `BoxText` gives the empty string, which Cocoa writes as the RTF
/// ProPresenter writes for an empty slot.
public enum Styler {
    /// The size of a drawn verse number, as a share of the box's font size (fit check, SPL-6).
    public static let verseNumberScale = 0.58

    /// The string as ProPresenter stores it: verse numbers as full-size superscripts
    /// (`NSSuperScript` 1), the text in its own case. Its RTF, written with no document
    /// attributes, is ProPresenter's own (docs/research/2026-12-07-rtf-through-nsattributedstring.md).
    public static func writtenString(for text: BoxText, style: BoxStyle) throws(StylerError) -> NSAttributedString {
        let base = try baseAttributes(for: style)
        var number = base
        number[.superscript] = 1
        return join(text, base: base, number: number, letters: { $0 })
    }

    /// The string as ProPresenter draws it, for measuring and previewing: verse numbers at
    /// `verseNumberScale` × the font size without superscript, and the box's capitalization
    /// applied to the letters. Each number's run carries `.verseNumber`, which TextKit ignores,
    /// so that `TextLayout` can draw it raised; each segment's runs carry `.segment`, its index in
    /// `text.segments`, so that `TextLayout` can say where it starts.
    public static func drawnString(for text: BoxText, style: BoxStyle) throws(StylerError) -> NSAttributedString {
        let base = try baseAttributes(for: style)
        var number = try baseAttributes(for: style, fontSize: style.fontSize * verseNumberScale)
        number[.verseNumber] = true
        return join(text, base: base, number: number, letters: capitalize(style.capitalization), marksSegments: true)
    }

    // MARK: - Building

    private typealias Attributes = [NSAttributedString.Key: Any]

    private static func join(
        _ text: BoxText, base: Attributes, number: Attributes, letters: (String) -> String, marksSegments: Bool = false
    ) -> NSAttributedString {
        let result = NSMutableAttributedString()
        // A segment with neither text nor number adds nothing, not even a space.
        let segments = text.segments.enumerated().filter { !$0.element.text.isEmpty || $0.element.verseNumber != nil }
        for (place, (index, segment)) in segments.enumerated() {
            let start = result.length
            if let verseNumber = segment.verseNumber {
                result.append(NSAttributedString(string: String(verseNumber), attributes: number))
            }
            let isLast = place == segments.count - 1
            result.append(NSAttributedString(string: letters(segment.text) + (isLast ? "" : " "), attributes: base))
            if marksSegments {
                result.addAttribute(.segment, value: index, range: NSRange(location: start, length: result.length - start))
            }
        }
        return result
    }

    /// Font, sRGB color and paragraph style from the box (the RTF note's recipe). Kerning and
    /// line spacing are added only when the box sets them, so a box that doesn't writes the
    /// recipe's bytes exactly; ProPresenter writes them into RTF when set (same note).
    private static func baseAttributes(
        for style: BoxStyle, fontSize: Double? = nil
    ) throws(StylerError) -> Attributes {
        guard let font = NSFont(name: style.fontName, size: fontSize ?? style.fontSize) else {
            throw .fontNotFound(style.fontName)
        }
        let color = style.textColor
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment(style.alignment)
        paragraph.tabStops = []
        paragraph.defaultTabInterval = style.defaultTabInterval
        paragraph.tighteningFactorForTruncation = 0
        if style.lineHeightMultiple != 1 { paragraph.lineHeightMultiple = style.lineHeightMultiple }
        if style.lineSpacing != 0 { paragraph.lineSpacing = style.lineSpacing }
        if style.paragraphSpacingBefore != 0 { paragraph.paragraphSpacingBefore = style.paragraphSpacingBefore }
        if style.paragraphSpacingAfter != 0 { paragraph.paragraphSpacing = style.paragraphSpacingAfter }

        var attributes: Attributes = [
            .font: font,
            .foregroundColor: NSColor(srgbRed: color.red, green: color.green, blue: color.blue, alpha: color.alpha),
            .paragraphStyle: paragraph,
        ]
        if style.kerning != 0 { attributes[.kern] = style.kerning }
        return attributes
    }

    /// `.left`, not `.natural`: both write the same RTF, and `.left` is what that RTF reads back as.
    private static func alignment(_ alignment: BoxStyle.Alignment) -> NSTextAlignment {
        switch alignment {
        case .left: .left
        case .center: .center
        case .right: .right
        case .justified: .justified
        }
    }

    /// All caps is exact. Small caps are approximated as full-size capitals, and title case as
    /// start case (the first letter of every word raised, small words too, the other letters as
    /// typed); both err towards wider text, which makes the fit check cautious rather than optimistic.
    private static func capitalize(_ capitalization: BoxStyle.Capitalization) -> (String) -> String {
        switch capitalization {
        case .none: { $0 }
        case .allCaps, .smallCaps: { $0.uppercased() }
        case .titleCase, .startCase: raisingFirstLetters
        }
    }

    /// Raises the first letter of each word and leaves every other letter as typed. Foundation's
    /// `capitalized` would lower the rest ("LORD" → "Lord") and draw the text narrower.
    private static func raisingFirstLetters(_ text: String) -> String {
        var wordStarts = Set<String.Index>()
        text.enumerateSubstrings(in: text.startIndex..., options: [.byWords, .substringNotRequired]) { _, range, _, _ in
            wordStarts.insert(range.lowerBound)
        }
        var result = ""
        for index in text.indices {
            result += wordStarts.contains(index) ? text[index].uppercased() : String(text[index])
        }
        return result
    }
}

extension NSAttributedString.Key {
    /// Marks a verse number's run in the drawn string. Not a layout attribute: it changes no line.
    static let verseNumber = NSAttributedString.Key("SlidesCore.verseNumber")
    /// Marks a segment's runs in the drawn string with its index in the box text's segments. Not a
    /// layout attribute either.
    static let segment = NSAttributedString.Key("SlidesCore.segment")
}

public enum StylerError: ExplainedError, Equatable {
    /// The box's font is not installed. No fallback font: the fit would be measured wrong.
    case fontNotFound(String)

    /// The font alone, for a run that reads no theme file.
    public var sentence: String {
        switch self {
        case .fontNotFound(let font): "the font \"\(font)\" is not installed on this Mac"
        }
    }

    public func sentence(themeFile: String) -> String {
        switch self {
        case .fontNotFound(let font): "the font \"\(font)\" of \(Explanation.themeFile(themeFile)) is not installed on this Mac"
        }
    }
}
