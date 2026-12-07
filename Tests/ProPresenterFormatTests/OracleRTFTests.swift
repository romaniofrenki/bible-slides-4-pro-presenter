import Foundation
import ProPresenterFixtures
import ProPresenterFormat
import ProPresenterSchema
import SlidesCore
import TestSupport
import Testing

/// The writer against ProPresenter's own boxes: the oracle files (`OracleFiles`, read with `FitOracle`) hold the RTF
/// ProPresenter's Bible panel wrote. They hold copyrighted text: nothing from them is printed
/// but counts, group names and box names.
@Suite("Oracle RTF")
struct OracleRTFTests {
    /// E02-T02: runs only where the oracle folder exists; skips with this reason elsewhere.
    @Test(.enabled(if: OracleFiles.folder != nil, "no oracle folder at ORACLE_DIR or local/oracle (E02-T02)"))
    func rebuildsProPresentersOwnBoxesByteForByte() throws {
        let folder = try #require(OracleFiles.folder)

        var seen = Set<String>()
        var checked = 0
        var differing: [String] = []
        for box in try FitOracle.load(folder: folder) where !FitOracle.ownGroups.contains(box.group) {
            // A later save repeats some groups: count each box once.
            guard seen.insert("\(box.group)|\(box.cue ?? -1)|\(box.name)|\(box.rtf)").inserted else { continue }
            checked += 1
            if try writtenRTF(rebuilding: box) != Data(box.rtf.utf8) {
                differing.append("\(box.group) / \(box.name)")
            }
        }

        // The S4 spike checked 254 boxes in these files: fewer means a shrunken or mis-filtered oracle.
        #expect(checked >= 254, "only \(checked) ProPresenter boxes in the oracle files, expected at least 254")
        #expect(differing.isEmpty, "\(differing.count) of \(checked) boxes differ: \(differing.joined(separator: ", "))")
    }

    /// Writes a one-slide deck whose box has the oracle box's content and style, and returns
    /// the box's `rtf_data` from the written file.
    private func writtenRTF(rebuilding box: OracleBox) throws -> Data {
        let themeFile = try Self.themeFile(pointSize: box.fontSize, rightAligned: box.isRightAligned)
        let deck = Deck(name: "Oracle", groups: [DeckGroup(
            name: "Oracle", layoutID: BasicThemeFixture.regularLayoutID,
            slides: [DeckSlide(label: "Oracle", boxes: [
                BasicThemeFixture.regularVerseID: DeckBox(text: box.text),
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
}
