import Foundation
import ProPresenterFixtures
import ProPresenterFormat
import ProPresenterSchema
@testable import SlidesCLI
import SlidesCore
import Testing
import TestSupport

/// `slides-cli make --preset <file>` (TH-4): a saved mapping instead of the built-in preset, for
/// runs over another theme. The theme is the second fixture theme, which has none of
/// `Basic theme`'s names; the list is one short Synodal (and KJV) verse.
@Suite("make --preset")
struct PresetOptionTests {
    private typealias Second = SecondThemeFixture
    private let verse1 = Slot(role: .verse, language: .first)
    private let reference1 = Slot(role: .reference, language: .first)
    private let verse2 = Slot(role: .verse, language: .second)
    private let reference2 = Slot(role: .reference, language: .second)

    private var scripture: SlotPreset {
        SlotPreset(
            name: "RU only",
            layout: .init(name: "Scripture", id: Second.scriptureLayoutID),
            boxes: [
                verse1: .init(name: "Passage", id: Second.passageID),
                reference1: .init(name: "Source", id: Second.sourceID),
            ]
        )
    }

    private var scriptureTwo: SlotPreset {
        SlotPreset(
            name: "RU + EN",
            layout: .init(name: "Scripture Two", id: Second.scriptureTwoLayoutID),
            boxes: [
                verse1: .init(name: "Upper text", id: Second.upperTextID),
                reference1: .init(name: "Upper source", id: Second.upperSourceID),
                verse2: .init(name: "Lower text", id: Second.lowerTextID),
                reference2: .init(name: "Lower source", id: Second.lowerSourceID),
            ]
        )
    }

    private func stored(_ preset: SlotPreset, languages: Int) -> StoredPreset {
        StoredPreset(id: UUID(), name: preset.name, themeFile: "~/Themes/Second/Theme", languages: languages, preset: preset)
    }

    private func sandbox() throws -> Sandbox {
        try Sandbox(list: "Ин 11:35", theme: Second.data())
    }

    private func writePresetText(_ text: String, in sandbox: Sandbox) throws -> URL {
        let file = sandbox.root.appendingPathComponent("preset.json")
        try Data(text.utf8).write(to: file)
        return file
    }

    private func writePreset(_ value: some Encodable, in sandbox: Sandbox) throws -> URL {
        try writePresetText(String(decoding: try JSONEncoder().encode(value), as: UTF8.self), in: sandbox)
    }

    /// The written file's slides: each one's element names, as the theme's layout names them.
    private func writtenElementNames(_ sandbox: Sandbox) throws -> [[String]] {
        let data = try Data(contentsOf: sandbox.outFile)
        #expect(ProPresentationFile.issues(in: data, themeFile: try ProThemeFile(data: Second.data())).isEmpty)
        return try RVData_Presentation(serializedBytes: data).cues.map {
            $0.actions[0].slide.presentation.baseSlide.elements.map(\.element.name)
        }
    }

    // MARK: - Arguments

    @Test func readsThePresetOption() async throws {
        #expect(try MakeArguments(["list.txt", "--print-deck", "--preset", "p.json"]).preset == "p.json")
        #expect(try MakeArguments(["list.txt", "--print-deck"]).preset == nil)
        #expect(MakeArguments.usage.contains("[--theme <file>] [--preset <file>]"))
    }

    @Test func thePresetOptionNeedsAValueAndIsGivenOnce() {
        #expect(throws: ArgumentError("--preset needs a value")) { try MakeArguments(["list.txt", "--print-deck", "--preset"]) }
        #expect(throws: ArgumentError("--preset is given more than once")) {
            try MakeArguments(["list.txt", "--print-deck", "--preset", "a.json", "--preset", "b.json"])
        }
    }

    // MARK: - Runs over the second fixture theme

    @Test func aBareSlotPresetMapsOneLanguageOntoScripture() async throws {
        let sandbox = try sandbox()
        defer { sandbox.remove() }
        let preset = try writePreset(scripture, in: sandbox)

        let result = await sandbox.make(["-o", sandbox.outFile.path, "--preset", preset.path])

        #expect(result.exitCode == 0)
        #expect(result.stderr == "")
        #expect(result.stdout.hasSuffix("wrote Sunday.pro: 1 group, 1 slide\n"))
        #expect(try writtenElementNames(sandbox) == [["Heading", "Passage", "Source"]])
    }

    @Test func aStoredPresetMapsTwoLanguagesOntoScriptureTwo() async throws {
        let sandbox = try sandbox()
        defer { sandbox.remove() }
        let preset = try writePreset(stored(scriptureTwo, languages: 2), in: sandbox)

        let result = await sandbox.make(["-o", sandbox.outFile.path, "--translation2", "kjv", "--preset", preset.path])

        #expect(result.exitCode == 0)
        #expect(result.stderr == "")
        #expect(try writtenElementNames(sandbox) == [["Lower source", "Upper text", "Upper source", "Lower text"]])
    }

    @Test func aStoredPresetForOneLanguageIsUsedForOne() async throws {
        let sandbox = try sandbox()
        defer { sandbox.remove() }
        let preset = try writePreset(stored(scripture, languages: 1), in: sandbox)

        #expect(await sandbox.make(["-o", sandbox.outFile.path, "--preset", preset.path]).exitCode == 0)
        #expect(try writtenElementNames(sandbox) == [["Heading", "Passage", "Source"]])
    }

    @Test func thePrintedDeckUsesThePresetsBoxes() async throws {
        let sandbox = try sandbox()
        defer { sandbox.remove() }
        let preset = try writePreset(scripture, in: sandbox)

        let result = await sandbox.make(["--print-deck", "--preset", preset.path])

        #expect(result.exitCode == 0)
        #expect(result.stdout.contains("\n    Passage: ⁽³⁵⁾"))
        #expect(result.stdout.contains("\n    Source: Иоанна 11:35"))
    }

    @Test func aVerseBoxThatIsNotTopAlignedIsANote() async throws {
        let sandbox = try sandbox()
        defer { sandbox.remove() }
        // `Source` is middle-aligned: odd as a verse box, but usable.
        var odd = scripture
        odd.boxes = [verse1: .init(name: "Source", id: Second.sourceID), reference1: .init(name: "Passage", id: Second.passageID)]
        let preset = try writePreset(odd, in: sandbox)

        let result = await sandbox.make(["-o", sandbox.outFile.path, "--preset", preset.path])

        #expect(result.exitCode == 0)
        #expect(result.stdout.contains(
            "\nnote: --preset: the verse box of language 1 isn't top-aligned, so the reference box won't follow the text\n"))
    }

    // MARK: - What is wrong

    private func expectFailure(_ arguments: [String], in sandbox: Sandbox, _ message: String,
                               sourceLocation: SourceLocation = #_sourceLocation) async {
        let result = await sandbox.make(["-o", sandbox.outFile.path] + arguments)
        #expect(result == CommandResult(exitCode: 2, stdout: "", stderr: "error: \(message)\n"), sourceLocation: sourceLocation)
        #expect(!FileManager.default.fileExists(atPath: sandbox.outFile.path), sourceLocation: sourceLocation)
    }

    @Test func aMissingPresetFileIsNamed() async throws {
        let sandbox = try sandbox()
        defer { sandbox.remove() }

        await expectFailure(["--preset", sandbox.root.appendingPathComponent("nope.json").path], in: sandbox,
                      "--preset: can't read the preset file \"nope.json\"")
    }

    @Test func aFileThatIsNotJSONIsNamed() async throws {
        let sandbox = try sandbox()
        defer { sandbox.remove() }
        let preset = try writePresetText("RU only: Passage, Source", in: sandbox)

        await expectFailure(["--preset", preset.path], in: sandbox,
                      "--preset: the preset file \"preset.json\" can't be used: it isn't a JSON object")
    }

    @Test func aMissingKeyIsNamedWithItsPlace() async throws {
        let sandbox = try sandbox()
        defer { sandbox.remove() }
        let preset = try writePresetText(#"{"name": "x", "boxes": []}"#, in: sandbox)

        await expectFailure(["--preset", preset.path], in: sandbox,
                      "--preset: the preset file \"preset.json\" can't be used: \"layout\" is missing")
    }

    @Test func aWrongValueInsideAStoredPresetIsNamedWithItsPlace() async throws {
        let sandbox = try sandbox()
        defer { sandbox.remove() }
        let preset = try writePresetText(#"""
            {"id": "\#(UUID().uuidString)", "name": "x", "themeFile": "~/T", "languages": 1,
             "preset": {"name": "x", "layout": {"name": "Scripture", "id": null},
                        "boxes": [{"role": "title", "language": 1, "name": "Heading", "id": null}]}}
            """#, in: sandbox)

        await expectFailure(["--preset", preset.path], in: sandbox,
                      "--preset: the preset file \"preset.json\" can't be used: \"preset.boxes[0].role\" isn't valid")
    }

    @Test func aStoredPresetForAnotherLanguageCountIsRefused() async throws {
        let sandbox = try sandbox()
        defer { sandbox.remove() }
        let preset = try writePreset(stored(scriptureTwo, languages: 2), in: sandbox)

        await expectFailure(["--preset", preset.path], in: sandbox,
                      "--preset: the preset \"RU + EN\" is for 2 languages, but this run shows 1")
    }

    @Test func aMappingThatDoesntFitTheThemeGivesTheChecksSentences() async throws {
        let sandbox = try sandbox()
        defer { sandbox.remove() }
        var broken = scriptureTwo
        broken.boxes[verse2] = .init(name: "Upper text", id: Second.upperTextID)
        broken.boxes[reference2] = nil
        let preset = try writePreset(broken, in: sandbox)

        await expectFailure(["--translation2", "kjv", "--preset", preset.path], in: sandbox,
                      "--preset: the preset \"RU + EN\" doesn't fit the theme file \"Theme\": "
                      + "the mapping has no box for the reference of language 2; "
                      + "the box \"Upper text\" is used more than once: for the verse of language 1 and the verse of language 2")
    }

    @Test func aMappingOfAnotherThemeGivesTheResolvingSentence() async throws {
        let sandbox = try sandbox()
        defer { sandbox.remove() }
        let preset = try writePreset(SlotPreset.basicThemeSingle, in: sandbox)

        await expectFailure(["--preset", preset.path], in: sandbox,
                      "--preset: the preset \"BibleVerses Regular\" doesn't fit the theme file \"Theme\": "
                      + "the theme file \"Theme\" can't be used: it has no layout named \"BibleVerses Regular\"")
    }
}
