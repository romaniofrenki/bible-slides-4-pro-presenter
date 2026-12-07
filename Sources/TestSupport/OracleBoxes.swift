import AppKit
import SlidesCore

/// One text box of a slide ProPresenter's Bible panel made, read from an oracle file. Its
/// text may be copyrighted: print only its location (file, group, slide, box name) and numbers.
public struct OracleBox: Sendable {
    /// The file's name without `.slides.json` (or `.json`).
    public var file: String
    public var group: String
    /// The group's index in its presentation, when the file gives it.
    public var groupIndex: Int?
    /// The slide's index in its presentation, when the file gives it.
    public var cue: Int?
    /// The index of this slide among the boxes of the same file, group and box name.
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
}

extension OracleBox {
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

/// ProPresenter's own boxes, the oracle of the writer's and the measurer's tests. The files are
/// made by spikes/fit/oracle_extract.py from the user's reference presentations.
public enum OracleBoxes {
    /// The gitignored folder of `*.slides.json` files, or nil where it isn't on the machine.
    public static let folder = LocalFiles.url(env: "ORACLE_DIR", default: "local/oracle")

    /// Round 1's boxes from ProPresenter (`Test.pro`, Synodal text only), committed with the
    /// spike; nil if that file has gone.
    public static let roundOneFile: URL? = {
        let file = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("spikes/fit/boxes.json")
        return FileManager.default.fileExists(atPath: file.path) ? file : nil
    }()

    /// Groups our own generator wrote into the first reference file; their RTF isn't ProPresenter's.
    public static let ownGroups: Set<String> = ["Иоанна 3:16-17", "Псалом 22:1-2"]

    /// Every box of every `*.slides.json` in `folder`, file by file in name order.
    public static func load(folder: URL) throws -> [OracleBox] {
        try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasSuffix(".slides.json") }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .flatMap(load(file:))
    }

    /// The boxes with one of `names`, one sequence per box name in each group of each file, in
    /// slide order; without our own generator's groups and without sequences an earlier file
    /// already has (a later save repeats groups).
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

    /// Every box of one file, in the file's order.
    public static func load(file: URL) throws -> [OracleBox] {
        let name = file.lastPathComponent.replacingOccurrences(of: ".slides.json", with: "")
            .replacingOccurrences(of: ".json", with: "")
        var slideCounts: [String: Int] = [:]
        return try JSONDecoder().decode([Entry].self, from: Data(contentsOf: file)).map { entry in
            let key = "\(entry.gi ?? -1)|\(entry.group)|\(entry.name)"
            let slideIndex = slideCounts[key, default: 0]
            slideCounts[key] = slideIndex + 1
            let string = try NSAttributedString(
                data: Data(entry.rtf.utf8), options: [.documentType: NSAttributedString.DocumentType.rtf],
                documentAttributes: nil
            )
            let margins = entry.margins ?? [:]
            return OracleBox(
                file: name, group: entry.group, groupIndex: entry.gi, cue: entry.cue, slideIndex: slideIndex,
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

    private static func boxText(_ string: NSAttributedString) -> BoxText {
        var segments: [BoxText.Segment] = []
        var startsNew = true
        string.enumerateAttribute(
            NSAttributedString.Key("NSSuperScript"), in: NSRange(location: 0, length: string.length)
        ) { value, range, _ in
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

    /// One entry of an oracle file (the fields read here; round 1's file has no gi, cue, pt or margins).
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
