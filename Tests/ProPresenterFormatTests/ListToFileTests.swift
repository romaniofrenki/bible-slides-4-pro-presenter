import Foundation
import ProPresenterFixtures
import ProPresenterFormat
import ProPresenterSchema
import SlidesCore
import Testing
import TestSupport

/// Loaded once for the whole suite: the file is a few megabytes.
private let synodal = Result { try BundledTranslations.load("russyn") }

/// From a pasted list's text to `.pro` bytes: the job over the bundled Synodal, the fixture theme
/// and real fonts, then the writer and its validator. Asserts names, counts and labels only,
/// never verse text.
@Suite("List to file")
struct ListToFileTests {
    @Test func aListBecomesAValidatedPresentation() throws {
        let source = try synodal.get()
        let themeFile = try ProThemeFile(data: BasicThemeFixture.data())
        let job = Job(name: "Sunday", list: "Ин 3:16-17\nПритчи 9:1-6; Пс 22:1-6\nНечто 1:1\nИн 3:16-17")
        #expect(job.entries.count == 5)

        let output = try job.build(with: Job.Resources(sources: [source], theme: themeFile.theme,
                                                       measurer: TextKitMeasurer()))
        #expect(output.results[job.entries[3].id] == .notRead(.bookNotFound(name: "Нечто")))
        let deck = output.deck
        #expect(deck.groups.map(\.name) == ["Иоанна 3:16-17", "Притчи 9:1-6", "Псалом 22:1-6", "Иоанна 3:16-17"])
        #expect(deck.groups.map(\.entryID) == [0, 1, 2, 4].map { job.entries[$0].id })
        #expect(deck.groups.allSatisfy { $0.layoutID == BasicThemeFixture.regularLayoutID })
        #expect(deck.groups[0].color != deck.groups[3].color)

        // What holds on any Mac's fonts: every unit once and in order, nothing overflowing, and
        // each group's labels in its own book and chapter.
        let chapters = ["Иоанна 3:", "Притчи 9:", "Псалом 22:", "Иоанна 3:"]
        for (index, group) in deck.groups.enumerated() {
            guard case .planned(let passage) = output.results[try #require(group.entryID)] else {
                Issue.record("group \(index) has no planned entry")
                continue
            }
            #expect(!group.slides.isEmpty)
            #expect(group.slides.flatMap(\.unitIDs) == passage.units.map(\.id), "group \(index) loses, repeats or reorders units")
            #expect(group.slides.allSatisfy { !$0.issues.contains { $0.kind == .overflow } }, "group \(index) overflows")
            #expect(group.slides.first?.label.hasPrefix(chapters[index]) == true)
        }

        let data = try ProPresentationFile.data(for: deck, themeFile: themeFile)
        #expect(ProPresentationFile.issues(in: data, themeFile: themeFile).isEmpty)
        let presentation = try RVData_Presentation(serializedBytes: data)
        #expect(presentation.name == "Sunday")
        #expect(presentation.cueGroups.map(\.group.name) == deck.groups.map(\.name))
        #expect(presentation.cueGroups.map(\.cueIdentifiers.count) == deck.groups.map(\.slides.count))
        #expect(presentation.cues.map { $0.actions.first?.label.text ?? "" } == deck.groups.flatMap { $0.slides.map(\.label) })
        #expect(presentation.cueGroups[0].group.color != presentation.cueGroups[3].group.color)
        // The file carries the standard palette's first four colors, in the groups' order.
        func bytes(_ red: Double, _ green: Double, _ blue: Double) -> [Int] {
            [red, green, blue].map { Int(($0 * 255).rounded()) }
        }
        #expect(presentation.cueGroups.map { bytes(Double($0.group.color.red), Double($0.group.color.green), Double($0.group.color.blue)) }
                == Palette.standard.colors.prefix(4).map { bytes($0.red, $0.green, $0.blue) })
    }

    /// Two made-up translations (same numbering) in the two-language layout, through the job
    /// with the fake measurer: verse 1 is cut into 3 parts, language 2 keeping its own 2 cuts and
    /// an empty last part; verse 2 joins the last part. The writer takes it and the validator
    /// finds nothing.
    @Test func aSplitTwoLanguageDeckIsAValidatedPresentation() throws {
        let themeFile = try ProThemeFile(data: BasicThemeFixture.data())
        func translation(_ id: String, _ verses: [String]) -> TranslationData {
            TranslationData(
                info: TranslationInfo(id: id, name: id, shortName: id, language: "ru",
                                      numbering: Numbering(scheme: "rsc", corrections: [])),
                books: [.init(code: "PRO", name: "Притчи", chapters: Array(repeating: [nil], count: 8) + [[nil] + verses])])
        }
        // Verse boxes of 10 characters: `1aaa bbb`, `ccc ddd`, `eee 2ff`; language 2 `1a b ccccc`,
        // `ddddd e`, then only `2gg` (its even cut would put `ccccc ddddd`, 11, on one part).
        let sources = [translation("one", ["aaa bbb ccc ddd eee", "ff"]), translation("two", ["a b ccccc ddddd e", "gg"])]
        let measurer = FakeMeasurer(charactersPerLine: 10, linesPerBox: 1,
                                    perBoxName: ["reference_main": (100, 1), "reference_de": (100, 1)])
        let job = Job(name: "Split", list: "Притчи 9:1-2")
        let output = try job.build(with: Job.Resources(sources: sources, theme: themeFile.theme, measurer: measurer))

        let group = try #require(output.deck.groups.first)
        #expect(group.layoutID == BasicThemeFixture.doubleLayoutID)
        #expect(group.slides.count == 3)
        let split = [BasicThemeFixture.doubleVerseMainID, BasicThemeFixture.doubleVerseSecondID]
            .map { SlideIssue(kind: .split, boxID: $0) }
        #expect(group.slides.map(\.issues) == [split, split, [split[0]]])
        let second = group.slides.map { $0.boxes[BasicThemeFixture.doubleVerseSecondID]?.text.segments.map(\.text) }
        #expect(second == [["a b ccccc"], ["ddddd e"], ["", "gg"]])

        let data = try ProPresentationFile.data(for: output.deck, themeFile: themeFile, makeUUID: { UUID() })
        #expect(ProPresentationFile.issues(in: data, themeFile: themeFile).isEmpty)
        let presentation = try RVData_Presentation(serializedBytes: data)
        #expect(presentation.cueGroups.map(\.cueIdentifiers.count) == [3])
        #expect(presentation.cues.map { $0.actions.first?.label.text ?? "" } == ["Притчи 9:1", "Притчи 9:1", "Притчи 9:1-2"])
    }
}

/// E10-T07: a deck with the copyright group appended (made-up notices) is written, validated and
/// read by protoc with no field it doesn't know.
@Suite("Copyright slide file")
struct AttributionFileTests {
    private func resources(themeFile: ProThemeFile) -> Job.Resources {
        func translation(_ id: String, notice: String?) -> TranslationData {
            TranslationData(
                info: TranslationInfo(id: id, name: id, shortName: id.uppercased(), language: "ru",
                                      numbering: Numbering(scheme: "rsc", corrections: []), attribution: notice),
                books: [.init(code: "PRO", name: "Притчи", chapters: Array(repeating: [nil], count: 8) + [[nil, "made up one", "made up two"]])])
        }
        let sources = [translation("one", notice: "Made-up notice\nwith a break, long enough to run on over more than one slide of this box"),
                       translation("two", notice: nil)]
        return Job.Resources(sources: sources, theme: themeFile.theme,
                             measurer: FakeMeasurer(charactersPerLine: 20, linesPerBox: 2, perBoxName: [
                                 "reference_main": (100, 1), "reference_de": (100, 1)]))
    }

    @Test(.enabled(if: Protoc.url != nil, "protoc is not installed (E02-T02)"))
    func protocDecodesADeckEndingWithTheNoticeWithoutUnknownFields() throws {
        let themeFile = try ProThemeFile(data: BasicThemeFixture.data())
        let resources = resources(themeFile: themeFile)
        var deck = try Job(name: "Notice", list: "Притчи 9:1-2").build(with: resources).deck
        let group = try #require(try resources.attributionGroup())
        #expect(group.slides.count > 1)
        deck.groups.append(group)

        let data = try ProPresentationFile.data(for: deck, themeFile: themeFile)

        #expect(ProPresentationFile.issues(in: data, themeFile: themeFile).isEmpty)
        let presentation = try RVData_Presentation(serializedBytes: data)
        #expect(presentation.cueGroups.last?.group.name == "© ONE")
        #expect(presentation.cueGroups.last?.cueIdentifiers.count == group.slides.count)
        let text = try Protoc.decodePresentation(data)
        #expect(text.contains("cue_groups {"))
        let unknown = Protoc.unknownFieldLines(in: text)
        #expect(unknown.isEmpty, "\(unknown.count) fields protoc doesn't know")
    }
}
