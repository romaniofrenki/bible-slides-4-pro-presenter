import AppKit

/// One text box of a slide ProPresenter's Bible panel made, read from an oracle file. Its text
/// may be copyrighted: print only its location (file, group, slide, box name) and numbers.
public struct OracleBox: Sendable {
    /// The file's name without `.slides.json` (or `.json`).
    public var file: String
    public var group: String
    /// The group's index in its presentation, when the file gives it.
    public var groupIndex: Int?
    /// The slide's index in its presentation, when the file gives it.
    public var cue: Int?
    /// The index of this slide among the boxes of the same file, group (and group index) and box name.
    public var slideIndex: Int
    public var label: String
    /// The box's name in the theme (`bibleVerse`, `bibleVerse_main`, `Reference`, …).
    public var name: String
    /// The box's size, margins included.
    public var width: Double
    public var height: Double
    public var margins: BoxStyle.Margins
    public var fontSize: Double
    public var isRightAligned: Bool
    /// ProPresenter's RTF for the box, as stored.
    public var rtf: String
    /// The RTF cut into segments: a superscript run (the verse number) starts a segment; text
    /// before the first number is a segment without one. The styler joins segments with one
    /// space, so one trailing space comes off each segment that has a next.
    public var text: BoxText

    /// The box this one sits in, for measuring: every Bible box in the reference files is
    /// HelveticaNeue with tab interval 84.
    public var box: Box {
        Box(
            id: name, name: name, frame: CGRect(x: 0, y: 0, width: width, height: height),
            style: BoxStyle(
                fontName: "HelveticaNeue", fontSize: fontSize, alignment: isRightAligned ? .right : .left,
                margins: margins, defaultTabInterval: 84
            )
        )
    }
}

/// ProPresenter's own slides as the oracle of the measurer (SPL-6) and the writer: reading the
/// oracle files (`*.slides.json`, made by spikes/fit/oracle_extract.py from the user's reference
/// presentations, one JSON object per text box), grouping their boxes into sequences, and
/// checking the split points against a `Measurer`. Results carry locations and numbers, never text.
public enum FitOracle {
    /// The theme's verse boxes; the reference boxes never split mid-verse.
    public static let verseBoxNames: Set<String> = ["bibleVerse", "bibleVerse_main", "bibleVerse_de"]

    /// Groups our own generator wrote into the first reference file; their RTF isn't ProPresenter's.
    public static let ownGroups: Set<String> = ["Иоанна 3:16-17", "Псалом 22:1-2"]

    /// Every box of every `*.slides.json` in `folder`, file by file in name order.
    public static func load(folder: URL) throws -> [OracleBox] {
        try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasSuffix(".slides.json") }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .flatMap(load(file:))
    }

    /// Every box of one file, in the file's order.
    public static func load(file: URL) throws -> [OracleBox] {
        let name = file.lastPathComponent.replacingOccurrences(of: ".slides.json", with: "")
            .replacingOccurrences(of: ".json", with: "")
        return try boxes(in: Data(contentsOf: file), file: name)
    }

    /// Every box of one file's data, in its order. Round 1's file (spikes/fit/boxes.json) has no
    /// `gi`, `cue`, `pt` or margins: its font size is the RTF's largest, its margins zero.
    public static func boxes(in data: Data, file: String) throws -> [OracleBox] {
        var slideCounts: [String: Int] = [:]
        return try JSONDecoder().decode([Entry].self, from: data).map { entry in
            let key = "\(entry.gi ?? -1)|\(entry.group)|\(entry.name)"
            let slideIndex = slideCounts[key, default: 0]
            slideCounts[key] = slideIndex + 1
            let string = try NSAttributedString(
                data: Data(entry.rtf.utf8), options: [.documentType: NSAttributedString.DocumentType.rtf],
                documentAttributes: nil
            )
            let margins = entry.margins ?? [:]
            return OracleBox(
                file: file, group: entry.group, groupIndex: entry.gi, cue: entry.cue, slideIndex: slideIndex,
                label: entry.label ?? "", name: entry.name, width: entry.w, height: entry.h,
                margins: BoxStyle.Margins(
                    top: margins["top"] ?? 0, left: margins["left"] ?? 0,
                    bottom: margins["bottom"] ?? 0, right: margins["right"] ?? 0
                ),
                fontSize: entry.pt ?? largestFontSize(string),
                isRightAligned: entry.rtf.contains(#"\qr"#), rtf: entry.rtf, text: boxText(string)
            )
        }
    }

    /// The boxes with one of `names`, one sequence per box name in each group of each file, in
    /// slide order; without our own generator's groups and without sequences an earlier one
    /// already has (same group, box name and RTF: a later save repeats groups).
    public static func sequences(_ boxes: [OracleBox], named names: Set<String>) -> [[OracleBox]] {
        var order: [String] = []
        var byKey: [String: [OracleBox]] = [:]
        for box in boxes where names.contains(box.name) && !ownGroups.contains(box.group) {
            let key = "\(box.file)|\(box.groupIndex ?? -1)|\(box.group)|\(box.name)"
            if byKey[key] == nil { order.append(key) }
            byKey[key, default: []].append(box)
        }
        var seen = Set<String>()
        return order.compactMap { key in
            let boxes = byKey[key]!
            let content = "\(boxes[0].group)|\(boxes[0].name)|" + boxes.map(\.rtf).joined()
            return seen.insert(content).inserted ? boxes : nil
        }
    }

    /// Where slide n+1 of a sequence starts mid-verse (no verse number first), ProPresenter moved
    /// that word on: slide n must fit, and slide n with that word must not.
    public struct SplitPoint: Equatable, Sendable {
        public enum Problem: Equatable, Sendable {
            /// The slide doesn't fit, yet ProPresenter kept it whole: the safe side.
            case overflows
            /// The slide would fit with the next word, which ProPresenter moved on: the unsafe side.
            case fitsWithTheNextWord
            /// The next slide starts with no word.
            case noNextWord
        }

        public var file: String
        public var group: String
        public var boxName: String
        /// Slide n, from 0 within its sequence.
        public var slideIndex: Int
        public var fit: Fit
        /// Slide n with the next slide's first word; nil when that slide has none.
        public var withNextWord: Fit?
        /// The box's height less its top and bottom margins.
        public var room: Double

        /// Nil when the measurer agrees with ProPresenter.
        public var problem: Problem? {
            guard let withNextWord else { return .noNextWord }
            if !fit.fits { return .overflows }
            return withNextWord.fits ? .fitsWithTheNextWord : nil
        }
    }

    /// The split points of one sequence, measured with `measurer`.
    public static func splitPoints(in sequence: [OracleBox], measurer: any Measurer) throws(StylerError) -> [SplitPoint] {
        var points: [SplitPoint] = []
        for (index, slide) in sequence.enumerated().dropLast() {
            guard let first = sequence[index + 1].text.segments.first, first.verseNumber == nil else { continue }
            let box = slide.box
            var withNextWord: Fit?
            if let word = firstWord(first.text) {
                withNextWord = try measurer.measure(appending(word, to: slide.text), in: box)
            }
            points.append(SplitPoint(
                file: slide.file, group: slide.group, boxName: slide.name, slideIndex: slide.slideIndex,
                fit: try measurer.measure(slide.text, in: box), withNextWord: withNextWord,
                room: slide.height - slide.margins.top - slide.margins.bottom
            ))
        }
        return points
    }

    // MARK: - Reading

    private static func boxText(_ string: NSAttributedString) -> BoxText {
        var segments: [BoxText.Segment] = []
        var startsNew = true
        string.enumerateAttribute(.superscript, in: NSRange(location: 0, length: string.length)) { value, range, _ in
            let run = (string.string as NSString).substring(with: range)
            if (value as? Int ?? 0) != 0 {
                segments.append(BoxText.Segment(text: "", verseNumber: Int(run)))
                startsNew = false
            } else if startsNew {
                segments.append(BoxText.Segment(text: run))
            } else {
                segments[segments.count - 1].text = run
                startsNew = true
            }
        }
        for index in segments.indices.dropLast() where segments[index].text.hasSuffix(" ") {
            segments[index].text.removeLast()
        }
        return BoxText(segments)
    }

    /// Round 1's file gives no size: the RTF's largest font is the box's (numbers are full size there).
    private static func largestFontSize(_ string: NSAttributedString) -> Double {
        var size = 0.0
        string.enumerateAttribute(.font, in: NSRange(location: 0, length: string.length)) { value, _, _ in
            size = max(size, (value as? NSFont).map { Double($0.pointSize) } ?? 0)
        }
        return size
    }

    // MARK: - Split points

    /// The first word of a text, leading whitespace skipped; nil when it has none.
    private static func firstWord(_ text: String) -> String? {
        let word = String(text.drop { $0.isWhitespace }.prefix { !$0.isWhitespace })
        return word.isEmpty ? nil : word
    }

    /// The slide with `word` after its last segment and one space, as if ProPresenter had kept it.
    private static func appending(_ word: String, to text: BoxText) -> BoxText {
        var text = text
        guard let last = text.segments.indices.last else { return BoxText(plain: word) }
        while text.segments[last].text.last?.isWhitespace == true { text.segments[last].text.removeLast() }
        text.segments[last].text += " " + word
        return text
    }

    /// One entry of an oracle file (the fields read here).
    private struct Entry: Decodable {
        var group: String
        var gi: Int?
        var cue: Int?
        var label: String?
        var name: String
        var w: Double
        var h: Double
        var pt: Double?
        var margins: [String: Double]?
        var rtf: String
    }
}
