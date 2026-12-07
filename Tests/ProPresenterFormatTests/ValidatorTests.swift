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

    @Test func emptyLabelIsValid() throws {
        let deck = Deck(name: "Sunday", groups: [regularGroup("A", slides: [verseSlide("")])])

        let data = try ProPresentationFile.data(for: deck, themeFile: themeFile())

        #expect(ProPresentationFile.issues(in: data, themeFile: try themeFile()).isEmpty)
    }

    @Test func emptyPresentationIsValid() throws {
        let data = try ProPresentationFile.data(for: Deck(name: "Sunday", groups: []), themeFile: themeFile())

        #expect(ProPresentationFile.issues(in: data, themeFile: try themeFile()).isEmpty)
    }

    @Test func groupWithoutSlidesIsValid() throws {
        let deck = Deck(name: "Sunday", groups: [regularGroup("A", slides: []), regularGroup("B", slides: [verseSlide("B 1")])])

        let data = try ProPresentationFile.data(for: deck, themeFile: themeFile())

        #expect(ProPresentationFile.issues(in: data, themeFile: try themeFile()).isEmpty)
    }

    @Test func themeWithUnknownFieldsStillWrites() throws {
        // A newer ProPresenter may save a theme with fields this schema doesn't know; the
        // copies carry them, and they are the theme's own.
        var document = Fixture.document()
        let verse = document.slides[0].baseSlide.elements[1].element
        document.slides[0].baseSlide.elements[1].element = try RVData_Graphics.Element(
            serializedBytes: verse.serializedData() + Self.unknownField
        )
        let file = try ProThemeFile(data: document.serializedData())
        let deck = Deck(name: "Sunday", groups: [regularGroup("A", slides: [verseSlide("A 1")])])

        let data = try ProPresentationFile.data(for: deck, themeFile: file)

        #expect(ProPresentationFile.issues(in: data, themeFile: file).isEmpty)
    }

    static let realThemeFile: URL? = FileManager.default.fileExists(atPath: realThemePath)
        ? URL(fileURLWithPath: realThemePath) : nil

    /// E02-T03: the user's presentation, saved by ProPresenter, over the real `Basic theme`:
    /// ProPresenter's own file has nothing the validator objects to. Runs only where both
    /// files exist (read-only); prints issue kinds and group names only.
    @Test(.enabled(
        if: proPresentersFile != nil && realThemeFile != nil,
        "no file at ORACLE_SOURCE or resources/Generated Bible Test.pro, or no Basic theme at THEME_FILE (E02-T03)"
    ))
    func proPresentersOwnFileHasNoIssues() throws {
        let data = try Data(contentsOf: try #require(Self.proPresentersFile))
        let file = try ProThemeFile(contentsOf: try #require(Self.realThemeFile))

        let issues = ProPresentationFile.issues(in: data, themeFile: file)

        #expect(issues.isEmpty, "\(issues.count) issues: \(issues.map(\.description))")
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

    @Test func unknownFieldInOneSlideMatchesNoLayout() throws {
        var presentation = try writtenSample()
        let slide = presentation.cues[0].actions[0].slide.presentation.baseSlide
        presentation.cues[0].actions[0].slide.presentation.baseSlide = try RVData_Slide(
            serializedBytes: slide.serializedData() + Self.unknownField
        )

        let issues = try issues(in: presentation)

        #expect(issues == [ProPresentationIssue(kind: .slideMatchesNoLayout, group: "A", slide: 1)])
    }

    @Test func listedCueThatDoesNotExistIsReported() throws {
        var presentation = try writtenSample()
        var missing = RVData_UUID()
        missing.string = "0E020003-0000-4000-8000-0000000000AA"
        presentation.cueGroups[0].cueIdentifiers.append(missing)

        let issues = try issues(in: presentation)

        #expect(issues == [ProPresentationIssue(kind: .cueReference(missing.string), group: "A", slide: 3)])
    }

    @Test func cueListedTwiceInAGroupIsReported() throws {
        var presentation = try writtenSample()
        let first = presentation.cueGroups[0].cueIdentifiers[0]
        presentation.cueGroups[0].cueIdentifiers.append(first)

        let issues = try issues(in: presentation)

        #expect(issues == [ProPresentationIssue(kind: .cueReference(first.string), group: "A", slide: 3)])
    }

    @Test func cueListedByTwoGroupsIsReported() throws {
        var presentation = try writtenSample()
        let first = presentation.cueGroups[0].cueIdentifiers[0]
        presentation.cueGroups[1].cueIdentifiers.insert(first, at: 0)

        let issues = try issues(in: presentation)

        #expect(issues == [ProPresentationIssue(kind: .cueReference(first.string), group: "B", slide: 1)])
    }

    @Test func cueNoGroupListsIsReported() throws {
        var presentation = try writtenSample()
        let last = presentation.cueGroups[1].cueIdentifiers.removeLast()

        let issues = try issues(in: presentation)

        #expect(issues == [ProPresentationIssue(kind: .cueReference(last.string), group: nil, slide: nil)])
    }

    @Test func missingCueFieldIsReported() throws {
        var presentation = try writtenSample()
        presentation.cues[0].actions[0].clearLabel()
        presentation.cues[1].completionActionType = .first   // the default: not written

        let issues = try issues(in: presentation)

        // The label's text is optional (an empty label has none); the label itself is not.
        #expect(issues == [
            ProPresentationIssue(kind: .cueShape(missing: ["actions.label"], extra: []), group: "A", slide: 1),
            ProPresentationIssue(kind: .cueShape(missing: ["completion_action_type"], extra: []), group: "A", slide: 2),
        ])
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

        #expect(issue.description == #"group "A", slide 2: the slide is a copy of no layout of the theme"#)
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

    /// Field 999, varint 1: no field the schema knows, as bytes to append to a message.
    private static let unknownField = Data([0xB8, 0x3E, 0x01])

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
