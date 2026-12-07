import AppKit
import SlidesCore

/// The verse boxes of an oracle file: ProPresenter's own slides, as spikes/fit/oracle_extract.py
/// writes them (one JSON object per box: group, `gi`, name, `w`, `h`, `pt`, `margins`, `rtf`).
/// Round 1's file (spikes/fit/boxes.json) has no `gi`, `pt` or `margins`: its group index is
/// unknown, its font size the RTF's largest, its margins zero. The text may be copyrighted: only
/// the fit check reads it, and nothing prints it.
enum OracleFile {
    /// One box name's slides in one group, in slide order.
    struct Sequence {
        var group: String
        var boxName: String
        var slides: [Slide]
        /// The same group and box name with the same RTF: a later save repeats an earlier one.
        var content: String { "\(group)|\(boxName)|" + slides.map(\.rtf).joined() }
    }

    struct Slide {
        /// The box as the measurer takes it: HelveticaNeue, tab interval 84, as every Bible box
        /// of the reference files.
        var box: Box
        /// Cut at the verse numbers (superscript runs): a number starts a segment, text before
        /// the first number is a segment without one. The styler joins segments with one space,
        /// so one trailing space comes off each segment that has a next.
        var text: BoxText
        var rtf: String
    }

    /// The verse boxes are the theme's `bibleVerse…` boxes (`bibleVerse`, `bibleVerse_main`,
    /// `bibleVerse_de`); the reference boxes never split mid-verse.
    static func isVerseBox(_ name: String) -> Bool {
        name.hasPrefix("bibleVerse")
    }

    /// The verse box sequences of the file's data, in the order they first appear.
    static func sequences(in data: Data) throws -> [Sequence] {
        var order: [String] = []
        var byKey: [String: Sequence] = [:]
        for entry in try JSONDecoder().decode([Entry].self, from: data) where isVerseBox(entry.name) {
            let key = "\(entry.gi ?? -1)|\(entry.group)|\(entry.name)"
            if byKey[key] == nil {
                order.append(key)
                byKey[key] = Sequence(group: entry.group, boxName: entry.name, slides: [])
            }
            byKey[key]!.slides.append(try slide(entry))
        }
        return order.map { byKey[$0]! }
    }

    private static func slide(_ entry: Entry) throws -> Slide {
        let string = try NSAttributedString(
            data: Data(entry.rtf.utf8), options: [.documentType: NSAttributedString.DocumentType.rtf],
            documentAttributes: nil
        )
        let margins = entry.margins ?? [:]
        let style = BoxStyle(
            fontName: "HelveticaNeue", fontSize: entry.pt ?? largestFontSize(string),
            alignment: entry.rtf.contains(#"\qr"#) ? .right : .left,
            margins: BoxStyle.Margins(top: margins["top"] ?? 0, left: margins["left"] ?? 0,
                                      bottom: margins["bottom"] ?? 0, right: margins["right"] ?? 0),
            defaultTabInterval: 84
        )
        let box = Box(id: entry.name, name: entry.name, frame: CGRect(x: 0, y: 0, width: entry.w, height: entry.h), style: style)
        return Slide(box: box, text: text(string), rtf: entry.rtf)
    }

    private static func text(_ string: NSAttributedString) -> BoxText {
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

    private static func largestFontSize(_ string: NSAttributedString) -> Double {
        var size = 0.0
        string.enumerateAttribute(.font, in: NSRange(location: 0, length: string.length)) { value, _, _ in
            size = max(size, (value as? NSFont).map { Double($0.pointSize) } ?? 0)
        }
        return size
    }

    /// The fields read here.
    private struct Entry: Decodable {
        var group: String
        var gi: Int?
        var name: String
        var w: Double
        var h: Double
        var pt: Double?
        var margins: [String: Double]?
        var rtf: String
    }
}
