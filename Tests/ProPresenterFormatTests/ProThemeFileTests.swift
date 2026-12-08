import Foundation
import ProPresenterFixtures
import ProPresenterFormat
import ProPresenterSchema
import SlidesCore
import SwiftProtobuf
import Testing

@Suite("ProThemeFile")
struct ProThemeFileTests {
    private typealias Fixture = BasicThemeFixture

    @Test func readsBothLayoutsOfTheFixture() throws {
        let theme = try ProThemeFile(data: Fixture.data()).theme

        #expect(theme.layouts.map(\.name) == ["BibleVerses Regular", "BibleVerses Double Lang"])
        #expect(theme.layouts.map(\.id) == [Fixture.regularLayoutID, Fixture.doubleLayoutID])
        #expect(theme.layouts.allSatisfy { $0.size == CGSize(width: 1920, height: 1080) })
        #expect(theme.layouts[1].boxes.map(\.name)
            == ["bibleVerse_main", "reference_main", "bibleVerse_de", "reference_de"])
    }

    @Test func readsBoxGeometryAndStyle() throws {
        let theme = try ProThemeFile(data: Fixture.data()).theme
        let regular = try #require(theme.layout(id: Fixture.regularLayoutID))
        let verse = try #require(regular.box(id: Fixture.regularVerseID))
        let reference = try #require(regular.box(id: Fixture.regularReferenceID))

        #expect(verse.name == "bibleVerse")
        expectClose(verse.frame, CGRect(x: 46.8, y: 54.8, width: 1826.44, height: 676.33))
        #expect(verse.style.fontName == "HelveticaNeue")
        #expect(verse.style.fontSize == 90)
        #expect(verse.style.alignment == .left)
        #expect(verse.style.verticalAlignment == .top)
        #expect(verse.style.margins == .zero)
        #expect(verse.style.lineHeightMultiple == 1)
        #expect(verse.style.defaultTabInterval == 84)
        #expect(verse.style.capitalization == .none)
        #expect(verse.style.shrinksTextToFit == false)
        #expect(verse.style.textColor == RGBAColor(red: 1, green: 1, blue: 1, alpha: 1))

        #expect(reference.name == "Reference")
        #expect(reference.style.fontSize == 80)
        #expect(reference.style.alignment == .right)
        #expect(reference.style.verticalAlignment == .middle)
        #expect(reference.style.defaultTabInterval == 84)
        #expect(reference.style.textColor == RGBAColor(red: 1, green: 1, blue: 1, alpha: 1))
    }

    @Test func readsParagraphSpacingKerningCapitalizationAndMargins() throws {
        var document = Fixture.document()
        document.slides[0].baseSlide.elements[1].element.text.attributes.paragraphStyle.lineSpacing = 3
        document.slides[0].baseSlide.elements[1].element.text.attributes.paragraphStyle.paragraphSpacingBefore = 4
        document.slides[0].baseSlide.elements[1].element.text.attributes.paragraphStyle.paragraphSpacing = 5
        document.slides[0].baseSlide.elements[1].element.text.attributes.paragraphStyle.alignment = .center
        document.slides[0].baseSlide.elements[1].element.text.attributes.kerning = 1.5
        document.slides[0].baseSlide.elements[1].element.text.attributes.capitalization = .allCaps
        document.slides[0].baseSlide.elements[1].element.text.verticalAlignment = .bottom
        var margins = RVData_Graphics.EdgeInsets()
        margins.top = 1
        margins.left = 2
        margins.bottom = 3
        margins.right = 4
        document.slides[0].baseSlide.elements[1].element.text.margins = margins

        let theme = try read(document)
        let style = try #require(theme.layouts[0].box(id: Fixture.regularVerseID)).style

        #expect(style.lineSpacing == 3)
        #expect(style.paragraphSpacingBefore == 4)
        #expect(style.paragraphSpacingAfter == 5)
        #expect(style.alignment == .center)
        #expect(style.kerning == 1.5)
        #expect(style.capitalization == .allCaps)
        #expect(style.verticalAlignment == .bottom)
        #expect(style.margins == BoxStyle.Margins(top: 1, left: 2, bottom: 3, right: 4))
    }

    @Test func presetsResolveAgainstTheFixture() throws {
        let theme = try ProThemeFile(data: Fixture.data()).theme

        let single = try SlotPreset.basicThemeSingle.resolve(in: theme)
        let double = try SlotPreset.basicThemeDouble.resolve(in: theme)

        #expect(single == SlotMapping(layoutID: Fixture.regularLayoutID, boxIDs: [
            Slot(role: .verse, language: .first): Fixture.regularVerseID,
            Slot(role: .reference, language: .first): Fixture.regularReferenceID,
        ]))
        #expect(double == SlotMapping(layoutID: Fixture.doubleLayoutID, boxIDs: [
            Slot(role: .verse, language: .first): Fixture.doubleVerseMainID,
            Slot(role: .reference, language: .first): Fixture.doubleReferenceMainID,
            Slot(role: .verse, language: .second): Fixture.doubleVerseSecondID,
            Slot(role: .reference, language: .second): Fixture.doubleReferenceSecondID,
        ]))
    }

    @Test func skipsElementsWithoutText() throws {
        var document = Fixture.document()
        var shape = RVData_Slide.Element()
        shape.element.uuid.string = "0E020001-0000-4000-8000-0000000000FF"
        shape.element.name = "Background bar"
        shape.element.bounds.size.width = 1920
        shape.element.bounds.size.height = 200
        shape.element.fill.color.alpha = 1
        document.slides[0].baseSlide.elements.insert(shape, at: 0)

        let regular = try read(document).layouts[0]

        #expect(regular.boxes.map(\.name) == ["Reference", "bibleVerse"])
    }

    @Test func readsUnnamedBoxes() throws {
        var document = Fixture.document()
        for index in document.slides[0].baseSlide.elements.indices {
            document.slides[0].baseSlide.elements[index].element.name = ""
        }

        let theme = try read(document)
        let preset = SlotPreset(
            name: "older theme",
            layout: .init(name: "BibleVerses Regular"),
            boxes: [Slot(role: .verse, language: .first): .init(name: "", id: Fixture.regularVerseID)]
        )

        #expect(theme.layouts[0].boxes.map(\.name) == ["", ""])
        #expect(try preset.resolve(in: theme).boxIDs == [Slot(role: .verse, language: .first): Fixture.regularVerseID])
    }

    /// Only behaviors that scale the font down keep text inside the box. Adjusting the container
    /// grows the box instead, and scaling up only never shrinks.
    @Test(arguments: RVData_Graphics.Text.ScaleBehavior.allCases)
    func onlyFontShrinkingScaleBehaviorsShrink(behavior: RVData_Graphics.Text.ScaleBehavior) throws {
        let expected: Bool
        switch behavior {
        case .scaleFontDown, .scaleFontUpDown: expected = true
        case .none, .adjustContainerHeight, .scaleFontUp, .UNRECOGNIZED: expected = false
        }
        var document = Fixture.document()
        document.slides[0].baseSlide.elements[1].element.text.scaleBehavior = behavior

        let regular = try read(document).layouts[0]

        #expect(regular.box(id: Fixture.regularVerseID)?.style.shrinksTextToFit == expected)
        #expect(regular.box(id: Fixture.regularReferenceID)?.style.shrinksTextToFit == false)
    }

    @Test func acceptsAThemeWithAnUnknownTopLevelField() throws {
        // Field 99, varint 1: a field a newer ProPresenter might add to the theme document.
        let unknown = Data([0x98, 0x06, 0x01])

        let theme = try ProThemeFile(data: Fixture.data() + unknown).theme

        #expect(theme.layouts.map(\.name) == ["BibleVerses Regular", "BibleVerses Double Lang"])
    }

    @Test func rejectsASlideWithoutABaseSlideUUID() throws {
        var document = Fixture.document()
        document.slides[1].baseSlide.uuid.string = ""

        expectNotATheme(try document.serializedData())
    }

    @Test func rejectsEmptyData() {
        expectNotATheme(Data())
    }

    @Test func rejectsRandomBytes() {
        // Fixed bytes, so the test is the same on every run.
        expectNotATheme(Data((0..<512).map { UInt8(truncatingIfNeeded: $0 &* 73 &+ 41) }))
    }

    @Test func rejectsAPresentationFile() throws {
        var element = RVData_Slide.Element()
        element.element.uuid.string = "0E020001-0000-4000-8000-0000000000A1"
        element.element.name = "bibleVerse"
        element.element.text.rtfData = Data(#"{\rtf1 placeholder}"#.utf8)
        var action = RVData_Action()
        action.type = .presentationSlide
        action.slide.presentation.baseSlide.elements = [element]
        var cue = RVData_Cue()
        cue.uuid.string = "0E020001-0000-4000-8000-0000000000A2"
        cue.actions = [action]
        var presentation = RVData_Presentation()
        presentation.applicationInfo.platform = .macos
        presentation.uuid.string = "0E020001-0000-4000-8000-0000000000A3"
        presentation.name = "A presentation"
        presentation.cues = [cue]

        expectNotATheme(try presentation.serializedData())

        // A name whose bytes happen to decode as a theme slide (field 2, length 4, "Name"):
        // the file then decodes with one slide, and only the presentation's other fields give it away.
        presentation.name = "\u{12}\u{04}Name"
        expectNotATheme(try presentation.serializedData())
    }

    @Test func readsAThemeFileFromDisk() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("ProThemeFileTests-\(UUID().uuidString)")
        try Fixture.data().write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        let theme = try ProThemeFile(contentsOf: url).theme

        #expect(theme.layouts.count == 2)
    }

    // The user's real theme, read-only. It is not in the repo, so the test runs only where the file is.
    @Test(.enabled(
        if: FileManager.default.fileExists(atPath: realThemePath),
        "E02-T01: the real Basic theme file is not on this Mac (set THEME_FILE to its path)"
    ))
    func readsTheRealBasicTheme() throws {
        let theme = try ProThemeFile(contentsOf: URL(fileURLWithPath: realThemePath)).theme

        let single = try SlotPreset.basicThemeSingle.resolve(in: theme)
        let double = try SlotPreset.basicThemeDouble.resolve(in: theme)
        let verse1 = Slot(role: .verse, language: .first)
        let verseID = try #require(single.boxIDs[verse1])
        let verseBox = try #require(theme.layout(id: single.layoutID)?.box(id: verseID))

        #expect(double.boxIDs.count == 4)
        #expect(verseBox.style.fontSize == 90)
        #expect(verseBox.style.defaultTabInterval == 84)
        #expect(abs(verseBox.frame.width - 1826.44) < 0.01)
        #expect(abs(verseBox.frame.height - 676.33) < 0.01)
    }

    // MARK: - Helpers

    private func read(_ document: RVData_Template.Document) throws -> Theme {
        try ProThemeFile(data: try document.serializedData()).theme
    }

    private func expectNotATheme(_ data: Data, sourceLocation: SourceLocation = #_sourceLocation) {
        do {
            _ = try ProThemeFile(data: data)
            Issue.record("expected notATheme, got a theme", sourceLocation: sourceLocation)
        } catch {
            guard case .notATheme(let reason) = error else {
                Issue.record("expected notATheme, got \(error)", sourceLocation: sourceLocation)
                return
            }
            #expect(!reason.isEmpty, sourceLocation: sourceLocation)
            // A reason ends a problem sentence: it starts lowercase and has no full stop.
            #expect(reason.first?.isLowercase == true && !reason.hasSuffix("."), sourceLocation: sourceLocation)
        }
    }

    private func expectClose(_ actual: CGRect, _ expected: CGRect, sourceLocation: SourceLocation = #_sourceLocation) {
        for (a, e) in [
            (actual.origin.x, expected.origin.x), (actual.origin.y, expected.origin.y),
            (actual.width, expected.width), (actual.height, expected.height),
        ] {
            #expect(abs(a - e) < 0.01, "\(actual) is not \(expected)", sourceLocation: sourceLocation)
        }
    }
}

/// The real `Basic theme` file (read-only): `THEME_FILE`, or its place in ProPresenter's folder.
let realThemePath = ProcessInfo.processInfo.environment["THEME_FILE"]
    ?? NSHomeDirectory() + "/Documents/ProPresenter/Themes/Basic theme/Theme"
