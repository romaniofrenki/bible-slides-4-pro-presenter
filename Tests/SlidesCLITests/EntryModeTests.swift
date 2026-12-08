import Foundation
import ProPresenterFormat
@testable import SlidesCLI
import SlidesCore
import Testing
import TestSupport

/// `--mode lines` (SPL-3) and `--mode <entry>=<mode>` (SPL-7), read and run in a sandbox over the
/// bundled Synodal and the fixture theme. The tests check references, group names and slide
/// counts, never verse text.
@Suite("make, entry modes")
struct EntryModeTests {
    // MARK: - Reading

    @Test func readsTheListsModeAndEntryModes() throws {
        let arguments = try MakeArguments(["list.txt", "--print-deck", "--mode", "lines", "--mode", "2=verse",
                                           "--mode", "3=join", "--mode", "4=lines"])
        #expect(arguments.mode == .joinOneLiners)
        #expect(arguments.entryModes == [
            MakeArguments.EntryMode(entry: 2, mode: .onePerVerse),
            MakeArguments.EntryMode(entry: 3, mode: .joinIfFits),
            MakeArguments.EntryMode(entry: 4, mode: .joinOneLiners),
        ])
        #expect(try MakeArguments(["list.txt", "--print-deck"]).entryModes.isEmpty)
    }

    @Test func readsFillInBothForms() throws {
        let arguments = try MakeArguments(["list.txt", "--print-deck", "--mode", "fill", "--mode", "2=fill"])
        #expect(arguments.mode == .fillSlides)
        #expect(arguments.entryModes == [MakeArguments.EntryMode(entry: 2, mode: .fillSlides)])
        #expect(MakeArguments.name(of: .fillSlides) == "fill")
    }

    @Test func badEntryModesAreErrors() {
        for bad in ["2=fast", "2=", "=verse", "0=verse", "x=join", "2=verse=join"] {
            #expect(throws: ArgumentError("--mode \(bad): write it as <entry>=join|verse|lines|fill, entries counted from 1")) {
                try MakeArguments(["list.txt", "--print-deck", "--mode", bad])
            }
        }
    }

    @Test func usageNamesBothForms() {
        #expect(MakeArguments.usage.contains("[--mode join|verse|lines|fill] [--mode <entry>=join|verse|lines|fill]…"))
    }

    // MARK: - Running

    /// Verse 16 is one line in a 20-character line, verse 17 two: `lines` gives each its own
    /// slide, `join` puts both on one.
    private let fiveLines = FakeMeasurer(charactersPerLine: 20, linesPerBox: 5)

    @Test func theListsModeLinesKeepsALongerVerseAlone() throws {
        let sandbox = try Sandbox(list: "1 Фес 5:16-17")
        defer { sandbox.remove() }

        #expect(sandbox.make(["--print-deck"], measurer: fiveLines).stderr.contains("1 Фессалоникийцам 5:16-17, 1 slide\n"))
        let lines = sandbox.make(["--print-deck", "--mode", "lines"], measurer: fiveLines)
        #expect(lines.exitCode == 0)
        #expect(lines.stderr.contains("1. 1 Фес 5:16-17 → 1 Фессалоникийцам 5:16-17, 2 slides\n"))
    }

    @Test func anEntrysModeChangesOnlyThatEntryAndTheReportNamesIt() throws {
        let sandbox = try Sandbox(list: "1 Фес 5:16-17\n1 Фес 5:16-17\n1 Фес 5:16-17")
        defer { sandbox.remove() }

        let result = sandbox.make(["-o", "Sunday.pro", "--mode", "2=verse"], measurer: fiveLines)

        #expect(result.exitCode == 0)
        #expect(result.stdout == """
            writes for ProPresenter \(ProPresenterVersion.target.description); installed: the same
            1. 1 Фес 5:16-17 → 1 Фессалоникийцам 5:16-17, 1 slide
            2. 1 Фес 5:16-17 → 1 Фессалоникийцам 5:16-17, 2 slides; mode: one verse per slide
            3. 1 Фес 5:16-17 → 1 Фессалоникийцам 5:16-17, 1 slide
            wrote Sunday.pro: 3 groups, 4 slides

            """)
    }

    @Test func bothFormsTogether() throws {
        let sandbox = try Sandbox(list: "1 Фес 5:16-17\n1 Фес 5:16-17\n1 Фес 5:16-17")
        defer { sandbox.remove() }

        let result = sandbox.make(["--print-deck", "--mode", "verse", "--mode", "1=join", "--mode", "3=lines"],
                                  measurer: fiveLines)

        #expect(result.exitCode == 0)
        #expect(result.stderr.contains("""
            1. 1 Фес 5:16-17 → 1 Фессалоникийцам 5:16-17, 1 slide; mode: as many verses as fit
            2. 1 Фес 5:16-17 → 1 Фессалоникийцам 5:16-17, 2 slides
            3. 1 Фес 5:16-17 → 1 Фессалоникийцам 5:16-17, 2 slides; mode: one-line verses together

            """))
    }

    @Test func anEntryInFillModeFillsItsSlidesAndTheReportNamesIt() throws {
        // The same passage twice: the second entry, filled, needs fewer slides.
        let sandbox = try Sandbox(list: "Ин 1:1-5\nИн 1:1-5")
        defer { sandbox.remove() }

        let result = sandbox.make(["--print-deck", "--mode", "2=fill"])
        #expect(result.exitCode == 0)
        let counts = result.stderr.split(separator: "\n").filter { $0.contains("Ин 1:1-5 →") }.map { line in
            Int(line.split(separator: ", ")[1].split(separator: " ")[0]) ?? 0
        }
        #expect(counts.count == 2 && counts[1] < counts[0], "slides per entry: \(counts)")
        let lines = result.stderr.split(separator: "\n").filter { $0.contains("Ин 1:1-5 →") }
        #expect(lines.count == 2 && !lines[0].contains("mode:") && lines[1].hasSuffix("; mode: slides filled, verses run on"))
        // A slide of the filled entry holds a part: the printed deck marks it.
        #expect(result.stdout.contains("split"))
    }

    @Test func anEntrysOwnModeIsNamedEvenWhenItIsTheLists() throws {
        let sandbox = try Sandbox(list: "1 Фес 5:16-17")
        defer { sandbox.remove() }

        let result = sandbox.make(["--print-deck", "--mode", "1=join"], measurer: fiveLines)
        #expect(result.stderr.contains("1. 1 Фес 5:16-17 → 1 Фессалоникийцам 5:16-17, 1 slide; mode: as many verses as fit\n"))
    }

    @Test func aRepeatedEntryModeTakesTheLast() throws {
        let sandbox = try Sandbox(list: "1 Фес 5:16-17")
        defer { sandbox.remove() }

        let result = sandbox.make(["--print-deck", "--mode", "1=verse", "--mode", "1=join"], measurer: fiveLines)
        #expect(result.exitCode == 0)
        #expect(result.stderr.contains("1. 1 Фес 5:16-17 → 1 Фессалоникийцам 5:16-17, 1 slide; mode: as many verses as fit\n"))
    }

    @Test func anEntryTheListLacksIsAnError() throws {
        let sandbox = try Sandbox(list: "Нечто 1:1\nИн 11:35")
        defer { sandbox.remove() }

        let result = sandbox.make(["-o", "Sunday.pro", "--mode", "3=lines"])

        #expect(result == CommandResult(exitCode: 2, stdout: "",
                                        stderr: "error: --mode 3=lines: there is no entry 3; the list has 2 entries\n"))
        #expect(!FileManager.default.fileExists(atPath: sandbox.outFile.path))
    }

    @Test func withoutTheOptionsNoLineNamesAMode() throws {
        let sandbox = try Sandbox(list: "Ин 11:35\nНечто 1:1")
        defer { sandbox.remove() }

        let result = sandbox.make(["-o", "Sunday.pro"])
        #expect(result.exitCode == 1)
        #expect(!result.stdout.contains("mode:"))
    }
}
