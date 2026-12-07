import AppKit
import ProPresenterFixtures
import ProPresenterFormat
import ProPresenterSchema
import SlidesCore
import SwiftProtobuf
import Testing

@Suite("ProPresentationFile")
struct ProPresentationFileTests {
    private typealias Fixture = BasicThemeFixture
    private typealias Segment = BoxText.Segment

    // MARK: - Groups and cues

    @Test func writesGroupsInOrderWithNamesAndColors() throws {
        let blue = RGBAColor(red: 0, green: 0.5, blue: 1, alpha: 1)
        let red = RGBAColor(red: 0.8, green: 0.1, blue: 0.2, alpha: 1)
        let deck = Deck(name: "Sunday", groups: [
            regularGroup("First", color: blue, slides: [verseSlide("First 1")]),
            regularGroup("Second", color: red, slides: [verseSlide("Second 1")]),
        ])

        let presentation = try write(deck)

        #expect(presentation.name == "Sunday")
        #expect(presentation.cueGroups.map(\.group.name) == ["First", "Second"])
        expectColor(presentation.cueGroups[0].group.color, blue)
        expectColor(presentation.cueGroups[1].group.color, red)
        #expect(presentation.cueGroups.allSatisfy { $0.group.hasHotKey })
    }

    @Test func groupWithoutColorHasNoColorField() throws {
        let deck = Deck(name: "Sunday", groups: [regularGroup("Plain", slides: [verseSlide("Plain 1")])])

        let group = try write(deck).cueGroups[0].group

        #expect(!group.hasColor)
    }

    @Test func sameNamedGroupsStaySeparate() throws {
        let deck = Deck(name: "Sunday", groups: [
            regularGroup("Same", slides: [verseSlide("Same 1")]),
            regularGroup("Same", slides: [verseSlide("Same 1")]),
        ])

        let groups = try write(deck).cueGroups

        #expect(groups.count == 2)
        #expect(groups[0].group.uuid.string != groups[1].group.uuid.string)
        #expect(groups.allSatisfy { !$0.group.hasApplicationGroupIdentifier })
        #expect(groups.allSatisfy { $0.group.applicationGroupName.isEmpty })
        #expect(groups.map(\.cueIdentifiers.count) == [1, 1])
    }

    @Test func slidesKeepDeckOrderThroughCueIdentifiers() throws {
        let deck = Deck(name: "Sunday", groups: [
            regularGroup("A", slides: [verseSlide("A 1"), verseSlide("A 2"), verseSlide("A 3")]),
            regularGroup("B", slides: [verseSlide("B 1"), verseSlide("B 2")]),
        ])

        let presentation = try write(deck)

        #expect(presentation.cues.map(label) == ["A 1", "A 2", "A 3", "B 1", "B 2"])
        let cueIDs = presentation.cues.map(\.uuid.string)
        #expect(presentation.cueGroups[0].cueIdentifiers.map(\.string) == Array(cueIDs[0..<3]))
        #expect(presentation.cueGroups[1].cueIdentifiers.map(\.string) == Array(cueIDs[3..<5]))
    }

    @Test func labelSitsOnTheCueAction() throws {
        let deck = Deck(name: "Sunday", groups: [regularGroup("A", slides: [verseSlide("Label 1:1")])])

        let cue = try write(deck).cues[0]

        #expect(cue.name.isEmpty)
        #expect(cue.isEnabled)
        #expect(cue.completionActionType == .last)
        #expect(cue.hasHotKey)
        #expect(cue.actions.count == 1)
        let action = cue.actions[0]
        #expect(action.label.text == "Label 1:1")
        #expect(action.isEnabled)
        #expect(action.type == .presentationSlide)
        #expect(action.slide.presentation.chordChart.platform == .macos)
    }

    @Test func cueHasTheFieldSetOfProPresentersBibleCues() throws {
        let deck = Deck(name: "Sunday", groups: [regularGroup("A", slides: [verseSlide("A 1")])])

        let cue = try write(deck).cues[0]

        // The fields of a cue that ProPresenter's Bible panel made (S1), slide contents aside.
        #expect(fieldNames(cue) == ["uuid", "completion_action_type", "hot_key", "actions", "isEnabled"])
        #expect(fieldNames(cue.actions[0]) == ["uuid", "label", "isEnabled", "type", "slide"])
        #expect(fieldNames(cue.actions[0].slide.presentation) == ["base_slide", "chord_chart"])
    }

    @Test func topLevelHasExactlyTheProvenFieldSet() throws {
        let deck = Deck(name: "Sunday", groups: [regularGroup("A", slides: [verseSlide("A 1")])])

        let presentation = try write(deck)

        #expect(fieldNames(presentation) == [
            "application_info", "uuid", "name", "background", "chord_chart",
            "cue_groups", "cues", "ccli", "timeline",
        ])
        #expect(presentation.background.color.alpha == 1)
        #expect(presentation.chordChart.platform == .macos)
        #expect(presentation.timeline.duration == 300)
    }

    @Test func writerStampsTheTarget() throws {
        let deck = Deck(name: "Sunday", groups: [regularGroup("A", slides: [verseSlide("A 1")])])
        let target = ProPresenterVersion.target

        let info = try write(deck).applicationInfo

        #expect(info.platform == .macos)
        #expect(info.application == .propresenter)
        #expect(info.applicationVersion.majorVersion == UInt32(target.major))
        #expect(info.applicationVersion.minorVersion == UInt32(target.minor))
        #expect(info.applicationVersion.patchVersion == UInt32(target.patch))
        #expect(info.applicationVersion.build == target.build)
        let os = ProcessInfo.processInfo.operatingSystemVersion
        #expect(info.platformVersion.majorVersion == UInt32(os.majorVersion))
        #expect(info.platformVersion.minorVersion == UInt32(os.minorVersion))
        #expect(info.platformVersion.patchVersion == UInt32(os.patchVersion))
    }

    // MARK: - The slide copy

    @Test func slideIsADeepCopyOfItsLayout() throws {
        let deck = Deck(name: "Sunday", groups: [regularGroup("A", slides: [verseSlide("A 1")])])
        let layout = Fixture.document().slides[0].baseSlide

        let slide = try write(deck).cues[0].actions[0].slide.presentation.baseSlide

        #expect(slide.size == layout.size)
        #expect(slide.elements.count == layout.elements.count)
        for (written, original) in zip(slide.elements, layout.elements) {
            // Equal to the theme's element once the parts the writer changes are put back.
            var restored = written
            restored.element.uuid = original.element.uuid
            restored.element.text.rtfData = original.element.text.rtfData
            restored.element.text.attributes.customAttributes = original.element.text.attributes.customAttributes
            #expect(restored == original, "element \(original.element.name)")
        }
    }

    @Test func everyUUIDIsFreshAndUnique() throws {
        let deck = Deck(name: "Sunday", groups: [
            regularGroup("A", slides: [verseSlide("A 1"), verseSlide("A 2")]),
            doubleGroup("B", slides: [DeckSlide(label: "B 1", boxes: [:])]),
        ])
        var count = 0
        let makeUUID = {
            count += 1
            return UUID(uuidString: String(format: "00000000-0000-4000-8000-%012d", count))!
        }

        let presentation = try write(deck, makeUUID: makeUUID)

        let ids = allUUIDs(in: presentation)
        // 1 presentation + 2 groups + 3 cues + 3 actions + 3 slides + 2 + 2 + 4 elements.
        #expect(ids.count == 20)
        #expect(Set(ids).count == ids.count)
        #expect(ids.allSatisfy { $0.hasPrefix("00000000-0000-4000-8000-") })
        #expect(Set(ids).isDisjoint(with: themeUUIDs()))
    }

    @Test func referencesBetweenElementsFollowTheNewUUIDs() throws {
        let foreignID = "0E020001-0000-4000-8000-0000000000FF"
        let file = try linkedThemeFile(foreignID: foreignID)
        let deck = Deck(name: "Sunday", groups: [regularGroup("A", slides: [verseSlide("A 1")])])

        let presentation = try RVData_Presentation(serializedBytes: ProPresentationFile.data(for: deck, themeFile: file))

        let slide = presentation.cues[0].actions[0].slide.presentation.baseSlide
        let reference = slide.elements[0].element.uuid.string
        let verse = slide.elements[1]
        #expect(reference != Fixture.regularReferenceID)
        #expect(verse.element.uuid.string != Fixture.regularVerseID)
        let conditions = verse.dataLinks[0].visibilityLink.conditions
        #expect(conditions.map(\.elementVisibility.otherElementUuid.string) == [reference, foreignID])
        #expect(verse.dataLinks[1].alternateText.otherElementUuid.string == reference)
        #expect(verse.dataLinks[2].alternateFill.otherElementUuid.string == reference)
        #expect(verse.buildIn.elementUuid.string == verse.element.uuid.string)
        #expect(verse.buildOut.elementUuid.string == verse.element.uuid.string)
        let order = [reference, verse.element.uuid.string, foreignID]
        #expect(slide.elementBuildOrder.map(\.string) == order)
        #expect(slide.elementBuildOrderV2.map(\.string) == order)
        // An element without builds or links gets none from the rewrite.
        #expect(!slide.elements[0].hasBuildIn && slide.elements[0].dataLinks.isEmpty)
    }

    @Test func uuidsAreUppercaseByDefault() throws {
        let deck = Deck(name: "Sunday", groups: [regularGroup("A", slides: [verseSlide("A 1")])])

        let ids = allUUIDs(in: try write(deck))

        #expect(ids.allSatisfy { $0 == $0.uppercased() && UUID(uuidString: $0) != nil })
        #expect(Set(ids).count == ids.count)
    }

    @Test func mentionedBoxGetsRTFAndLosesCustomAttributes() throws {
        let text = BoxText([
            Segment(text: "Hello there.", verseNumber: 1),
            Segment(text: "Пример", verseNumber: 2),
        ])
        let deck = Deck(name: "Sunday", groups: [regularGroup("A", slides: [verseSlide("A 1", text: text)])])

        let box = try element(Fixture.regularVerseID, in: write(deck))

        #expect(box.text.attributes.customAttributes.isEmpty)
        let expected = try Styler.writtenString(for: text, style: verseStyle())
        #expect(try readRTF(box.text.rtfData) == expected)
        #expect(try readRTF(box.text.rtfData).string == "1Hello there. 2Пример")
    }

    @Test func unmentionedBoxKeepsTheThemeContent() throws {
        let deck = Deck(name: "Sunday", groups: [regularGroup("A", slides: [verseSlide("A 1")])])
        let themeBox = Fixture.document().slides[0].baseSlide.elements[0].element   // Reference

        let box = try element(Fixture.regularReferenceID, in: write(deck))

        #expect(box.text == themeBox.text)
        #expect(!box.text.attributes.customAttributes.isEmpty)
    }

    @Test func emptyBoxTextWritesCocoasEmptyRTF() throws {
        let deck = Deck(name: "Sunday", groups: [regularGroup("A", slides: [
            DeckSlide(label: "A 1", boxes: [Fixture.regularReferenceID: DeckBox(text: .empty)]),
        ])])
        let themeBox = Fixture.document().slides[0].baseSlide.elements[0].element   // Reference

        let box = try element(Fixture.regularReferenceID, in: write(deck))

        let empty = NSAttributedString()
        let cocoasEmpty = try empty.data(
            from: NSRange(location: 0, length: 0),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
        )
        #expect(box.text.rtfData == cocoasEmpty)
        let rtf = String(decoding: box.text.rtfData, as: UTF8.self)
        #expect(!rtf.contains(#"\pard"#))
        #expect(!rtf.contains(#"\fs"#))
        var themeAttributes = themeBox.text.attributes
        themeAttributes.customAttributes = []
        #expect(box.text.attributes == themeAttributes)
    }

    @Test func frameOverrideReplacesBounds() throws {
        let frame = CGRect(x: 10, y: 20, width: 300, height: 40)
        let deck = Deck(name: "Sunday", groups: [regularGroup("A", slides: [
            DeckSlide(label: "A 1", boxes: [
                Fixture.regularVerseID: DeckBox(text: BoxText(plain: "Hello there.")),
                Fixture.regularReferenceID: DeckBox(text: BoxText(plain: "Ref 1:1"), frame: frame),
            ]),
        ])])

        let presentation = try write(deck)

        let moved = try element(Fixture.regularReferenceID, in: presentation).bounds
        #expect(moved.origin.x == 10 && moved.origin.y == 20)
        #expect(moved.size.width == 300 && moved.size.height == 40)
        let kept = try element(Fixture.regularVerseID, in: presentation).bounds
        #expect(kept == Fixture.document().slides[0].baseSlide.elements[1].element.bounds)
    }

    // MARK: - Errors

    @Test func unknownLayoutThrows() throws {
        let deck = Deck(name: "Sunday", groups: [
            DeckGroup(name: "A", layoutID: "NO-SUCH-LAYOUT", slides: [DeckSlide(label: "A 1", boxes: [:])]),
        ])

        #expect(throws: ProPresentationFileError.unknownLayout("NO-SUCH-LAYOUT")) {
            try ProPresentationFile.data(for: deck, themeFile: themeFile())
        }
    }

    @Test func unknownBoxThrows() throws {
        // A box of the other layout is not a box of this one.
        let deck = Deck(name: "Sunday", groups: [regularGroup("A", slides: [
            DeckSlide(label: "A 1", boxes: [Fixture.doubleVerseMainID: DeckBox(text: BoxText(plain: "Hi"))]),
        ])])

        #expect(throws: ProPresentationFileError.unknownBox(Fixture.doubleVerseMainID, layout: Fixture.regularLayoutID)) {
            try ProPresentationFile.data(for: deck, themeFile: themeFile())
        }
    }

    @Test func missingFontThrows() throws {
        var document = Fixture.document()
        document.slides[0].baseSlide.elements[1].element.text.attributes.font.name = "NoSuchFont-XYZ"
        let file = try ProThemeFile(data: document.serializedData())
        let deck = Deck(name: "Sunday", groups: [regularGroup("A", slides: [verseSlide("A 1")])])

        #expect(throws: ProPresentationFileError.fontNotFound("NoSuchFont-XYZ")) {
            try ProPresentationFile.data(for: deck, themeFile: file)
        }
    }

    // MARK: - Decoding the output

    @Test func outputHasNoUnknownFields() throws {
        let deck = Deck(name: "Sunday", groups: [
            regularGroup("A", slides: [verseSlide("A 1")]),
            doubleGroup("B", slides: [DeckSlide(label: "B 1", boxes: [
                Fixture.doubleVerseMainID: DeckBox(text: BoxText(plain: "Пример")),
                Fixture.doubleVerseSecondID: DeckBox(text: .empty),
            ])]),
        ])

        let presentation = try write(deck)

        #expect(presentation.unknownFields.data.isEmpty)
        for group in presentation.cueGroups {
            #expect(group.unknownFields.data.isEmpty)
            #expect(group.group.unknownFields.data.isEmpty)
        }
        for cue in presentation.cues {
            #expect(cue.unknownFields.data.isEmpty)
            for action in cue.actions {
                #expect(action.unknownFields.data.isEmpty)
                let slide = action.slide.presentation.baseSlide
                #expect(slide.unknownFields.data.isEmpty)
                for element in slide.elements {
                    #expect(element.unknownFields.data.isEmpty)
                    #expect(element.element.unknownFields.data.isEmpty)
                    #expect(element.element.text.unknownFields.data.isEmpty)
                }
            }
        }
    }

    /// E02-T02: protoc reads the bytes with the community schema and finds no field it doesn't
    /// know. Runs only where protoc is installed (Homebrew); skips with this reason elsewhere.
    @Test(.enabled(if: Protoc.url != nil, "protoc is not installed (E02-T02)"))
    func protocDecodesWithoutUnknownFields() throws {
        let deck = Deck(name: "Sunday", groups: [
            regularGroup("A", color: RGBAColor(red: 0, green: 0.5, blue: 1, alpha: 1), slides: [verseSlide("A 1")]),
            doubleGroup("B", slides: [DeckSlide(label: "B 1", boxes: [:])]),
        ])
        let data = try ProPresentationFile.data(for: deck, themeFile: themeFile())

        let text = try Protoc.decodePresentation(data)

        #expect(text.contains("cue_groups {"))
        let numbered = text.split(separator: "\n").filter { line in
            let trimmed = line.drop { $0 == " " }
            return trimmed.first?.isNumber == true
        }
        #expect(numbered.isEmpty, "\(numbered.count) fields protoc doesn't know")
    }

    // MARK: - Helpers

    private func themeFile() throws -> ProThemeFile {
        try ProThemeFile(data: Fixture.data())
    }

    /// The fixture, with references between the elements of its regular layout: the verse box
    /// shows only while the reference box (and an element of another slide) is visible, takes
    /// its alternate text and fill from the reference box, has builds that name itself, and the
    /// slide's build order lists both boxes and the foreign element.
    private func linkedThemeFile(foreignID: String) throws -> ProThemeFile {
        typealias DataLink = RVData_Slide.Element.DataLink
        func condition(on id: String) -> DataLink.VisibilityLink.Condition {
            var condition = DataLink.VisibilityLink.Condition()
            condition.elementVisibility.otherElementUuid.string = id
            return condition
        }
        func uuid(_ id: String) -> RVData_UUID {
            var uuid = RVData_UUID()
            uuid.string = id
            return uuid
        }
        var visibility = DataLink()
        visibility.visibilityLink.conditions = [condition(on: Fixture.regularReferenceID), condition(on: foreignID)]
        var text = DataLink()
        text.alternateText.otherElementUuid.string = Fixture.regularReferenceID
        var fill = DataLink()
        fill.alternateFill.otherElementUuid.string = Fixture.regularReferenceID

        var document = Fixture.document()
        var verse = document.slides[0].baseSlide.elements[1]
        #expect(verse.element.uuid.string == Fixture.regularVerseID)
        verse.dataLinks = [visibility, text, fill]
        verse.buildIn.elementUuid.string = Fixture.regularVerseID
        verse.buildOut.elementUuid.string = Fixture.regularVerseID
        document.slides[0].baseSlide.elements[1] = verse
        let order = [Fixture.regularReferenceID, Fixture.regularVerseID, foreignID].map(uuid)
        document.slides[0].baseSlide.elementBuildOrder = order
        document.slides[0].baseSlide.elementBuildOrderV2 = order
        return try ProThemeFile(data: document.serializedData())
    }

    private func write(_ deck: Deck, makeUUID: () -> UUID = { UUID() }) throws -> RVData_Presentation {
        let data = try ProPresentationFile.data(for: deck, themeFile: themeFile(), makeUUID: makeUUID)
        return try RVData_Presentation(serializedBytes: data)
    }

    private func verseSlide(_ label: String, text: BoxText = BoxText(plain: "Hello there.")) -> DeckSlide {
        DeckSlide(label: label, boxes: [Fixture.regularVerseID: DeckBox(text: text)])
    }

    private func regularGroup(_ name: String, color: RGBAColor? = nil, slides: [DeckSlide]) -> DeckGroup {
        DeckGroup(name: name, color: color, layoutID: Fixture.regularLayoutID, slides: slides)
    }

    private func doubleGroup(_ name: String, slides: [DeckSlide]) -> DeckGroup {
        DeckGroup(name: name, layoutID: Fixture.doubleLayoutID, slides: slides)
    }

    /// The fixture's `bibleVerse` box style.
    private func verseStyle() throws -> BoxStyle {
        try #require(themeFile().theme.layout(id: Fixture.regularLayoutID)?.box(id: Fixture.regularVerseID)).style
    }

    private func label(_ cue: RVData_Cue) -> String {
        cue.actions.first?.label.text ?? ""
    }

    /// The element of the first slide that was copied from the theme element with this id.
    private func element(_ themeID: String, in presentation: RVData_Presentation) throws -> RVData_Graphics.Element {
        let layout = try #require(Fixture.document().slides.first { slide in
            slide.baseSlide.elements.contains { $0.element.uuid.string == themeID }
        })
        let index = try #require(layout.baseSlide.elements.firstIndex { $0.element.uuid.string == themeID })
        return presentation.cues[0].actions[0].slide.presentation.baseSlide.elements[index].element
    }

    private func readRTF(_ data: Data) throws -> NSAttributedString {
        try NSAttributedString(data: data, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil)
    }

    private func expectColor(_ color: RVData_Color, _ expected: RGBAColor) {
        #expect(color.red == Float(expected.red))
        #expect(color.green == Float(expected.green))
        #expect(color.blue == Float(expected.blue))
        #expect(color.alpha == Float(expected.alpha))
    }

    private func allUUIDs(in presentation: RVData_Presentation) -> [String] {
        var ids = [presentation.uuid.string]
        ids += presentation.cueGroups.map(\.group.uuid.string)
        for cue in presentation.cues {
            ids.append(cue.uuid.string)
            for action in cue.actions {
                ids.append(action.uuid.string)
                let slide = action.slide.presentation.baseSlide
                ids.append(slide.uuid.string)
                ids += slide.elements.map(\.element.uuid.string)
            }
        }
        return ids
    }

    private func themeUUIDs() -> Set<String> {
        var ids = Set<String>()
        for slide in Fixture.document().slides {
            ids.insert(slide.baseSlide.uuid.string)
            ids.formUnion(slide.baseSlide.elements.map(\.element.uuid.string))
        }
        return ids
    }

    /// The names of the fields a message sets, in the order of its text form (top level only).
    private func fieldNames(_ message: some SwiftProtobuf.Message) -> [String] {
        var names: [String] = []
        for line in message.textFormatString().split(separator: "\n") where !line.hasPrefix(" ") && !line.hasPrefix("}") {
            let name = String(line.prefix { $0 != " " && $0 != ":" })
            if names.last != name { names.append(name) }
        }
        return names
    }
}

/// protoc from Homebrew, run on the community schema in `spikes/`.
enum Protoc {
    static let url: URL? = {
        let path = ProcessInfo.processInfo.environment["PATH"] ?? ""
        let folders = path.split(separator: ":").map(String.init) + ["/opt/homebrew/bin", "/usr/local/bin"]
        return folders
            .map { URL(fileURLWithPath: $0).appendingPathComponent("protoc") }
            .first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }()

    /// The package root: this file sits in `Tests/ProPresenterFormatTests/`.
    static let packageRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    static func decodePresentation(_ data: Data) throws -> String {
        let process = Process()
        process.executableURL = try #require(url as URL?)
        process.currentDirectoryURL = packageRoot
        process.arguments = [
            "-I", "spikes/proto", "-I", "spikes/pro-generator",
            "--decode", "rv.data.Presentation", "all.proto",
        ]
        // stdin from a file, so reading stdout to the end can't deadlock on a full pipe.
        let input = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).pro")
        try data.write(to: input)
        defer { try? FileManager.default.removeItem(at: input) }
        let output = Pipe()
        process.standardInput = try FileHandle(forReadingFrom: input)
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        #expect(process.terminationStatus == 0, "protoc exited with \(process.terminationStatus)")
        return text
    }
}
