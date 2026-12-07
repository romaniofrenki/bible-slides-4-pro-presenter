import SlidesCore

/// A measurer without fonts, for tests of what uses a measurer (the planner). A segment's
/// drawn length is its text's character count plus the digits of its verse number; segments
/// are joined by one space. Lines are that length over `charactersPerLine`, rounded up; the
/// height is the line count; it fits when the lines are at most `linesPerBox`. Never tight.
/// A limit below 1 counts as 1.
public struct FakeMeasurer: Measurer {
    public typealias Limits = (charactersPerLine: Int, linesPerBox: Int)

    private let limits: Limits
    private let perBoxName: [String: Limits]

    /// `perBoxName` gives other limits to the boxes with those names.
    public init(charactersPerLine: Int, linesPerBox: Int, perBoxName: [String: Limits] = [:]) {
        limits = (charactersPerLine, linesPerBox)
        self.perBoxName = perBoxName
    }

    public func measure(_ text: BoxText, in box: Box) throws(StylerError) -> Fit {
        let given = perBoxName[box.name] ?? limits
        let limits = (charactersPerLine: max(given.charactersPerLine, 1), linesPerBox: max(given.linesPerBox, 1))
        let drawn = text.segments.filter { !$0.text.isEmpty || $0.verseNumber != nil }
        let length = drawn.map { $0.text.count + ($0.verseNumber.map { String($0).count } ?? 0) }.reduce(0, +)
            + max(drawn.count - 1, 0)
        let lines = (length + limits.charactersPerLine - 1) / limits.charactersPerLine
        return Fit(height: Double(lines), lines: lines, fits: lines <= limits.linesPerBox, tight: false)
    }
}
