import AppKit
import Foundation
import ProPresenterFixtures
import ProPresenterFormat
import ProPresenterSchema
@testable import SlidesCLI
import SlidesCore
import Testing
import TestSupport

/// `slides-cli make` with the bundled Synodal over the bundled KJV, the list typed in the
/// Synodal's numbering, on the fixture theme. The expected texts hold only bundled Synodal and
/// KJV text, typed from their data files.
@Suite("make, two languages")
struct TwoLanguageTests {
    private let target = ProPresenterVersion.target.description
    private let twoLanguages = ["--translation", "russyn", "--translation2", "kjv"]

    /// Verse boxes of 2 lines of 100 characters. Synodal Psalm 22:1-3 takes 190 with its numbers
    /// and spaces, KJV Psalm 23:1-3 takes 215: verse 3 fits in Russian but not in English, so it
    /// starts a slide of its own.
    private let measurer = FakeMeasurer(charactersPerLine: 100, linesPerBox: 2)

    @Test func reportMarksNumberingAndTheVerseWithoutACounterpart() async throws {
        let sandbox = try Sandbox(list: "Пс 22:1-6; Пс 50:1-3\nИн 11:35")
        defer { sandbox.remove() }

        let result = await sandbox.make(["-o", "Sunday.pro"] + twoLanguages, measurer: measurer)

        #expect(result == CommandResult(exitCode: 0, stdout: """
            writes for ProPresenter \(target); installed: the same
            1. Пс 22:1-6 → Псалом 22:1-6, 5 slides; numbering differs: Псалом 22:1-6 / Psalm 23:1-6
            2. Пс 50:1-3 → Псалом 50:1-3, 2 slides; numbering differs: Псалом 50:1-3 / Psalm 51:1
               slide 1 "Псалом 50:1-2": bibleVerse_de (language 2) no counterpart
            3. Ин 11:35 → Иоанна 11:35, 1 slide
            wrote Sunday.pro: 3 groups, 8 slides

            """, stderr: ""))
    }

    /// Typed in the KJV's numbering and shown in the Synodal alone, the entry's numbers differ too.
    @Test func reportMarksNumberingOfATranslationNotShown() async throws {
        let sandbox = try Sandbox(list: "Ps 23:1-6")
        defer { sandbox.remove() }

        let result = await sandbox.make(["-o", "Sunday.pro", "--typed-in", "kjv"], measurer: measurer)

        #expect(result.stdout.contains("\n1. Ps 23:1-6 → Псалом 22:1-6, 4 slides; numbering differs: Псалом 22:1-6\n"))
    }

    /// One verse per slide: Synodal 50:2 has no KJV verse, so its language-2 boxes are empty lines.
    @Test func printedDeckShowsBothLanguagesBoxByBox() async throws {
        let sandbox = try Sandbox(list: "Пс 50:1-3")
        defer { sandbox.remove() }

        let result = await sandbox.make(["--print-deck", "--mode", "verse"] + twoLanguages, measurer: measurer)

        #expect(result.exitCode == 0)
        // The fake's 1-pt lines lift each reference box to its verse box's top (OUT-18), except
        // on the slide where language 2 has no verse: an empty verse box moves nothing.
        #expect(result.stdout == """
            # list
            ## Псалом 50:1-3  #C62839
            - Псалом 50:1
                bibleVerse_main (language 1): ⁽¹⁾Начальнику хора. Псалом Давида, (1 line)
                reference_main (language 1): Псалом 50:1 (1 line) (moved up 437 pt)
                bibleVerse_de (language 2): To the chief Musician, A Psalm of David, when Nathan the prophet came unto him, after he had gone in to Bath-sheba. (2 lines)
                reference_de (language 2): Psalm 51 (1 line) (moved up 437 pt)
            - Псалом 50:2
                bibleVerse_main (language 1): ⁽²⁾когда приходил к нему пророк Нафан, после того, как Давид вошел к Вирсавии. (1 line)
                reference_main (language 1): Псалом 50:2 (1 line) (moved up 437 pt)
                bibleVerse_de (language 2):  (0 lines) ! no counterpart
                reference_de (language 2):  (0 lines)
            - Псалом 50:3
                bibleVerse_main (language 1): ⁽³⁾Помилуй меня, Боже, по великой милости Твоей, и по множеству щедрот Твоих изгладь беззакония мои. (1 line)
                reference_main (language 1): Псалом 50:3 (1 line) (moved up 437 pt)
                bibleVerse_de (language 2): ⁽¹⁾Have mercy upon me, O God, according to thy lovingkindness: according unto the multitude of thy tender mercies blot out my transgressions. (2 lines)
                reference_de (language 2): Psalm 51:1 (1 line) (moved up 437 pt)

            """)
    }

    /// `--translation-name` (OUT-13): each language's reference ends with its translation's short
    /// name, in the printed deck and in the written file; the slide's label stays.
    @Test func translationNameEndsEachLanguagesReference() async throws {
        let sandbox = try Sandbox(list: "Пс 22:1")
        defer { sandbox.remove() }

        let printed = await sandbox.make(["--print-deck", "--translation-name"] + twoLanguages, measurer: measurer)
        #expect(printed.exitCode == 0)
        #expect(printed.stdout.contains("reference_main (language 1): Псалом 22:1 (Синод.) (1 line)"))
        #expect(printed.stdout.contains("reference_de (language 2): Psalm 23:1 (KJV) (1 line)"))
        #expect(printed.stdout.contains("\n- Псалом 22:1\n"))

        let without = await sandbox.make(["--print-deck"] + twoLanguages, measurer: measurer)
        #expect(!without.stdout.contains("(KJV)") && !without.stdout.contains("(Синод.)"))
    }

    // MARK: - End to end: the written file

    /// Synodal Psalm 22 over KJV Psalm 23, each box with its own book name and numbers.
    @Test func writesSynodalOverKJVWithEachLanguagesReferences() async throws {
        let presentation = try RVData_Presentation(serializedBytes: await written("Пс 22:1-6"))

        #expect(presentation.cueGroups.map(\.group.name) == ["Псалом 22:1-6"])
        let slides = try presentation.cues.map(Self.boxes)
        #expect(presentation.cues.map { $0.actions.first?.label.text ?? "" }
                == ["Псалом 22:1-2", "Псалом 22:3", "Псалом 22:4", "Псалом 22:5", "Псалом 22:6"])
        #expect(slides.map { $0["reference_main"] } == ["Псалом 22:1-2", "Псалом 22:3", "Псалом 22:4", "Псалом 22:5", "Псалом 22:6"])
        #expect(slides.map { $0["reference_de"] } == ["Psalm 23:1-2", "Psalm 23:3", "Psalm 23:4", "Psalm 23:5", "Psalm 23:6"])
        // The RTF holds a verse number as a digit before its verse.
        #expect(slides[0]["bibleVerse_main"]?.hasPrefix("1Господь — Пастырь мой;") == true)
        #expect(slides[0]["bibleVerse_de"]?.hasPrefix("1The LORD is my shepherd;") == true)
        #expect(slides[4]["bibleVerse_main"]?.hasPrefix("6Так, благость и милость Твоя") == true)
        #expect(slides[4]["bibleVerse_de"]?.hasPrefix("6Surely goodness and mercy") == true)
    }

    /// The format gate's first two checks: the validator finds nothing, and every slide is a copy
    /// of the theme's `BibleVerses Double Lang` layout with fresh UUIDs.
    @Test func writtenFilePassesTheValidatorAndCopiesTheDoubleLayout() async throws {
        let data = try await written("Пс 22:1-6; Пс 50:1-3")

        #expect(ProPresentationFile.issues(in: data, themeFile: try ProThemeFile(data: BasicThemeFixture.data())).isEmpty)
        let layout = try #require(BasicThemeFixture.document().slides.first { $0.baseSlide.uuid.string == BasicThemeFixture.doubleLayoutID })
        let themeIDs = Set([layout.baseSlide.uuid.string] + layout.baseSlide.elements.map(\.element.uuid.string))
        let slides = try RVData_Presentation(serializedBytes: data).cues.map { $0.actions[0].slide.presentation.baseSlide }
        #expect(slides.count == 7)
        var seen: Set<String> = []
        for slide in slides {
            #expect(slide.elements.map(\.element.name) == layout.baseSlide.elements.map(\.element.name))
            for id in [slide.uuid.string] + slide.elements.map(\.element.uuid.string) {
                #expect(!themeIDs.contains(id) && seen.insert(id).inserted, "\(id) is not fresh")
            }
        }
    }

    /// The format gate's third check, where protoc is installed: 0 fields it doesn't know.
    @Test(.enabled(if: Protoc.url != nil, "protoc is not installed (E02-T02)"))
    func protocDecodesTheTwoLanguageFileWithoutUnknownFields() async throws {
        let text = try Protoc.decodePresentation(await written("Пс 22:1-6; Пс 50:1-3"))

        #expect(text.contains("cue_groups {"))
        let unknown = Protoc.unknownFieldLines(in: text)
        #expect(unknown.isEmpty, "\(unknown.count) fields protoc doesn't know")
    }

    /// The KJV's title of Psalm 51 holds Synodal 50:1 and 50:2 and stands with the first: 50:2's
    /// slide is flagged, its language-2 boxes are empty, and the file is still valid.
    @Test func aSlideWithoutACounterpartHasEmptyLanguageTwoBoxes() async throws {
        let sandbox = try Sandbox(list: "Пс 50:1-2")
        defer { sandbox.remove() }

        let result = await sandbox.make(["-o", "Sunday.pro", "--mode", "verse"] + twoLanguages, measurer: measurer)

        #expect(result.stdout.contains("\n   slide 2 \"Псалом 50:2\": bibleVerse_de (language 2) no counterpart\n"))
        let data = try Data(contentsOf: sandbox.outFile)
        #expect(ProPresentationFile.issues(in: data, themeFile: try ProThemeFile(data: BasicThemeFixture.data())).isEmpty)
        let boxes = try Self.boxes(RVData_Presentation(serializedBytes: data).cues[1])
        #expect(boxes["reference_main"] == "Псалом 50:2")
        #expect(boxes["bibleVerse_de"] == "")
        #expect(boxes["reference_de"] == "")
    }

    /// Join if it fits, across both boxes, on the bundled data: alone, the Synodal joins Psalm
    /// 22:1-3; under it the KJV's 23:1-3 doesn't fit, so verse 3 starts a slide.
    @Test func aVerseJoinsOnlyWhileBothLanguagesFit() async throws {
        let sandbox = try Sandbox(list: "Пс 22:1-6")
        defer { sandbox.remove() }

        let one = await sandbox.make(["-o", "one.pro"], measurer: measurer)
        let two = await sandbox.make(["-o", "two.pro"] + twoLanguages, measurer: measurer)

        #expect(one.stdout.contains("\n1. Пс 22:1-6 → Псалом 22:1-6, 4 slides\n"))
        #expect(two.stdout.contains("\n1. Пс 22:1-6 → Псалом 22:1-6, 5 slides;"))
        let labels = { (file: String) in
            try RVData_Presentation(serializedBytes: Data(contentsOf: sandbox.outFolder.appendingPathComponent(file)))
                .cues.map { $0.actions.first?.label.text ?? "" }
        }
        #expect(try labels("one.pro").first == "Псалом 22:1-3")
        #expect(try labels("two.pro").prefix(2) == ["Псалом 22:1-2", "Псалом 22:3"])
    }

    // MARK: - Helpers

    /// The file `make` writes for this list with the Synodal over the KJV.
    private func written(_ list: String) async throws -> Data {
        let sandbox = try Sandbox(list: list)
        defer { sandbox.remove() }
        let result = await sandbox.make(["-o", "Sunday.pro"] + twoLanguages, measurer: measurer)
        try #require(result.exitCode == 0, "\(result.stderr)")
        return try Data(contentsOf: sandbox.outFile)
    }

    /// A written slide's boxes: each element's name and the plain text of its RTF.
    private static func boxes(_ cue: RVData_Cue) throws -> [String: String] {
        var boxes: [String: String] = [:]
        for element in cue.actions[0].slide.presentation.baseSlide.elements {
            let rtf = element.element.text.rtfData
            boxes[element.element.name] = try NSAttributedString(data: rtf, options: [.documentType: NSAttributedString.DocumentType.rtf],
                                                                 documentAttributes: nil).string
        }
        return boxes
    }
}
