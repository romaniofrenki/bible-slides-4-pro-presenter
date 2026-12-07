import Foundation
import ProPresenterFixtures
import ProPresenterFormat
import ProPresenterSchema
import SlidesCore
import Testing
import TestSupport

/// Reference modes `last` and `none` (OUT-9) from a list to `.pro` bytes: two made-up
/// translations in the fixture theme's two-language layout, through the job with the fake
/// measurer, then the writer and its validator.
@Suite("Reference modes, written file")
struct ReferenceModeFileTests {
    /// Proverbs 9:1-3, one verse a slide; language 2 has no verse 3, so the last slide holds none
    /// of its verses.
    private func written(_ mode: ReferenceMode) throws -> (deck: Deck, data: Data, themeFile: ProThemeFile) {
        let themeFile = try ProThemeFile(data: BasicThemeFixture.data())
        func translation(_ id: String, _ name: String, _ verses: [String?]) -> TranslationData {
            TranslationData(
                info: TranslationInfo(id: id, name: id, shortName: id, language: "ru",
                                      numbering: Numbering(scheme: "rsc", corrections: [])),
                books: [.init(code: "PRO", name: name, chapters: Array(repeating: [nil], count: 8) + [[nil] + verses])])
        }
        let sources = [translation("one", "Притчи", ["aa", "bb", "cc"]), translation("two", "Proverbs", ["dd", "ee", nil])]
        var job = Job(name: "Modes", list: "Притчи 9:1-3")
        job.mode = .onePerVerse
        job.referenceMode = mode
        let measurer = FakeMeasurer(charactersPerLine: 100, linesPerBox: 5)
        let output = try job.build(with: Job.Resources(sources: sources, theme: themeFile.theme, measurer: measurer))
        let data = try ProPresentationFile.data(for: output.deck, themeFile: themeFile)
        return (output.deck, data, themeFile)
    }

    /// The text of the element named `name` on each written slide.
    private func texts(_ name: String, in data: Data) throws -> [String] {
        try RVData_Presentation(serializedBytes: data).cues.map { cue in
            let element = try #require(cue.actions[0].slide.presentation.baseSlide.elements.first { $0.element.name == name })
            return try NSAttributedString(data: element.element.text.rtfData,
                                          options: [.documentType: NSAttributedString.DocumentType.rtf],
                                          documentAttributes: nil).string
        }
    }

    @Test func noneWritesEmptyReferenceElementsTheValidatorAccepts() throws {
        let (deck, data, themeFile) = try written(ReferenceMode.none)
        #expect(ProPresentationFile.issues(in: data, themeFile: themeFile).isEmpty)
        #expect(try texts("reference_main", in: data) == ["", "", ""])
        #expect(try texts("reference_de", in: data) == ["", "", ""])
        #expect(deck.groups.map(\.name) == ["Притчи 9:1-3"])
        let presentation = try RVData_Presentation(serializedBytes: data)
        #expect(presentation.cues.map { $0.actions.first?.label.text ?? "" } == ["Притчи 9:1", "Притчи 9:2", "Притчи 9:3"])
    }

    @Test func lastWritesTheReferenceOnTheLastSlideOnly() throws {
        let (deck, data, themeFile) = try written(.last)
        #expect(ProPresentationFile.issues(in: data, themeFile: themeFile).isEmpty)
        #expect(try texts("reference_main", in: data) == ["", "", "Притчи 9:1-3"])
        #expect(try texts("reference_de", in: data) == ["", "", "Proverbs 9:1-2"])
        #expect(deck.groups.map(\.name) == ["Притчи 9:1-3"])
        let presentation = try RVData_Presentation(serializedBytes: data)
        #expect(presentation.cues.map { $0.actions.first?.label.text ?? "" } == ["Притчи 9:1", "Притчи 9:2", "Притчи 9:3"])
    }
}
