import Foundation
import ProPresenterFixtures
import ProPresenterFormat
import ProPresenterSchema
@testable import SlidesCLI
import SlidesCore
import Testing
import TestSupport

/// `slides-cli make`, run as a function in a sandbox (a made-up home folder and temporary
/// folders) over the bundled Synodal and the fixture theme. The only Bible text in the expected
/// output is that of three short verses, which `--print-deck` has to show.
@Suite("make")
struct MakeCommandTests {
    private let target = ProPresenterVersion.target.description

    @Test func writesAValidatedPresentation() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35\n1 Фес 5:16-17")
        defer { sandbox.remove() }

        let result = await sandbox.make(["-o", sandbox.outFile.path])

        #expect(result == CommandResult(exitCode: 0, stdout: """
            writes for ProPresenter \(target); installed: the same
            1. Ин 11:35 → Иоанна 11:35, 1 slide
            2. 1 Фес 5:16-17 → 1 Фессалоникийцам 5:16-17, 2 slides
            wrote Sunday.pro: 2 groups, 3 slides

            """, stderr: ""))
        let data = try Data(contentsOf: sandbox.outFile)
        let themeFile = try ProThemeFile(data: BasicThemeFixture.data())
        #expect(ProPresentationFile.issues(in: data, themeFile: themeFile).isEmpty)
        let presentation = try RVData_Presentation(serializedBytes: data)
        #expect(presentation.name == "list")
        #expect(presentation.cueGroups.map(\.group.name) == ["Иоанна 11:35", "1 Фессалоникийцам 5:16-17"])
        #expect(presentation.cues.map { $0.actions.first?.label.text ?? "" }
                == ["Иоанна 11:35", "1 Фессалоникийцам 5:16", "1 Фессалоникийцам 5:17"])
    }

    @Test func nameOptionNamesThePresentation() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35")
        defer { sandbox.remove() }

        #expect(await sandbox.make(["-o", sandbox.outFile.path, "--name", "Sunday service"]).exitCode == 0)
        #expect(try RVData_Presentation(serializedBytes: Data(contentsOf: sandbox.outFile)).name == "Sunday service")
    }

    @Test func printDeckIsStableAndLiteral() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35\n1 Фес 5:16-17")
        defer { sandbox.remove() }

        let result = await sandbox.make(["--print-deck", "--color", "2=#3A7BD5"])

        // The verse box is 20 characters wide: 16 and 17 together take 19 + 1 + 23 characters,
        // more than its 2 lines. The fake's lines are 1 pt high, so every reference box rises to its
        // verse box's top (OUT-18).
        #expect(result.exitCode == 0)
        #expect(result.stdout == """
            # list
            ## Иоанна 11:35  #C62839
            - Иоанна 11:35
                Reference: Иоанна 11:35 (1 line) (moved up 641 pt)
                bibleVerse: ⁽³⁵⁾Иисус прослезился. (1 line)
            ## 1 Фессалоникийцам 5:16-17  #3A7BD5
            - 1 Фессалоникийцам 5:16
                Reference: 1 Фессалоникийцам 5:16 (1 line) (moved up 641 pt)
                bibleVerse: ⁽¹⁶⁾Всегда радуйтесь. (1 line)
            - 1 Фессалоникийцам 5:17
                Reference: 1 Фессалоникийцам 5:17 (1 line) (moved up 641 pt)
                bibleVerse: ⁽¹⁷⁾Непрестанно молитесь. (2 lines)

            """)
        // The report goes to standard error, so the deck alone can be diffed.
        #expect(result.stderr.hasPrefix("writes for ProPresenter \(target); installed: the same\n1. Ин 11:35"))
        #expect(await sandbox.make(["--print-deck", "--color", "2=#3A7BD5"]).stdout == result.stdout)
        #expect(try FileManager.default.contentsOfDirectory(atPath: sandbox.outFolder.path).isEmpty)
    }

    @Test func printDeckShowsIssuesAndWithoutNumbers() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35")
        defer { sandbox.remove() }

        // The verse doesn't fit the 10-character verse box: it is split, and its second word
        // alone is still too wide. The fake's 1-pt lines lift the reference to the verse box's top.
        let tiny = FakeMeasurer(charactersPerLine: 10, linesPerBox: 1)
        let result = await sandbox.make(["--print-deck", "--no-verse-numbers"], measurer: tiny)

        #expect(result.stdout == """
            # list
            ## Иоанна 11:35  #C62839
            - Иоанна 11:35
                Reference: Иоанна 11:35 (2 lines) (moved up 641 pt) ! overflow
                bibleVerse: Иисус (1 line) ! split
            - Иоанна 11:35
                Reference: Иоанна 11:35 (2 lines) (moved up 641 pt) ! overflow
                bibleVerse: прослезился. (2 lines) ! overflow, split

            """)
    }

    // MARK: - The reference box follows the text (OUT-18)

    /// The fake measurer's lines are 1 pt high, so in the fixture's 676-pt verse box a short
    /// verse leaves hundreds of lines empty and the reference rises to the verse box's top:
    /// 695.7 − 54.8 = 640.9 pt. The mark is on the moved box's line only.
    @Test func printedDeckMarksAMovedReferenceBox() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35")
        defer { sandbox.remove() }

        let result = await sandbox.make(["--print-deck"])

        #expect(result.stdout == """
            # list
            ## Иоанна 11:35  #C62839
            - Иоанна 11:35
                Reference: Иоанна 11:35 (1 line) (moved up 641 pt)
                bibleVerse: ⁽³⁵⁾Иисус прослезился. (1 line)

            """)
    }

    /// The mark comes before the issues.
    @Test func markComesBeforeTheIssues() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35")
        defer { sandbox.remove() }

        let tiny = FakeMeasurer(charactersPerLine: 20, linesPerBox: 2, perBoxName: ["Reference": (5, 1)])
        let result = await sandbox.make(["--print-deck"], measurer: tiny)

        #expect(result.stdout.contains("    Reference: Иоанна 11:35 (3 lines) (moved up 641 pt) ! overflow\n"))
    }

    @Test func fixedReferenceKeepsEveryLayoutFrame() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35")
        defer { sandbox.remove() }

        let printed = await sandbox.make(["--print-deck", "--fixed-reference"])
        #expect(printed.stdout == """
            # list
            ## Иоанна 11:35  #C62839
            - Иоанна 11:35
                Reference: Иоанна 11:35 (1 line)
                bibleVerse: ⁽³⁵⁾Иисус прослезился. (1 line)

            """)

        #expect(await sandbox.make(["-o", sandbox.outFile.path, "--fixed-reference"]).exitCode == 0)
        let presentation = try RVData_Presentation(serializedBytes: Data(contentsOf: sandbox.outFile))
        let layout = BasicThemeFixture.document().slides[0].baseSlide.elements.map(\.element.bounds)
        #expect(presentation.cues[0].actions[0].slide.presentation.baseSlide.elements.map(\.element.bounds) == layout)
    }

    @Test func referenceFollowsTheTextInTheWrittenFileByDefault() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35")
        defer { sandbox.remove() }

        #expect(await sandbox.make(["-o", sandbox.outFile.path]).exitCode == 0)
        let presentation = try RVData_Presentation(serializedBytes: Data(contentsOf: sandbox.outFile))
        let elements = presentation.cues[0].actions[0].slide.presentation.baseSlide.elements.map(\.element)
        let reference = try #require(elements.first { $0.name == "Reference" })
        let verse = try #require(elements.first { $0.name == "bibleVerse" })
        #expect(reference.bounds.origin.y == verse.bounds.origin.y)
    }

    @Test func reportListsEntriesAndFlaggedSlides() async throws {
        let sandbox = try Sandbox(list: "Ин 11:34-35\nНечто 1:1\nИн 99:1")
        defer { sandbox.remove() }

        let result = await sandbox.make(["-o", sandbox.outFile.path])

        // Verse 34 is longer than the verse box's 40 characters: it is split in two.
        #expect(result.stdout == """
            writes for ProPresenter \(target); installed: the same
            1. Ин 11:34-35 → Иоанна 11:34-35, 3 slides
               slide 1 "Иоанна 11:34": bibleVerse split
               slide 2 "Иоанна 11:34": bibleVerse split
            2. Нечто 1:1 → not read: no book called "Нечто"
            3. Ин 99:1 → failed: no chapter 99 in Иоанна
            wrote Sunday.pro: 1 group, 3 slides; 2 entries left out

            """)
    }

    @Test func failingEntryStillWritesTheOthersWithExitCode1() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35; 11:99\nИн 11:35")
        defer { sandbox.remove() }

        let result = await sandbox.make(["-o", sandbox.outFile.path])

        #expect(result.exitCode == 1)
        #expect(result.stdout.contains("2. Ин 11:99 → failed: no verse 99 in Иоанна 11: the chapter ends at verse 57\n"))
        #expect(result.stdout.hasSuffix("wrote Sunday.pro: 2 groups, 2 slides; 1 entry left out\n"))
        let presentation = try RVData_Presentation(serializedBytes: Data(contentsOf: sandbox.outFile))
        #expect(presentation.cueGroups.map(\.group.name) == ["Иоанна 11:35", "Иоанна 11:35"])
    }

    /// IN-5: the report's line for an unknown book adds the suggestions.
    @Test func reportSaysWhatWasProbablyMeant() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35\nИоана 3:16")
        defer { sandbox.remove() }

        let result = await sandbox.make(["-o", sandbox.outFile.path])

        #expect(result.stdout.contains("2. Иоана 3:16 → not read: no book called \"Иоана\"; did you mean Иоанна or Иона?\n"))
    }

    /// A comma before another book's name ends an entry: each one is counted and numbered, and
    /// one without a name takes the book before it.
    @Test func entriesOnOneLineAreNumberedLikeAnyOther() async throws {
        let sandbox = try Sandbox(list: "• Ин 11:35, Нечто 1:1; 11:35\nИн 11:35")
        defer { sandbox.remove() }

        let result = await sandbox.make(["-o", sandbox.outFile.path])

        #expect(result.stdout.contains("""
            1. Ин 11:35 → Иоанна 11:35, 1 slide
            2. Нечто 1:1 → not read: no book called "Нечто"
            3. Нечто 11:35 → not read: no book called "Нечто"
            4. Ин 11:35 → Иоанна 11:35, 1 slide

            """))
        #expect(result.stdout.hasSuffix("wrote Sunday.pro: 2 groups, 2 slides; 2 entries left out\n"))
    }

    @Test func everyEntryFailingWritesNothing() async throws {
        let sandbox = try Sandbox(list: "Нечто 1:1\nИн 99:1")
        defer { sandbox.remove() }

        let result = await sandbox.make(["-o", sandbox.outFile.path])

        #expect(result.exitCode == 2)
        #expect(result.stdout.contains("1. Нечто 1:1 → not read"))
        #expect(result.stderr == "error: nothing written: no entry of the list gives slides\n")
        #expect(!FileManager.default.fileExists(atPath: sandbox.outFile.path))
    }

    @Test func refusesAProPresenterFolderBeforeDoingAnything() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35")
        defer { sandbox.remove() }
        let link = sandbox.root.appendingPathComponent("shortcut")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: sandbox.home.appendingPathComponent("Documents"))

        // The current folder is the sandbox's `out`.
        for output in [link.path + "/ProPresenter/Sunday.pro", "../home/documents/PROPRESENTER/Sunday.pro",
                       sandbox.outFolder.path + "/../home/Documents/ProPresenter/Library/Sunday.pro"] {
            // A list file that doesn't exist: the refusal comes before the list is read.
            let result = await SlidesTool.run(["make", "missing.txt", "-o", output, "--theme", sandbox.themeFile.path],
                                        environment: sandbox.environment())
            #expect(result == CommandResult(exitCode: 2, stdout: "", stderr: """
                error: refused: "Sunday.pro" would be inside ~/Documents/ProPresenter, and nothing is ever written into ProPresenter's folders

                """), "\(output)")
        }
        #expect(sandbox.temporaryFolders.isEmpty)
        #expect(try FileManager.default.contentsOfDirectory(atPath: sandbox.proPresenterFolder.path).isEmpty)
    }

    @Test func existingFileNeedsForce() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35")
        defer { sandbox.remove() }
        try Data("old".utf8).write(to: sandbox.outFile)

        let refused = await sandbox.make(["-o", "Sunday.pro"])
        #expect(refused == CommandResult(exitCode: 2, stdout: "",
                                         stderr: "error: Sunday.pro exists; add --force to replace it\n"))
        #expect(try Data(contentsOf: sandbox.outFile) == Data("old".utf8))
        #expect(sandbox.temporaryFolders.isEmpty)

        #expect(await sandbox.make(["-o", "Sunday.pro", "--force"]).exitCode == 0)
        #expect(try RVData_Presentation(serializedBytes: Data(contentsOf: sandbox.outFile)).cueGroups.count == 1)
    }

    @Test func breaksBecomeNewSlides() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35\n1 Фес 5:16-18")
        defer { sandbox.remove() }
        let wide = FakeMeasurer(charactersPerLine: 200, linesPerBox: 5)

        #expect(await sandbox.make(["-o", "Sunday.pro"], measurer: wide).stdout.contains("1 Фессалоникийцам 5:16-18, 1 slide\n"))
        let result = await sandbox.make(["-o", "Sunday.pro", "--force", "--break", "2=17", "--break", "2=5:18"], measurer: wide)

        #expect(result.exitCode == 0)
        let presentation = try RVData_Presentation(serializedBytes: Data(contentsOf: sandbox.outFile))
        #expect(presentation.cues.map { $0.actions.first?.label.text ?? "" }
                == ["Иоанна 11:35", "1 Фессалоникийцам 5:16", "1 Фессалоникийцам 5:17", "1 Фессалоникийцам 5:18"])
    }

    @Test func joinPullsAVerseBackAndAloneGivesItASlide() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35\n1 Фес 5:16-18")
        defer { sandbox.remove() }
        let wide = FakeMeasurer(charactersPerLine: 200, linesPerBox: 5)
        func labels() throws -> [String] {
            try RVData_Presentation(serializedBytes: Data(contentsOf: sandbox.outFile)).cues.map { $0.actions.first?.label.text ?? "" }
        }

        // One line of 30: 16 (19 characters with its number) and 17 (23) each fit alone, not
        // together; joined by hand, 17 overflows 16's slide and is still joined.
        let narrow = FakeMeasurer(charactersPerLine: 30, linesPerBox: 1)
        #expect(await sandbox.make(["-o", "Sunday.pro"], measurer: narrow).exitCode == 0)
        #expect(try labels().prefix(3) == ["Иоанна 11:35", "1 Фессалоникийцам 5:16", "1 Фессалоникийцам 5:17"])
        let joined = await sandbox.make(["-o", "Sunday.pro", "--force", "--join", "2=17"], measurer: narrow)
        #expect(joined.exitCode == 0)
        #expect(try labels().prefix(2) == ["Иоанна 11:35", "1 Фессалоникийцам 5:16-17"])

        // In a wide box all three share a slide; 17 alone splits it in three.
        let alone = await sandbox.make(["-o", "Sunday.pro", "--force", "--alone", "2=17"], measurer: wide)
        #expect(alone.exitCode == 0)
        #expect(try labels() == ["Иоанна 11:35", "1 Фессалоникийцам 5:16", "1 Фессалоникийцам 5:17",
                                 "1 Фессалоникийцам 5:18"])
    }

    @Test func aVerseInTwoOfTheOptionsIsAnError() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35\n1 Фес 5:16-18")
        defer { sandbox.remove() }

        let result = await sandbox.make(["-o", "Sunday.pro", "--break", "2=17", "--join", "2=5:17"])

        #expect(result == CommandResult(exitCode: 2, stdout: "", stderr:
            "error: --join 2=5:17: verse 5:17 of entry 2 \"1 Фес 5:16-18\" is also given to --break\n"))
        #expect(!FileManager.default.fileExists(atPath: sandbox.outFile.path))
        // The same verse twice in one option is no conflict.
        #expect(await sandbox.make(["-o", "Sunday.pro", "--alone", "2=17", "--alone", "2=17"]).exitCode == 0)
    }

    @Test func joinOnAnEntrysFirstVerseSaysSo() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35\n1 Фес 5:16-18")
        defer { sandbox.remove() }

        let result = await sandbox.make(["-o", "Sunday.pro", "--join", "2=16"])

        #expect(result.exitCode == 0)
        #expect(result.stdout.split(separator: "\n").contains(
            "note: --join 2=16: verse 16 is the first verse of entry 2 \"1 Фес 5:16-18\", which has no slide before it to join"))
    }

    @Test(arguments: [
        ("Нечто 1:1\nИн 11:35", "--join", "1=3",
         "error: --join 1=3: entry 1 \"Нечто 1:1\" gives no slides, so it has no verse to break at\n"),
        ("Нечто 1:1\nИн 11:35", "--alone", "2=36", "error: --alone 2=36: entry 2 \"Ин 11:35\" has no verse 36\n"),
        ("Нечто 1:1\nИн 11:35", "--alone", "3=1", "error: --alone 3=1: there is no entry 3; the list has 2 entries\n"),
    ])
    func joinAndAloneErrorsNameTheirOption(list: String, option: String, value: String, message: String) async throws {
        let sandbox = try Sandbox(list: list)
        defer { sandbox.remove() }

        #expect(await sandbox.make(["-o", "Sunday.pro", option, value]) == CommandResult(exitCode: 2, stdout: "", stderr: message))
    }

    @Test(arguments: [
        ("Нечто 1:1\nИн 11:35", "1=3", "error: --break 1=3: entry 1 \"Нечто 1:1\" gives no slides, so it has no verse to break at\n"),
        ("Нечто 1:1\nИн 11:35", "3=1", "error: --break 3=1: there is no entry 3; the list has 2 entries\n"),
        ("Нечто 1:1\nИн 11:35", "2=36", "error: --break 2=36: entry 2 \"Ин 11:35\" has no verse 36\n"),
        ("Нечто 1:1\nИн 11:35", "2=12:35", "error: --break 2=12:35: entry 2 \"Ин 11:35\" has no verse 12:35\n"),
    ])
    func breakErrorsNameTheEntryAndWriteNothing(list: String, break: String, message: String) async throws {
        let sandbox = try Sandbox(list: list)
        defer { sandbox.remove() }

        let result = await sandbox.make(["-o", "Sunday.pro", "--break", `break`])

        #expect(result == CommandResult(exitCode: 2, stdout: "", stderr: message))
        #expect(!FileManager.default.fileExists(atPath: sandbox.outFile.path))
    }

    /// An entry that spans chapters: the passage is built from the reference directly, and the
    /// break set the way the command sets it.
    @Test func aVerseWithoutItsChapterInAnEntryThatSpansChaptersIsAnError() async throws {
        let source = try BundledTranslations.load("russyn")
        let span = Reference.Span(start: .init(chapter: 11, verse: 57), end: .init(chapter: 12, verse: 1))
        let passage = try PassageBuilder.passage(for: Reference(book: Book(code: "JHN")!, spans: [span]),
                                                 typedIn: source, from: [source])
        var job = Job(name: "list", entries: [ListEntry(text: "Ин 11:57-12:1")])
        let results: [ListEntry.ID: Job.EntryResult] = [job.entries[0].id: .planned(passage)]

        #expect(throws: MakeCommand.Failure(message:
            "--break 1=1: entry 1 \"Ин 11:57-12:1\" spans chapters; write the verse with its chapter, as 12:1")) {
            try MakeCommand.apply(.init(entry: 1, verses: [.init(chapter: nil, verse: 1)]), to: &job, results: results)
        }
        #expect(throws: MakeCommand.Failure(message: "--break 1=2: entry 1 \"Ин 11:57-12:1\" has no verse 2")) {
            try MakeCommand.apply(.init(entry: 1, verses: [.init(chapter: nil, verse: 2)]), to: &job, results: results)
        }
        try MakeCommand.apply(.init(entry: 1, verses: [.init(chapter: 12, verse: 1)]), to: &job, results: results)
        #expect(job.entries[0].overrides == [passage.units[1].id: .newSlide])
    }

    @Test func colorsApplyToTheirEntries() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35\nИн 11:35\nИн 11:35")
        defer { sandbox.remove() }

        #expect(await sandbox.make(["-o", "Sunday.pro", "--color", "2=#3A7BD5"]).exitCode == 0)

        let presentation = try RVData_Presentation(serializedBytes: Data(contentsOf: sandbox.outFile))
        let colors = presentation.cueGroups.map { group in
            [group.group.color.red, group.group.color.green, group.group.color.blue].map { Int(($0 * 255).rounded()) }
        }
        // The palette's first two colors go to the entries without one.
        #expect(colors == [[0xC6, 0x28, 0x39], [0x3A, 0x7B, 0xD5], [0x25, 0x63, 0xD9]])

        let outOfRange = await sandbox.make(["-o", "Sunday.pro", "--force", "--color", "4=#3A7BD5"])
        #expect(outOfRange == CommandResult(exitCode: 2, stdout: "",
                                            stderr: "error: --color 4=#3A7BD5: there is no entry 4; the list has 3 entries\n"))
    }

    /// A `--color` for an entry left out and a `--break` at an entry's first verse change
    /// nothing: each says so in one line, and the run goes on.
    @Test func colorAndBreakThatChangeNothingSaySo() async throws {
        let sandbox = try Sandbox(list: "Нечто 1:1\nИн 11:35\n1 Фес 5:16-18")
        defer { sandbox.remove() }
        let wide = FakeMeasurer(charactersPerLine: 200, linesPerBox: 5)

        let result = await sandbox.make(["-o", "Sunday.pro", "--color", "1=#3A7BD5", "--break", "3=16,17"], measurer: wide)

        #expect(result.exitCode == 1)
        let lines = result.stdout.split(separator: "\n").map(String.init)
        #expect(lines.contains("note: --color 1=#3A7BD5: entry 1 \"Нечто 1:1\" gives no slides, so its color is unused"))
        #expect(lines.contains("note: --break 3=16,17: verse 16 is the first verse of entry 3 \"1 Фес 5:16-18\", which starts a slide anyway"))
        #expect(lines.last == "wrote Sunday.pro: 2 groups, 3 slides; 1 entry left out")
    }

    @Test func themeIsReadFromACopy() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35")
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: sandbox.themeFile.deletingLastPathComponent().path)
            sandbox.remove()
        }
        let themeFolder = sandbox.themeFile.deletingLastPathComponent()
        try FileManager.default.setAttributes([.posixPermissions: 0o444], ofItemAtPath: sandbox.themeFile.path)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: themeFolder.path)

        #expect(await sandbox.make(["-o", "Sunday.pro"]).exitCode == 0)

        #expect(sandbox.temporaryFolders.count == 1)
        // The copy is removed once read.
        #expect(!FileManager.default.fileExists(atPath: sandbox.temporaryFolders[0].path))
        #expect(try FileManager.default.contentsOfDirectory(atPath: themeFolder.path) == ["Theme"])
    }

    @Test func notAThemeIsAClearError() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35", theme: Data("not a theme".utf8))
        defer { sandbox.remove() }

        #expect(await sandbox.make(["-o", "Sunday.pro"]) == CommandResult(exitCode: 2, stdout: "", stderr: """
            error: the theme file "Theme" can't be used: it can't be read as a ProPresenter theme

            """))
        #expect(!FileManager.default.fileExists(atPath: sandbox.outFile.path))
    }

    @Test func themeWithoutTheBibleLayoutsIsAClearError() async throws {
        var document = BasicThemeFixture.document()
        document.slides[0].name = "Something else"
        let sandbox = try Sandbox(list: "Ин 11:35", theme: try document.serializedData())
        defer { sandbox.remove() }

        #expect(await sandbox.make(["-o", "Sunday.pro"]) == CommandResult(exitCode: 2, stdout: "", stderr: """
            error: the theme file "Theme" can't be used: it has no layout named "BibleVerses Regular"

            """))
    }

    @Test func missingThemeOrListOrTranslationIsAClearError() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35")
        defer { sandbox.remove() }

        let noTheme = await SlidesTool.run(["make", sandbox.listFile.path, "-o", "a.pro", "--theme", "nowhere/Theme"],
                                     environment: sandbox.environment())
        #expect(noTheme == CommandResult(exitCode: 2, stdout: "", stderr: "error: can't find the theme file \"Theme\"\n"))
        // Without --theme, the church's theme in the (made-up) home folder, which isn't there.
        let defaultTheme = await SlidesTool.run(["make", sandbox.listFile.path, "-o", "a.pro"], environment: sandbox.environment())
        #expect(defaultTheme == CommandResult(exitCode: 2, stdout: "", stderr: "error: can't find the theme file \"Theme\"\n"))
        let noList = await SlidesTool.run(["make", "missing.txt", "-o", "a.pro", "--theme", sandbox.themeFile.path],
                                    environment: sandbox.environment())
        #expect(noList == CommandResult(exitCode: 2, stdout: "", stderr: "error: can't read the list file \"missing.txt\"\n"))
        #expect(await sandbox.make(["-o", "a.pro", "--translation", "nkjv"]) == CommandResult(exitCode: 2, stdout: "", stderr: """
            error: no bundled translation "nkjv"; the bundled ones: russyn, kjv

            """))
        #expect(try FileManager.default.contentsOfDirectory(atPath: sandbox.outFolder.path).isEmpty)
    }

    // MARK: - Two translations and the typed-in numbering

    @Test func secondTranslationUsesTheTwoLanguageLayout() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35")
        defer { sandbox.remove() }

        let result = await sandbox.make(["--print-deck", "--translation", "russyn", "--translation2", "kjv"])

        #expect(result.exitCode == 0)
        #expect(result.stdout == """
            # list
            ## Иоанна 11:35  #C62839
            - Иоанна 11:35
                bibleVerse_main (language 1): ⁽³⁵⁾Иисус прослезился. (1 line)
                reference_main (language 1): Иоанна 11:35 (1 line) (moved up 437 pt)
                bibleVerse_de (language 2): ⁽³⁵⁾Jesus wept. (1 line)
                reference_de (language 2): John 11:35 (1 line) (moved up 437 pt)

            """)
    }

    /// The same Bible twice is allowed: two boxes with the same text.
    @Test func theSameTranslationTwiceShowsItTwice() async throws {
        let sandbox = try Sandbox(list: "John 11:35")
        defer { sandbox.remove() }

        let result = await sandbox.make(["-o", "Sunday.pro", "--translation", "kjv", "--translation2", "kjv"])

        #expect(result.exitCode == 0)
        let presentation = try RVData_Presentation(serializedBytes: Data(contentsOf: sandbox.outFile))
        #expect(presentation.cueGroups.map(\.group.name) == ["John 11:35"])
        let printed = await sandbox.make(["--print-deck", "--translation", "kjv", "--translation2", "kjv"]).stdout
        #expect(printed.contains("    bibleVerse_main (language 1): ⁽³⁵⁾Jesus wept. (1 line)\n"))
        #expect(printed.contains("    bibleVerse_de (language 2): ⁽³⁵⁾Jesus wept. (1 line)\n"))
    }

    /// Typed in the KJV's numbering, shown in the Synodal only: `Ps 23` is Synodal Psalm 22, and
    /// `--break` counts the KJV's verses.
    @Test func typedInATranslationThatIsNotShown() async throws {
        let sandbox = try Sandbox(list: "Ps 23:1-6")
        defer { sandbox.remove() }
        let wide = FakeMeasurer(charactersPerLine: 200, linesPerBox: 5)

        let result = await sandbox.make(["--print-deck", "--translation", "russyn", "--typed-in", "kjv", "--break", "1=3"],
                                  measurer: wide)

        #expect(result.exitCode == 0)
        let lines = result.stdout.split(separator: "\n").map(String.init)
        #expect(lines.filter { $0.hasPrefix("#") || $0.hasPrefix("-") }
                == ["# list", "## Псалом 22:1-6  #C62839", "- Псалом 22:1-2", "- Псалом 22:3-6"])
        #expect(lines.contains { $0.hasPrefix("    bibleVerse: ⁽¹⁾Господь — Пастырь мой;") })
        #expect(!lines.contains { $0.contains("bibleVerse_de") })
    }

    @Test func unknownTranslationsNameTheirOption() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35")
        defer { sandbox.remove() }

        #expect(await sandbox.make(["-o", "a.pro", "--translation2", "nkjv"]) == CommandResult(exitCode: 2, stdout: "", stderr: """
            error: --translation2: no bundled translation "nkjv"; the bundled ones: russyn, kjv

            """))
        #expect(await sandbox.make(["-o", "a.pro", "--translation2", "kjv", "--typed-in", "x"]) == CommandResult(exitCode: 2, stdout: "", stderr: """
            error: --typed-in: no bundled translation "x"; the bundled ones: russyn, kjv

            """))
        #expect(try FileManager.default.contentsOfDirectory(atPath: sandbox.outFolder.path).isEmpty)
    }

    @Test func badArgumentsPrintTheUsage() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35")
        defer { sandbox.remove() }

        let result = await SlidesTool.run(["make", "list.txt"], environment: sandbox.environment())
        #expect(result == CommandResult(exitCode: 2, stdout: "", stderr: """
            error: give either -o <file.pro> or --print-deck
            \(MakeArguments.usage)

            """))
        let unknown = await SlidesTool.run(["build"], environment: sandbox.environment())
        #expect(unknown.exitCode == 2)
        #expect(unknown.stderr.hasPrefix("error: unknown command build\n"))
        #expect(await SlidesTool.run([], environment: sandbox.environment()).exitCode == 2)
    }

    @Test func showsTargetVersionAndWarnsWhenInstalledDiffers() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35")
        defer { sandbox.remove() }
        let older = ProPresenterVersion(major: 20, minor: 1, patch: 0, build: "1")

        let differs = await sandbox.make(["-o", "a.pro"], installed: .differs(installed: older))
        #expect(differs.stdout.hasPrefix("writes for ProPresenter \(target); warning: the installed ProPresenter is 20.1\n"))
        let missing = await sandbox.make(["-o", "b.pro"], installed: .notInstalled)
        #expect(missing.stdout.hasPrefix("writes for ProPresenter \(target); no ProPresenter is installed on this Mac\n"))
        #expect(differs.exitCode == 0 && missing.exitCode == 0)
    }
}
