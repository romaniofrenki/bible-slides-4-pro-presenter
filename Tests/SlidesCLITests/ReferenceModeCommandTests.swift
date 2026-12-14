import Foundation
import ProPresenterFixtures
import ProPresenterFormat
import ProPresenterSchema
@testable import SlidesCLI
import SlidesCore
import Testing
import TestSupport

/// `--reference last|none` (OUT-9), read and run in a sandbox over the bundled Synodal and the
/// fixture theme. The only Bible text in the expected output is that of three short verses,
/// which `--print-deck` has to show.
@Suite("make, reference modes")
struct ReferenceModeCommandTests {
    @Test func readsLastAndNone() async throws {
        #expect(try MakeArguments(["list.txt", "--print-deck", "--reference", "last"]).referenceMode == .last)
        #expect(try MakeArguments(["list.txt", "--print-deck", "--reference", "none"]).referenceMode == ReferenceMode.none)
    }

    @Test func usageNamesTheFourReferenceModes() {
        #expect(MakeArguments.usage.contains("[--reference slide|passage|last|none]"))
    }

    /// The reference element's text on each written slide.
    private func references(in sandbox: Sandbox) throws -> [String] {
        let data = try Data(contentsOf: sandbox.outFile)
        let themeFile = try ProThemeFile(data: BasicThemeFixture.data())
        #expect(ProPresentationFile.issues(in: data, themeFile: themeFile).isEmpty)
        return try RVData_Presentation(serializedBytes: data).cues.map { cue in
            let element = try #require(cue.actions[0].slide.presentation.baseSlide.elements.first { $0.element.name == "Reference" })
            return try NSAttributedString(data: element.element.text.rtfData,
                                          options: [.documentType: NSAttributedString.DocumentType.rtf],
                                          documentAttributes: nil).string
        }
    }

    @Test func lastWritesTheReferenceOnEachGroupsLastSlideOnly() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35\n1 Фес 5:16-17")
        defer { sandbox.remove() }

        #expect(await sandbox.make(["-o", sandbox.outFile.path, "--reference", "last"]).exitCode == 0)
        #expect(try references(in: sandbox) == ["Иоанна 11:35", "", "1 Фессалоникийцам 5:16-17"])
    }

    @Test func noneWritesNoReferenceText() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35\n1 Фес 5:16-17")
        defer { sandbox.remove() }

        #expect(await sandbox.make(["-o", sandbox.outFile.path, "--reference", "none"]).exitCode == 0)
        #expect(try references(in: sandbox) == ["", "", ""])
    }

    /// An empty reference box prints as any empty box, and doesn't move; the label is the slide's own.
    @Test func printedDeckShowsEmptyReferenceBoxes() async throws {
        let sandbox = try Sandbox(list: "1 Фес 5:16-17")
        defer { sandbox.remove() }

        #expect(await sandbox.make(["--print-deck", "--reference", "last"]).stdout == """
            # list
            ## 1 Фессалоникийцам 5:16-17  #C62839
            - 1 Фессалоникийцам 5:16
                Reference:  (0 lines)
                bibleVerse: ⁽¹⁶⁾Всегда радуйтесь. (1 line)
            - 1 Фессалоникийцам 5:17
                Reference: 1 Фессалоникийцам 5:16-17 (1 line) (moved up 641 pt)
                bibleVerse: ⁽¹⁷⁾Непрестанно молитесь. (2 lines)

            """)
        #expect(await sandbox.make(["--print-deck", "--reference", "none"]).stdout == """
            # list
            ## 1 Фессалоникийцам 5:16-17  #C62839
            - 1 Фессалоникийцам 5:16
                Reference:  (0 lines)
                bibleVerse: ⁽¹⁶⁾Всегда радуйтесь. (1 line)
            - 1 Фессалоникийцам 5:17
                Reference:  (0 lines)
                bibleVerse: ⁽¹⁷⁾Непрестанно молитесь. (2 lines)

            """)
    }
}
