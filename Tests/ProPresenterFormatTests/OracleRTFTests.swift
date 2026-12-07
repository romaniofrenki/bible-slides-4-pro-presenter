import AppKit
import ProPresenterFixtures
import ProPresenterFormat
import ProPresenterSchema
import SlidesCore
import TestSupport
import Testing

/// The writer against ProPresenter's own boxes: the oracle files (`*.slides.json`, gitignored,
/// made by spikes/fit/oracle_extract.py from the user's reference presentations) hold the RTF
/// ProPresenter's Bible panel wrote. They hold copyrighted text: nothing from them is printed
/// but counts, group names and box names.
@Suite("Oracle RTF")
struct OracleRTFTests {
    static let folder = LocalFiles.url(env: "ORACLE_DIR", default: "local/oracle")

    /// Groups our own generator wrote into the first reference file; their RTF isn't ProPresenter's.
    private static let ownGroups: Set<String> = ["Иоанна 3:16-17", "Псалом 22:1-2"]

    /// E02-T02: runs only where the oracle folder exists; skips with this reason elsewhere.
    @Test(.enabled(if: folder != nil, "no oracle folder at ORACLE_DIR or local/oracle (E02-T02)"))
    func rebuildsProPresentersOwnBoxesByteForByte() throws {
        let folder = try #require(Self.folder)
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasSuffix(".slides.json") }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }

        var seen = Set<String>()
        var checked = 0
        var differing: [String] = []
        for file in files {
            for box in try JSONDecoder().decode([OracleBox].self, from: Data(contentsOf: file))
            where !Self.ownGroups.contains(box.group) {
                // A later save repeats some groups: count each box once.
                guard seen.insert("\(box.group)|\(box.cue)|\(box.name)|\(box.rtf)").inserted else { continue }
                checked += 1
                if try writtenRTF(rebuilding: box) != Data(box.rtf.utf8) {
                    differing.append("\(box.group) / \(box.name)")
                }
            }
        }

        // The S4 spike checked 254 boxes in these files: fewer means a shrunken or mis-filtered oracle.
        #expect(checked >= 254, "only \(checked) ProPresenter boxes in the oracle files, expected at least 254")
        #expect(differing.isEmpty, "\(differing.count) of \(checked) boxes differ: \(differing.joined(separator: ", "))")
    }

    /// Writes a one-slide deck whose box has the oracle box's content and style, and returns
    /// the box's `rtf_data` from the written file.
    private func writtenRTF(rebuilding box: OracleBox) throws -> Data {
        let rightAligned = box.rtf.contains(#"\qr"#)
        let themeFile = try Self.themeFile(pointSize: box.pt, rightAligned: rightAligned)
        let deck = Deck(name: "Oracle", groups: [DeckGroup(
            name: "Oracle", layoutID: BasicThemeFixture.regularLayoutID,
            slides: [DeckSlide(label: "Oracle", boxes: [
                BasicThemeFixture.regularVerseID: DeckBox(text: try boxText(rtf: box.rtf)),
            ])]
        )])
        let presentation = try RVData_Presentation(
            serializedBytes: ProPresentationFile.data(for: deck, themeFile: themeFile)
        )
        let slide = presentation.cues[0].actions[0].slide.presentation.baseSlide
        let element = try #require(slide.elements.first { $0.element.name == "bibleVerse" })
        return element.element.text.rtfData
    }

    /// The fixture theme with its verse box set to the oracle box's size and alignment
    /// (HelveticaNeue, white, tab interval 84, as every Bible box in the reference files).
    private static func themeFile(pointSize: Double, rightAligned: Bool) throws -> ProThemeFile {
        var document = BasicThemeFixture.document()
        let index = try #require(document.slides[0].baseSlide.elements.firstIndex { $0.element.name == "bibleVerse" })
        document.slides[0].baseSlide.elements[index].element.text.attributes.font.size = pointSize
        document.slides[0].baseSlide.elements[index].element.text.attributes.paragraphStyle.alignment =
            rightAligned ? .right : .left
        return try ProThemeFile(data: document.serializedData())
    }

    /// ProPresenter's box cut into segments: a superscript run (the verse number) starts a
    /// segment; text before the first number is a segment without one. The styler joins
    /// segments with one space, so one trailing space comes off each segment that has a next.
    private func boxText(rtf: String) throws -> BoxText {
        let string = try NSAttributedString(
            data: Data(rtf.utf8), options: [.documentType: NSAttributedString.DocumentType.rtf],
            documentAttributes: nil
        )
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
}

/// One text box of an oracle file (only the fields this test reads).
private struct OracleBox: Decodable {
    var group: String
    var cue: Int
    var name: String
    var pt: Double
    var rtf: String
}
