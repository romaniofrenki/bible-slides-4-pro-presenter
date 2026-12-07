import Foundation
import ProPresenterFixtures
@testable import ProPresenterFormat
import ProPresenterSchema
import SlidesCore
import SwiftProtobuf
import TestSupport
import Testing

/// The validator on decks written by the real writer over the fixture, then damaged through
/// the generated types.
@Suite("Validator")
struct ValidatorTests {
    private typealias Fixture = BasicThemeFixture

    // MARK: - Valid files

    @Test func aWrittenDeckHasNoIssues() throws {
        let data = try ProPresentationFile.data(for: sampleDeck(), themeFile: themeFile())

        #expect(ProPresentationFile.issues(in: data, themeFile: try themeFile()).isEmpty)
    }

    @Test func frameOverrideIsStillValid() throws {
        let deck = Deck(name: "Sunday", groups: [regularGroup("A", slides: [
            DeckSlide(label: "A 1", boxes: [
                Fixture.regularVerseID: DeckBox(text: BoxText(plain: "Hello there.")),
                Fixture.regularReferenceID: DeckBox(
                    text: BoxText(plain: "Ref 1:1"), frame: CGRect(x: 10, y: 20, width: 300, height: 40)
                ),
            ]),
        ])])
        let data = try ProPresentationFile.data(for: deck, themeFile: themeFile())

        #expect(ProPresentationFile.issues(in: data, themeFile: try themeFile()).isEmpty)
    }

    @Test func aDifferentThemeValidatesAgainstItself() throws {
        let other = try ProThemeFile(data: otherThemeDocument().serializedData())
        let deck = Deck(name: "Sunday", groups: [regularGroup("A", slides: [verseSlide("A 1")])])

        let data = try ProPresentationFile.data(for: deck, themeFile: other)

        #expect(ProPresentationFile.issues(in: data, themeFile: other).isEmpty)
        // Against the Basic fixture the same slide is no copy of any layout.
        #expect(ProPresentationFile.issues(in: data, themeFile: try themeFile()) == [
            ProPresentationIssue(kind: .slideMatchesNoLayout, group: "A", slide: 1),
        ])
    }

    // MARK: - Damaged files

    @Test func garbageBytesAreUndecodable() throws {
        let issues = ProPresentationFile.issues(in: Data("This is not a presentation.".utf8), themeFile: try themeFile())

        #expect(issues == [ProPresentationIssue(kind: .undecodable, group: nil, slide: nil)])
    }

    @Test func unknownFieldIsReportedWithItsPath() throws {
        var presentation = try writtenSample()
        // Field 999, varint 1: no field the schema knows.
        let unknown = Data([0xB8, 0x3E, 0x01])
        presentation.cues[1] = try RVData_Cue(serializedBytes: presentation.cues[1].serializedData() + unknown)
        presentation.cues[1].actions[0].label = try RVData_Action.Label(
            serializedBytes: presentation.cues[1].actions[0].label.serializedData() + unknown
        )

        let issues = try issues(in: presentation)

        #expect(issues == [
            ProPresentationIssue(kind: .unknownFields(path: "cues.999"), group: "A", slide: 2),
            ProPresentationIssue(kind: .unknownFields(path: "cues.actions.label.999"), group: "A", slide: 2),
        ])
    }

    @Test func unknownTopLevelFieldIsReported() throws {
        let data = try ProPresentationFile.data(for: sampleDeck(), themeFile: themeFile())
        let damaged = data + Data([0xB8, 0x3E, 0x01])

        let issues = ProPresentationFile.issues(in: damaged, themeFile: try themeFile())

        #expect(issues == [ProPresentationIssue(kind: .unknownFields(path: "999"), group: nil, slide: nil)])
    }

    @Test func missingCueFieldIsReported() throws {
        var presentation = try writtenSample()
        presentation.cues[0].actions[0].clearLabel()

        let issues = try issues(in: presentation)

        #expect(issues == [ProPresentationIssue(
            kind: .cueShape(missing: ["actions.label", "actions.label.text"], extra: []), group: "A", slide: 1
        )])
    }

    @Test func extraCueFieldIsReported() throws {
        var presentation = try writtenSample()
        presentation.cues[2].name = "Extra"

        let issues = try issues(in: presentation)

        #expect(issues == [ProPresentationIssue(kind: .cueShape(missing: [], extra: ["name"]), group: "B", slide: 1)])
    }

    @Test func changedElementIsReported() throws {
        var presentation = try writtenSample()
        presentation.cues[3].actions[0].slide.presentation.baseSlide.elements[0].element.text.attributes.font.size = 12

        let issues = try issues(in: presentation)

        #expect(issues == [ProPresentationIssue(kind: .slideMatchesNoLayout, group: "B", slide: 2)])
    }

    @Test func duplicateUUIDIsReported() throws {
        var presentation = try writtenSample()
        let first = presentation.cues[0].actions[0].slide.presentation.baseSlide.elements[0].element.uuid
        presentation.cues[0].actions[0].slide.presentation.baseSlide.elements[1].element.uuid = first

        let issues = try issues(in: presentation)

        #expect(issues == [ProPresentationIssue(kind: .duplicateUUID(first.string), group: "A", slide: 1)])
    }

    @Test func brokenRTFIsReported() throws {
        var presentation = try writtenSample()
        presentation.cues[1].actions[0].slide.presentation.baseSlide.elements[1].element.text.rtfData =
            Data("not rtf at all".utf8)

        let issues = try issues(in: presentation)

        #expect(issues == [ProPresentationIssue(kind: .unreadableRTF(box: "bibleVerse"), group: "A", slide: 2)])
    }

    @Test func issueDescriptionNamesGroupAndSlide() {
        let issue = ProPresentationIssue(kind: .slideMatchesNoLayout, group: "A", slide: 2)

        #expect(issue.description.contains("A"))
        #expect(issue.description.contains("2"))
    }

    // MARK: - The writer

    @Test func writerThrowsInvalidInsteadOfReturningBadBytes() throws {
        // A theme whose verse box holds RTF that doesn't parse: the slide the writer copies
        // carries it into the file.
        var document = Fixture.document()
        document.slides[0].baseSlide.elements[1].element.text.rtfData = Data("not rtf at all".utf8)
        let file = try ProThemeFile(data: document.serializedData())
        let deck = Deck(name: "Sunday", groups: [regularGroup("A", slides: [
            DeckSlide(label: "A 1", boxes: [Fixture.regularReferenceID: DeckBox(text: BoxText(plain: "Ref"))]),
        ])])

        #expect(throws: ProPresentationFileError.invalid([
            ProPresentationIssue(kind: .unreadableRTF(box: "bibleVerse"), group: "A", slide: 1),
        ])) {
            try ProPresentationFile.data(for: deck, themeFile: file)
        }
    }

    // MARK: - The reference shape

    @Test func writtenCueHasTheReferenceShape() throws {
        let cue = try writtenSample().cues[0]

        #expect(BibleCueShape.differences(of: cue) == BibleCueShape.Differences(missing: [], extra: []))
    }

    static let proPresentersFile = LocalFiles.url(env: "ORACLE_SOURCE", default: "resources/Generated Bible Test.pro")

    /// E02-T03: the reference shape is ProPresenter's own. Every cue of the groups its Bible
    /// panel made in the user's presentation (gitignored, copyrighted text) has the shape.
    /// Runs only where the file exists; prints field paths only, never values.
    @Test(.enabled(if: proPresentersFile != nil, "no file at ORACLE_SOURCE or resources/Generated Bible Test.pro (E02-T03)"))
    func referenceShapeMatchesProPresentersOwnCue() throws {
        let url = try #require(Self.proPresentersFile)
        let presentation = try RVData_Presentation(serializedBytes: Data(contentsOf: url))
        let bibleGroups = presentation.cueGroups.filter { $0.group.name.hasPrefix("Екклесиаст") }
        let ids = Set(bibleGroups.flatMap(\.cueIdentifiers).map(\.string))
        let cues = presentation.cues.filter { ids.contains($0.uuid.string) }

        // The file has 55 cues in its Bible-panel groups: fewer means a different or cut-down file.
        #expect(cues.count >= 55, "only \(cues.count) Bible-panel cues found, expected at least 55")
        for cue in cues {
            let differences = BibleCueShape.differences(of: cue)
            #expect(differences.missing.isEmpty, "missing paths: \(differences.missing)")
            #expect(differences.extra.isEmpty, "extra paths: \(differences.extra)")
        }
    }

    // MARK: - Helpers

    private func themeFile() throws -> ProThemeFile {
        try ProThemeFile(data: Fixture.data())
    }

    /// Group A: two Regular slides (one with an empty reference box); group B: two Double Lang slides.
    private func sampleDeck() -> Deck {
        Deck(name: "Sunday", groups: [
            regularGroup("A", color: RGBAColor(red: 0, green: 0.5, blue: 1, alpha: 1), slides: [
                verseSlide("A 1"),
                DeckSlide(label: "A 2", boxes: [
                    Fixture.regularVerseID: DeckBox(text: BoxText(plain: "Пример")),
                    Fixture.regularReferenceID: DeckBox(text: .empty),
                ]),
            ]),
            DeckGroup(name: "B", layoutID: Fixture.doubleLayoutID, slides: [
                DeckSlide(label: "B 1", boxes: [Fixture.doubleVerseMainID: DeckBox(text: BoxText(plain: "One"))]),
                DeckSlide(label: "B 2", boxes: [:]),
            ]),
        ])
    }

    private func writtenSample() throws -> RVData_Presentation {
        try RVData_Presentation(serializedBytes: ProPresentationFile.data(for: sampleDeck(), themeFile: themeFile()))
    }

    private func issues(in presentation: RVData_Presentation) throws -> [ProPresentationIssue] {
        ProPresentationFile.issues(in: try presentation.serializedData(), themeFile: try themeFile())
    }

    private func verseSlide(_ label: String) -> DeckSlide {
        DeckSlide(label: label, boxes: [Fixture.regularVerseID: DeckBox(text: BoxText(plain: "Hello there."))])
    }

    private func regularGroup(_ name: String, color: RGBAColor? = nil, slides: [DeckSlide]) -> DeckGroup {
        DeckGroup(name: name, color: color, layoutID: Fixture.regularLayoutID, slides: slides)
    }

    /// The fixture with another look: Georgia instead of Helvetica Neue in every box, and an
    /// extra shape element (a filled, shadowed rectangle without text) behind the boxes.
    /// The layout and box ids stay, so the same deck can be written over it.
    private func otherThemeDocument() -> RVData_Template.Document {
        var document = Fixture.document()
        for slide in document.slides.indices {
            for element in document.slides[slide].baseSlide.elements.indices {
                document.slides[slide].baseSlide.elements[element].element.text.attributes.font.name = "Georgia"
                document.slides[slide].baseSlide.elements[element].element.text.attributes.font.family = "Georgia"
            }
            var shape = RVData_Slide.Element()
            shape.element.uuid.string = "0E020003-0000-4000-8000-0000000000\(10 + slide)"
            shape.element.name = "Backdrop"
            shape.element.bounds.size.width = 1920
            shape.element.bounds.size.height = 200
            shape.element.opacity = 0.8
            shape.element.fill.enable = true
            shape.element.fill.color.red = 0.1
            shape.element.fill.color.alpha = 1
            shape.element.shadow.enable = true
            shape.element.shadow.radius = 4
            document.slides[slide].baseSlide.elements.insert(shape, at: 0)
        }
        return document
    }
}
