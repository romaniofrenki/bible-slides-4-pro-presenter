import AppKit
import SlidesCore
import Testing

/// The fit numbers pinned: every `Fit` below was computed by the measurer as it was before it
/// measured through `TextLayout` (main at E06-T05's start), over made-up texts in a spread of
/// boxes. Heights are exact (Swift prints a `Double` so that it reads back bit for bit), so any
/// change to the measurer's numbers, by a hair, fails here.
@Suite("Measurer, pinned numbers")
struct MeasurerPinTests {
    typealias Segment = BoxText.Segment

    static let texts: [String: BoxText] = [
        "sentence": BoxText(plain: "Lorem ipsum dolor sit amet consectetur adipiscing elit sed do"),
        "paragraph": BoxText(plain: Array(repeating: "Lorem ipsum dolor sit amet, consectetur adipiscing elit.", count: 5)
            .joined(separator: " ")),
        "sevenLines": BoxText(plain: ["Lorem", "ipsum", "dolor", "sitam", "consec", "adipis", "elitra"].joined(separator: "\n")),
        "numbered": BoxText((1...12).map { Segment(text: "lorem ipsum dolor sit", verseNumber: $0) }),
        "bigNumbers": BoxText((118...126).map { Segment(text: "amet elit", verseNumber: $0) }),
        "trailingBreak": BoxText(plain: "Lorem ipsum\n"),
        "longWord": BoxText(plain: String(repeating: "m", count: 40)),
        "cyrillic": BoxText([Segment(text: "Абвгд ежзик лмноп рстуф хцчшщ", verseNumber: 7), Segment(text: "Эюяаб вгдеж", verseNumber: 8)]),
        "spaces": BoxText(plain: "   "),
        "empty": .empty,
    ]

    static func box(
        width: Double, height: Double, size: Double = 90, font: String = "HelveticaNeue",
        alignment: BoxStyle.Alignment = .left, vertical: BoxStyle.VerticalAlignment = .top,
        margins: BoxStyle.Margins = .zero, shrinks: Bool = false,
        configure: (inout BoxStyle) -> Void = { _ in }
    ) -> Box {
        var style = BoxStyle(
            fontName: font, fontSize: size, alignment: alignment, verticalAlignment: vertical,
            margins: margins, defaultTabInterval: 84, shrinksTextToFit: shrinks
        )
        configure(&style)
        return Box(id: "b", name: "b", frame: CGRect(x: 10, y: 20, width: width, height: height), style: style)
    }

    static let boxes: [String: Box] = [
        "verse90": box(width: 1826.44, height: 676.33),
        "main75": box(width: 1862.4, height: 457.56, size: 75),
        "center": box(width: 1826.44, height: 676.33, alignment: .center, vertical: .middle),
        "right": box(width: 1400, height: 676.33, alignment: .right, vertical: .bottom),
        "justified": box(width: 1300, height: 900, alignment: .justified),
        "margins": box(width: 1500, height: 700, margins: .init(top: 13, left: 27, bottom: 31, right: 19)),
        "small": box(width: 420, height: 200, size: 60),
        "noRoom": box(width: 1, height: 1000),
        "shrinks": box(width: 900, height: 300, shrinks: true),
        "georgia": box(width: 1200, height: 600, size: 64, font: "Georgia"),
        "styled": box(width: 1600, height: 800, size: 70) {
            $0.capitalization = .allCaps
            $0.lineSpacing = 6
            $0.lineHeightMultiple = 1.15
            $0.paragraphSpacingBefore = 4
            $0.paragraphSpacingAfter = 9
            $0.kerning = 1.5
        },
        // `sentence` fits on one line from 2485 pt, tight up to 2488.
        "edge2484": box(width: 2484, height: 150),
        "edge2485": box(width: 2485, height: 150),
        "edge2488": box(width: 2488, height: 150),
        "edge2490": box(width: 2490, height: 150),
    ]

    /// Prints the table in the form below. Run it on the old measurer to make the table.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["PIN_TABLE"] != nil, "generator: PIN_TABLE=1 prints the table"))
    func printTable() throws {
        let measurer = TextKitMeasurer()
        var rows: [String] = []
        for textName in Self.texts.keys.sorted() {
            for boxName in Self.boxes.keys.sorted() {
                let fit = try measurer.measure(Self.texts[textName]!, in: Self.boxes[boxName]!)
                rows.append("(\"\(textName)\", \"\(boxName)\", \(fit.height), \(fit.lines), \(fit.fits), \(fit.tight)),")
            }
        }
        print("PIN-TABLE\n" + rows.joined(separator: "\n"))
    }

    @Test func measureGivesThePinnedNumbers() throws {
        let measurer = TextKitMeasurer()
        #expect(Self.pinned.count == Self.texts.count * Self.boxes.count)
        for (textName, boxName, height, lines, fits, tight) in Self.pinned {
            let text = try #require(Self.texts[textName]), box = try #require(Self.boxes[boxName])
            let fit = try measurer.measure(text, in: box)
            #expect(fit == Fit(height: height, lines: lines, fits: fits, tight: tight), "\(textName) in \(boxName)")
            #expect(fit.height.bitPattern == height.bitPattern, "\(textName) in \(boxName)")
        }
    }

    /// (text, box, height, lines, fits, tight), from `printTable` on main at E06-T05's start.
    static let pinned: [(String, String, Double, Int, Bool, Bool)] = [
        ("bigNumbers", "center", 322.5599670410156, 3, true, false),
        ("bigNumbers", "edge2484", 215.03997802734375, 2, false, false),
        ("bigNumbers", "edge2485", 215.03997802734375, 2, false, false),
        ("bigNumbers", "edge2488", 215.03997802734375, 2, false, false),
        ("bigNumbers", "edge2490", 215.03997802734375, 2, false, false),
        ("bigNumbers", "georgia", 219.0, 3, true, false),
        ("bigNumbers", "justified", 430.0799560546875, 4, true, false),
        ("bigNumbers", "main75", 178.19998168945312, 2, true, false),
        ("bigNumbers", "margins", 322.5599670410156, 3, true, false),
        ("bigNumbers", "noRoom", 9427.902236938477, 99, false, false),
        ("bigNumbers", "right", 322.5599670410156, 3, true, false),
        ("bigNumbers", "shrinks", 537.5999450683594, 5, true, false),
        ("bigNumbers", "small", 645.1199340820312, 9, false, false),
        ("bigNumbers", "styled", 296.8599914550781, 3, true, false),
        ("bigNumbers", "verse90", 322.5599670410156, 3, true, false),
        ("cyrillic", "center", 215.03997802734375, 2, true, false),
        ("cyrillic", "edge2484", 107.51998901367188, 1, true, false),
        ("cyrillic", "edge2485", 107.51998901367188, 1, true, false),
        ("cyrillic", "edge2488", 107.51998901367188, 1, true, false),
        ("cyrillic", "edge2490", 107.51998901367188, 1, true, false),
        ("cyrillic", "georgia", 146.0, 2, true, false),
        ("cyrillic", "justified", 215.03997802734375, 2, true, false),
        ("cyrillic", "main75", 89.09999084472656, 1, true, false),
        ("cyrillic", "margins", 215.03997802734375, 2, true, false),
        ("cyrillic", "noRoom", 3888.122802734375, 37, false, false),
        ("cyrillic", "right", 215.03997802734375, 2, true, false),
        ("cyrillic", "shrinks", 322.5599670410156, 3, true, false),
        ("cyrillic", "small", 286.719970703125, 4, false, false),
        ("cyrillic", "styled", 196.55999145507812, 2, true, false),
        ("cyrillic", "verse90", 215.03997802734375, 2, true, false),
        ("empty", "center", 0.0, 0, true, false),
        ("empty", "edge2484", 0.0, 0, true, false),
        ("empty", "edge2485", 0.0, 0, true, false),
        ("empty", "edge2488", 0.0, 0, true, false),
        ("empty", "edge2490", 0.0, 0, true, false),
        ("empty", "georgia", 0.0, 0, true, false),
        ("empty", "justified", 0.0, 0, true, false),
        ("empty", "main75", 0.0, 0, true, false),
        ("empty", "margins", 0.0, 0, true, false),
        ("empty", "noRoom", 0.0, 0, true, false),
        ("empty", "right", 0.0, 0, true, false),
        ("empty", "shrinks", 0.0, 0, true, false),
        ("empty", "small", 0.0, 0, true, false),
        ("empty", "styled", 0.0, 0, true, false),
        ("empty", "verse90", 0.0, 0, true, false),
        ("longWord", "center", 215.03997802734375, 2, true, false),
        ("longWord", "edge2484", 215.03997802734375, 2, false, false),
        ("longWord", "edge2485", 215.03997802734375, 2, false, false),
        ("longWord", "edge2488", 215.03997802734375, 2, false, false),
        ("longWord", "edge2490", 215.03997802734375, 2, false, false),
        ("longWord", "georgia", 146.0, 2, true, false),
        ("longWord", "justified", 322.5599670410156, 3, true, false),
        ("longWord", "main75", 178.19998168945312, 2, true, false),
        ("longWord", "margins", 322.5599670410156, 3, true, false),
        ("longWord", "noRoom", 4300.799560546875, 40, false, false),
        ("longWord", "right", 322.5599670410156, 3, true, false),
        ("longWord", "shrinks", 430.0799560546875, 4, true, false),
        ("longWord", "small", 358.39996337890625, 5, false, false),
        ("longWord", "styled", 196.55999145507812, 2, true, false),
        ("longWord", "verse90", 215.03997802734375, 2, true, false),
        ("numbered", "center", 752.6399230957031, 7, false, false),
        ("numbered", "edge2484", 537.5999450683594, 5, false, false),
        ("numbered", "edge2485", 537.5999450683594, 5, false, false),
        ("numbered", "edge2488", 537.5999450683594, 5, false, false),
        ("numbered", "edge2490", 537.5999450683594, 5, false, false),
        ("numbered", "georgia", 511.0, 7, true, false),
        ("numbered", "justified", 967.6799011230469, 9, false, false),
        ("numbered", "main75", 534.5999450683594, 6, false, false),
        ("numbered", "margins", 967.6799011230469, 9, false, false),
        ("numbered", "noRoom", 24161.24153137207, 231, false, false),
        ("numbered", "right", 967.6799011230469, 9, false, false),
        ("numbered", "shrinks", 1397.7598571777344, 13, true, false),
        ("numbered", "small", 1433.599853515625, 20, false, false),
        ("numbered", "styled", 798.359991455078, 8, true, false),
        ("numbered", "verse90", 752.6399230957031, 7, false, false),
        ("paragraph", "center", 752.6399230957031, 7, false, false),
        ("paragraph", "edge2484", 537.5999450683594, 5, false, false),
        ("paragraph", "edge2485", 537.5999450683594, 5, false, false),
        ("paragraph", "edge2488", 537.5999450683594, 5, false, false),
        ("paragraph", "edge2490", 537.5999450683594, 5, false, false),
        ("paragraph", "georgia", 584.0, 8, true, false),
        ("paragraph", "justified", 1075.1998901367188, 10, false, false),
        ("paragraph", "main75", 445.4999542236328, 5, true, true),
        ("paragraph", "margins", 967.6799011230469, 9, false, false),
        ("paragraph", "noRoom", 26342.39730834961, 245, false, false),
        ("paragraph", "right", 967.6799011230469, 9, false, false),
        ("paragraph", "shrinks", 1612.7998352050781, 15, true, false),
        ("paragraph", "small", 1433.599853515625, 20, false, false),
        ("paragraph", "styled", 898.6599914550779, 9, false, false),
        ("paragraph", "verse90", 752.6399230957031, 7, false, false),
        ("sentence", "center", 215.03997802734375, 2, true, false),
        ("sentence", "edge2484", 215.03997802734375, 2, false, false),
        ("sentence", "edge2485", 107.51998901367188, 1, true, true),
        ("sentence", "edge2488", 107.51998901367188, 1, true, true),
        ("sentence", "edge2490", 107.51998901367188, 1, true, false),
        ("sentence", "georgia", 146.0, 2, true, false),
        ("sentence", "justified", 322.5599670410156, 3, true, false),
        ("sentence", "main75", 178.19998168945312, 2, true, false),
        ("sentence", "margins", 215.03997802734375, 2, true, false),
        ("sentence", "noRoom", 5591.0394287109375, 52, false, false),
        ("sentence", "right", 215.03997802734375, 2, true, false),
        ("sentence", "shrinks", 322.5599670410156, 3, true, false),
        ("sentence", "small", 358.39996337890625, 5, false, false),
        ("sentence", "styled", 196.55999145507812, 2, true, false),
        ("sentence", "verse90", 215.03997802734375, 2, true, false),
        ("sevenLines", "center", 752.6399230957031, 7, false, false),
        ("sevenLines", "edge2484", 752.6399230957031, 7, false, false),
        ("sevenLines", "edge2485", 752.6399230957031, 7, false, false),
        ("sevenLines", "edge2488", 752.6399230957031, 7, false, false),
        ("sevenLines", "edge2490", 752.6399230957031, 7, false, false),
        ("sevenLines", "georgia", 511.0, 7, true, false),
        ("sevenLines", "justified", 752.6399230957031, 7, true, false),
        ("sevenLines", "main75", 623.6999359130859, 7, false, false),
        ("sevenLines", "margins", 752.6399230957031, 7, false, false),
        ("sevenLines", "noRoom", 4085.7595825195312, 38, false, false),
        ("sevenLines", "right", 752.6399230957031, 7, false, false),
        ("sevenLines", "shrinks", 752.6399230957031, 7, true, false),
        ("sevenLines", "small", 501.75994873046875, 7, false, false),
        ("sevenLines", "styled", 776.059991455078, 7, true, false),
        ("sevenLines", "verse90", 752.6399230957031, 7, false, false),
        ("spaces", "center", 107.51998901367188, 1, true, false),
        ("spaces", "edge2484", 107.51998901367188, 1, true, false),
        ("spaces", "edge2485", 107.51998901367188, 1, true, false),
        ("spaces", "edge2488", 107.51998901367188, 1, true, false),
        ("spaces", "edge2490", 107.51998901367188, 1, true, false),
        ("spaces", "georgia", 73.0, 1, true, false),
        ("spaces", "justified", 107.51998901367188, 1, true, false),
        ("spaces", "main75", 89.09999084472656, 1, true, false),
        ("spaces", "margins", 107.51998901367188, 1, true, false),
        ("spaces", "noRoom", 107.51998901367188, 1, true, false),
        ("spaces", "right", 107.51998901367188, 1, true, false),
        ("spaces", "shrinks", 107.51998901367188, 1, true, false),
        ("spaces", "small", 71.67999267578125, 1, true, false),
        ("spaces", "styled", 96.25999145507812, 1, true, false),
        ("spaces", "verse90", 107.51998901367188, 1, true, false),
        ("trailingBreak", "center", 215.51998901367188, 2, true, false),
        ("trailingBreak", "edge2484", 215.51998901367188, 2, false, false),
        ("trailingBreak", "edge2485", 215.51998901367188, 2, false, false),
        ("trailingBreak", "edge2488", 215.51998901367188, 2, false, false),
        ("trailingBreak", "edge2490", 215.51998901367188, 2, false, false),
        ("trailingBreak", "georgia", 146.0, 2, true, false),
        ("trailingBreak", "justified", 215.51998901367188, 2, true, false),
        ("trailingBreak", "main75", 178.09999084472656, 2, true, false),
        ("trailingBreak", "margins", 215.51998901367188, 2, true, false),
        ("trailingBreak", "noRoom", 1183.1998901367188, 11, false, false),
        ("trailingBreak", "right", 215.51998901367188, 2, true, false),
        ("trailingBreak", "shrinks", 215.51998901367188, 2, true, false),
        ("trailingBreak", "small", 143.67999267578125, 2, true, false),
        ("trailingBreak", "styled", 209.6, 2, true, false),
        ("trailingBreak", "verse90", 215.51998901367188, 2, true, false),
    ]
}
