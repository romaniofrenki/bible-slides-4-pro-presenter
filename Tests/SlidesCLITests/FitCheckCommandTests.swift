import AppKit
import Foundation
@testable import SlidesCLI
import SlidesCore
import Testing
import TestSupport

/// `slides-cli fit-check`: the logic over a made-up oracle file (made-up words, RTF written by
/// the styler as ProPresenter stores it) with the fake measurer, and once over the real oracle
/// files with TextKit. The real files hold copyrighted text: the output must never show it.
@Suite("fit-check")
struct FitCheckCommandTests {
    /// Verse boxes hold 2 lines of 10 characters.
    private static let measurer = FakeMeasurer(charactersPerLine: 10, linesPerBox: 2)

    /// One box of an oracle file, as spikes/fit/oracle_extract.py writes it.
    private struct Entry {
        var group: String
        var gi: Int
        var name = "bibleVerse"
        var text: BoxText
    }

    /// Three groups, a Reference box beside every verse box:
    /// 1. slide 1 fits (17 characters) and with "delta" wouldn't (23): a point that matches;
    /// 2. slide 1 fits (6) and with "ef" still would (9): the unsafe side;
    /// 3. slide 1 overflows (26): the safe side.
    private static let mixed: [Entry] = [
        Entry(group: "Madeup 1:1-2", gi: 0, text: BoxText([.init(text: "alpha beta gamma", verseNumber: 1)])),
        Entry(group: "Madeup 1:1-2", gi: 0, name: "Reference", text: BoxText(plain: "Madeup 1:1")),
        Entry(group: "Madeup 1:1-2", gi: 0, text: BoxText([.init(text: "delta epsilon"), .init(text: "zeta", verseNumber: 2)])),
        Entry(group: "Madeup 1:1-2", gi: 0, name: "Reference", text: BoxText(plain: "Madeup 1:1-2")),
        Entry(group: "Madeup 2:1", gi: 1, text: BoxText([.init(text: "ab cd", verseNumber: 1)])),
        Entry(group: "Madeup 2:1", gi: 1, text: BoxText([.init(text: "ef gh")])),
        Entry(group: "Madeup 3:1", gi: 2, text: BoxText([.init(text: "abcdefghij klmnopqrst uvw", verseNumber: 1)])),
        Entry(group: "Madeup 3:1", gi: 2, text: BoxText([.init(text: "xyz")])),
    ]

    @Test func reportsMatchesAndMismatchesOnBothSides() async throws {
        let sandbox = try Sandbox(list: "")
        defer { sandbox.remove() }
        try Self.write(Self.mixed, to: sandbox.root.appendingPathComponent("made-up.slides.json"))

        let result = await SlidesTool.run(["fit-check", sandbox.root.appendingPathComponent("made-up.slides.json").path],
                                    environment: sandbox.environment(measurer: Self.measurer))

        #expect(result == CommandResult(exitCode: 1, stdout: """
            made-up.slides.json: 3 split points, 2 mismatches
               Madeup 1:1-2 | bibleVerse | slide 1: 2 lines (2.0 pt), with the next word 3 lines (3.0 pt), room 200.0 pt: ok
               Madeup 2:1 | bibleVerse | slide 1: 1 line (1.0 pt), with the next word 1 line (1.0 pt), room 200.0 pt: \
            MISMATCH, fits with the next word, which ProPresenter moved on
               Madeup 3:1 | bibleVerse | slide 1: 3 lines (3.0 pt), with the next word 3 lines (3.0 pt), room 200.0 pt: \
            MISMATCH, overflows, but ProPresenter kept it
            3 split points, 2 mismatches

            """, stderr: ""))
        for word in ["alpha", "delta", "ab cd", "ef gh", "abcdefghij", "xyz"] {
            #expect(!result.stdout.contains(word), "the output shows the slides' text: \(word)")
        }
    }

    @Test func passesWhenEveryPointMatches() async throws {
        let sandbox = try Sandbox(list: "")
        defer { sandbox.remove() }
        try Self.write(Array(Self.mixed.prefix(4)), to: sandbox.root.appendingPathComponent("one.slides.json"))

        // A relative path, from the current folder.
        let result = await SlidesTool.run(["fit-check", "../one.slides.json"], environment: sandbox.environment(measurer: Self.measurer))

        #expect(result.exitCode == 0)
        #expect(result.stdout.hasSuffix("\n1 split point, 0 mismatches\n"))
        #expect(result.stdout.hasPrefix("one.slides.json: 1 split point, 0 mismatches\n"))
    }

    @Test func noSplitPointIsAFailure() async throws {
        let sandbox = try Sandbox(list: "")
        defer { sandbox.remove() }
        let file = sandbox.root.appendingPathComponent("whole-verses.slides.json")
        try Self.write([
            Entry(group: "Madeup 4:1-2", gi: 0, text: BoxText([.init(text: "alpha", verseNumber: 1)])),
            Entry(group: "Madeup 4:1-2", gi: 0, text: BoxText([.init(text: "beta", verseNumber: 2)])),
        ], to: file)

        let result = await SlidesTool.run(["fit-check", file.path], environment: sandbox.environment(measurer: Self.measurer))

        #expect(result == CommandResult(exitCode: 1, stdout: """
            whole-verses.slides.json: 0 split points, 0 mismatches
            0 split points, 0 mismatches

            """, stderr: ""))
    }

    /// A later save repeats an earlier file's groups: counted once, in the first file.
    @Test func groupsRepeatedFromAnEarlierFileAreSkipped() async throws {
        let sandbox = try Sandbox(list: "")
        defer { sandbox.remove() }
        let first = sandbox.root.appendingPathComponent("a.slides.json")
        let second = sandbox.root.appendingPathComponent("b.slides.json")
        try Self.write(Array(Self.mixed.prefix(4)), to: first)
        try Self.write(Array(Self.mixed.prefix(4)) + Array(Self.mixed[4...5]).map { var entry = $0; entry.gi = 1; return entry },
                       to: second)

        let result = await SlidesTool.run(["fit-check", first.path, second.path], environment: sandbox.environment(measurer: Self.measurer))

        let lines = result.stdout.split(separator: "\n").map(String.init)
        #expect(lines.contains("b.slides.json: 1 split point, 1 mismatch; 1 group repeats an earlier file's, skipped"))
        #expect(lines.last == "2 split points, 1 mismatch")
        #expect(result.exitCode == 1)
    }

    @Test func badArgumentsAndUnreadableFiles() async throws {
        let sandbox = try Sandbox(list: "")
        defer { sandbox.remove() }
        let environment = sandbox.environment(measurer: Self.measurer)

        let none = await SlidesTool.run(["fit-check"], environment: environment)
        #expect(none == CommandResult(exitCode: 2, stdout: "", stderr: "error: no oracle file given\n\(FitCheckCommand.usage)\n"))
        let option = await SlidesTool.run(["fit-check", "--fast"], environment: environment)
        #expect(option.exitCode == 2 && option.stderr.hasPrefix("error: unknown option --fast\n"))
        let missing = await SlidesTool.run(["fit-check", "missing.slides.json"], environment: environment)
        #expect(missing == CommandResult(exitCode: 2, stdout: "", stderr: "error: can't read the oracle file \"missing.slides.json\"\n"))
        try Data("not json".utf8).write(to: sandbox.root.appendingPathComponent("bad.slides.json"))
        let bad = await SlidesTool.run(["fit-check", "../bad.slides.json"], environment: environment)
        #expect(bad == CommandResult(exitCode: 2, stdout: "", stderr: "error: can't read the oracle file \"bad.slides.json\"\n"))
    }

    @Test func unknownCommandShowsEveryCommand() async throws {
        let sandbox = try Sandbox(list: "")
        defer { sandbox.remove() }

        let result = await SlidesTool.run(["build"], environment: sandbox.environment())
        #expect(result.stderr == "error: unknown command build\n\(MakeArguments.usage)\n\(OnlineCommand.usage)\n\(FitCheckCommand.usage)\n")
    }

    /// E04-T04: the real oracle files with the app's TextKit measurer, as the Mac mini will run
    /// them; runs only where the oracle folder exists, which it does on the MacBook. Round 1's
    /// committed boxes (spikes/fit/boxes.json) add the 19th point.
    @Test(.enabled(if: LocalFiles.url(env: "ORACLE_DIR", default: "local/oracle") != nil,
                   "no oracle folder at ORACLE_DIR or local/oracle (E04-T04)"))
    func matchesProPresenterOnTheOracleFiles() async throws {
        let folder = try #require(LocalFiles.url(env: "ORACLE_DIR", default: "local/oracle"))
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasSuffix(".slides.json") }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        let roundOne = OracleFiles.roundOneFile
        let expectedPoints = roundOne == nil ? 18 : 19

        let result = await SlidesTool.run(["fit-check"] + (files + [roundOne].compactMap { $0 }).map(\.path), environment: .live)

        let last = try #require(result.stdout.split(separator: "\n").last)
        let points = try #require(Int(last.prefix { $0.isNumber }))
        #expect(points >= expectedPoints, "\(result.stdout)")
        #expect(last.hasSuffix(" split points, 0 mismatches"), "\(result.stdout)")
        #expect(result.exitCode == 0, "\(result.stdout)\(result.stderr)")
    }

    /// The entries as an oracle file: the box 1000 × 200 pt, 90 pt, no margins, the text as
    /// ProPresenter stores it (verse numbers as superscripts).
    private static func write(_ entries: [Entry], to file: URL) throws {
        let style = BoxStyle(fontName: "HelveticaNeue", fontSize: 90, defaultTabInterval: 84)
        let objects: [[String: Any]] = try entries.enumerated().map { cue, entry in
            let string = try Styler.writtenString(for: entry.text, style: style)
            let rtf = try string.data(from: NSRange(location: 0, length: string.length),
                                      documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf])
            return [
                "group": entry.group, "gi": entry.gi, "cue": cue, "label": entry.group, "name": entry.name,
                "x": 0, "y": 0, "w": 1000, "h": 200, "pt": 90,
                "margins": ["left": 0, "right": 0, "top": 0, "bottom": 0],
                "rtf": String(decoding: rtf, as: UTF8.self),
            ]
        }
        try JSONSerialization.data(withJSONObject: objects).write(to: file)
    }
}
