import Foundation
import ProPresenterFormat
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

    @Test func reportMarksNumberingAndTheVerseWithoutACounterpart() throws {
        let sandbox = try Sandbox(list: "Пс 22:1-6; Пс 50:1-3\nИн 11:35")
        defer { sandbox.remove() }

        let result = sandbox.make(["-o", "Sunday.pro"] + twoLanguages, measurer: measurer)

        #expect(result == CommandResult(exitCode: 0, stdout: """
            writes for ProPresenter \(target); installed: the same
            1. Пс 22:1-6 → Псалом 22:1-6, 5 slides; numbering differs: Псалом 22:1-6 / Psalm 23:1-6
            2. Пс 50:1-3 → Псалом 50:1-3, 2 slides; numbering differs: Псалом 50:1-3 / Psalm 51:1
               slide 1 "Псалом 50:1-2": bibleVerse_de no counterpart
            3. Ин 11:35 → Иоанна 11:35, 1 slide
            wrote Sunday.pro: 3 groups, 8 slides

            """, stderr: ""))
    }

    /// Typed in the KJV's numbering and shown in the Synodal alone, the entry's numbers differ too.
    @Test func reportMarksNumberingOfATranslationNotShown() throws {
        let sandbox = try Sandbox(list: "Ps 23:1-6")
        defer { sandbox.remove() }

        let result = sandbox.make(["-o", "Sunday.pro", "--typed-in", "kjv"], measurer: measurer)

        #expect(result.stdout.contains("\n1. Ps 23:1-6 → Псалом 22:1-6, 4 slides; numbering differs: Псалом 22:1-6\n"))
    }

    /// One verse per slide: Synodal 50:2 has no KJV verse, so its language-2 boxes are empty lines.
    @Test func printedDeckShowsBothLanguagesBoxByBox() throws {
        let sandbox = try Sandbox(list: "Пс 50:1-3")
        defer { sandbox.remove() }

        let result = sandbox.make(["--print-deck", "--mode", "verse"] + twoLanguages, measurer: measurer)

        #expect(result.exitCode == 0)
        #expect(result.stdout == """
            # list
            ## Псалом 50:1-3  #1E88E5
            - Псалом 50:1
                bibleVerse_main: ⁽¹⁾Начальнику хора. Псалом Давида, (1 line)
                reference_main: Псалом 50:1 (1 line)
                bibleVerse_de: To the chief Musician, A Psalm of David, when Nathan the prophet came unto him, after he had gone in to Bath-sheba. (2 lines)
                reference_de: Psalm 51 (1 line)
            - Псалом 50:2
                bibleVerse_main: ⁽²⁾когда приходил к нему пророк Нафан, после того, как Давид вошел к Вирсавии. (1 line)
                reference_main: Псалом 50:2 (1 line)
                bibleVerse_de:  (0 lines) ! no counterpart
                reference_de:  (0 lines)
            - Псалом 50:3
                bibleVerse_main: ⁽³⁾Помилуй меня, Боже, по великой милости Твоей, и по множеству щедрот Твоих изгладь беззакония мои. (1 line)
                reference_main: Псалом 50:3 (1 line)
                bibleVerse_de: ⁽¹⁾Have mercy upon me, O God, according to thy lovingkindness: according unto the multitude of thy tender mercies blot out my transgressions. (2 lines)
                reference_de: Psalm 51:1 (1 line)

            """)
    }
}
