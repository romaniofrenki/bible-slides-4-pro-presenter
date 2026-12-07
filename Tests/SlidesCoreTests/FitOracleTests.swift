import AppKit
import Foundation
import SlidesCore
import Testing
import TestSupport

/// `FitOracle` over made-up oracle files (made-up words, RTF written by the styler as
/// ProPresenter stores it): reading, cutting at verse numbers, sequences and split points.
@Suite("Fit oracle")
struct FitOracleTests {
    private static let style = BoxStyle(fontName: "HelveticaNeue", fontSize: 90, defaultTabInterval: 84)

    @Test func readsBoxesAndCutsTheRTFAtVerseNumbers() throws {
        let text = BoxText([.init(text: "alpha beta"), .init(text: "gamma", verseNumber: 2), .init(text: "delta", verseNumber: 3)])
        let data = try Self.file([
            ["group": "Madeup 1:1-3", "gi": 4, "cue": 7, "label": "Madeup 1:1-3", "name": "bibleVerse", "w": 1000, "h": 200,
             "pt": 75, "margins": ["top": 1, "left": 2, "bottom": 3, "right": 4], "rtf": try Self.rtf(text, alignment: .right)],
            ["group": "Madeup 1:1-3", "name": "bibleVerse", "w": 1000, "h": 200, "rtf": try Self.rtf(BoxText(plain: "x"))],
        ])

        let boxes = try FitOracle.boxes(in: data, file: "made-up")

        let box = boxes[0]
        #expect(box.text == text)
        #expect((box.file, box.group, box.groupIndex, box.cue, box.label, box.name) == ("made-up", "Madeup 1:1-3", 4, 7, "Madeup 1:1-3", "bibleVerse"))
        #expect(box.box == Box(id: "bibleVerse", name: "bibleVerse", frame: CGRect(x: 0, y: 0, width: 1000, height: 200),
                               style: BoxStyle(fontName: "HelveticaNeue", fontSize: 75, alignment: .right,
                                               margins: .init(top: 1, left: 2, bottom: 3, right: 4), defaultTabInterval: 84)))
        // Round 1's form: no pt (the RTF's largest font), no margins, no gi, cue or label.
        #expect(boxes[1].fontSize == 90 && boxes[1].margins == .zero && boxes[1].groupIndex == nil && boxes[1].label == "")
    }

    @Test func sequencesLeaveOutOurOwnGroupsAndRepeats() throws {
        let one = BoxText([.init(text: "alpha", verseNumber: 1)])
        let first = try FitOracle.boxes(in: Self.file([
            Self.entry("Madeup 1:1", gi: 0, one), Self.entry("Madeup 1:1", gi: 0, one, name: "Reference"),
            Self.entry("Иоанна 3:16-17", gi: 1, one),
        ]), file: "a")
        let second = try FitOracle.boxes(in: Self.file([
            Self.entry("Madeup 1:1", gi: 3, one), Self.entry("Madeup 2:1", gi: 4, one),
        ]), file: "b")

        let sequences = FitOracle.sequences(first + second, named: FitOracle.verseBoxNames)

        #expect(sequences.map { "\($0[0].file) \($0[0].group) \($0[0].name)" } == ["a Madeup 1:1 bibleVerse", "b Madeup 2:1 bibleVerse"])
    }

    @Test func splitPointsAndWhatIsWrongWithThem() throws {
        // 2 lines of 10 characters.
        let measurer = FakeMeasurer(charactersPerLine: 10, linesPerBox: 2)
        let boxes = try FitOracle.boxes(in: Self.file([
            Self.entry("A", gi: 0, BoxText([.init(text: "alpha beta gamma", verseNumber: 1)])),     // 17: fits, 23 with "delta"
            Self.entry("A", gi: 0, BoxText([.init(text: "delta epsilon"), .init(text: "zeta", verseNumber: 2)])),
            Self.entry("A", gi: 0, BoxText([.init(text: "eta", verseNumber: 3)])),                   // starts with a number
            Self.entry("B", gi: 1, BoxText([.init(text: "ab cd", verseNumber: 1)])),                 // 6, and 9 with "ef"
            Self.entry("B", gi: 1, BoxText([.init(text: "ef gh")])),
            Self.entry("C", gi: 2, BoxText([.init(text: "abcdefghij klmnopqrst uvw", verseNumber: 1)])), // 26: overflows
            Self.entry("C", gi: 2, BoxText([.init(text: "xyz")])),
        ]), file: "f")

        let points = try FitOracle.sequences(boxes, named: FitOracle.verseBoxNames)
            .flatMap { try FitOracle.splitPoints(in: $0, measurer: measurer) }

        #expect(points.map(\.group) == ["A", "B", "C"])
        #expect(points.map(\.slideIndex) == [0, 0, 0])
        #expect(points.map(\.problem) == [nil, .fitsWithTheNextWord, .overflows])
        #expect(points[0].fit.lines == 2 && points[0].withNextWord?.lines == 3 && points[0].room == 200)
    }

    private static func entry(_ group: String, gi: Int, _ text: BoxText, name: String = "bibleVerse") throws -> [String: Any] {
        ["group": group, "gi": gi, "name": name, "w": 1000, "h": 200, "pt": 90, "rtf": try rtf(text)]
    }

    private static func file(_ entries: [[String: Any]]) throws -> Data {
        try JSONSerialization.data(withJSONObject: entries)
    }

    /// The text as ProPresenter stores it: verse numbers as superscripts.
    private static func rtf(_ text: BoxText, alignment: BoxStyle.Alignment = .left) throws -> String {
        var style = style
        style.alignment = alignment
        let string = try Styler.writtenString(for: text, style: style)
        let data = try string.data(from: NSRange(location: 0, length: string.length),
                                   documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf])
        return String(decoding: data, as: UTF8.self)
    }
}
