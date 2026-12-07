import Foundation
import ProPresenterSchema
import SwiftProtobuf
import Testing

@Suite("ProPresenterSchema round-trip")
struct RoundTripTests {
    @Test func builtPresentationRoundTrips() throws {
        let presentation = makePresentation()

        let bytes: Data = try presentation.serializedData()
        let decoded = try RVData_Presentation(serializedBytes: bytes)

        #expect(decoded == presentation)
        #expect(try decoded.serializedData() == bytes)
        #expect(decoded.cueGroups.first?.group.name == "Psalm 23")
        #expect(decoded.cues.first?.actions.first?.slide.presentation.baseSlide
            .elements.first?.element.text.rtfData == Data(#"{\rtf1 test}"#.utf8))
    }

    @Test func unknownFieldsSurvive() throws {
        let known: Data = try makePresentation().serializedData()
        // Field 9999, wire type 0 (varint), value 42: no field of Presentation has this number.
        let unknown = varint(UInt64(9999 << 3)) + varint(42)
        let bytes = known + unknown

        let decoded = try RVData_Presentation(serializedBytes: bytes)
        let reencoded: Data = try decoded.serializedData()

        #expect(decoded.unknownFields.data == unknown)
        #expect(reencoded == bytes)
    }

    @Test func unknownFieldNestedInSlideSurvives() throws {
        // Field 9, varint 7: Slide uses numbers 1–8 only. This is what copying theme slides relies on.
        let unknown = varint(UInt64(9 << 3)) + varint(7)
        var presentation = makePresentation()
        let slide = presentation.cues[0].actions[0].slide.presentation.baseSlide
        let slideBytes: Data = try slide.serializedData()
        presentation.cues[0].actions[0].slide.presentation.baseSlide =
            try RVData_Slide(serializedBytes: slideBytes + unknown)
        let bytes: Data = try presentation.serializedData()

        let decoded = try RVData_Presentation(serializedBytes: bytes)
        let reencoded: Data = try decoded.serializedData()

        #expect(decoded.unknownFields.data.isEmpty)
        #expect(decoded.cues[0].actions[0].slide.presentation.baseSlide.unknownFields.data == unknown)
        #expect(reencoded == bytes)
    }

    @Test func lowNumberedUnknownFieldMovesAfterKnownFields() throws {
        let known: Data = try makePresentation().serializedData()
        // Field 16, varint 5: Presentation skips 16 (15 and 17 are used). Placed first, before field 2.
        let unknown = varint(UInt64(16 << 3)) + varint(5)
        let bytes = unknown + known

        let decoded = try RVData_Presentation(serializedBytes: bytes)
        let reencoded: Data = try decoded.serializedData()

        // The value survives, but swift-protobuf writes unknown fields after all known ones.
        #expect(decoded.unknownFields.data == unknown)
        #expect(reencoded == known + unknown)
        #expect(reencoded != bytes)
    }

    @Test func templateDocumentRoundTrips() throws {
        var slide = RVData_Template.Slide()
        slide.name = "BibleVerses Regular"
        slide.baseSlide.uuid.string = "0D1E2F30-4152-4637-8899-AABBCCDDEEFF"
        var document = RVData_Template.Document()
        document.slides = [slide]

        let bytes: Data = try document.serializedData()
        let decoded = try RVData_Template.Document(serializedBytes: bytes)

        #expect(decoded == document)
        #expect(try decoded.serializedData() == bytes)
        #expect(decoded.slides.map(\.name) == ["BibleVerses Regular"])
    }
}

private func makePresentation() -> RVData_Presentation {
    var element = RVData_Slide.Element()
    element.element.uuid.string = "6F1C2B4A-1D2E-4F30-9A5B-112233445566"
    element.element.name = "bibleVerse"
    element.element.text.rtfData = Data(#"{\rtf1 test}"#.utf8)

    var action = RVData_Action()
    action.uuid.string = "7A8B9C0D-1E2F-4A3B-8C4D-5E6F708192A3"
    action.type = .presentationSlide
    action.slide.presentation.baseSlide.uuid.string = "8B9C0D1E-2F3A-4B4C-9D5E-6F708192A3B4"
    action.slide.presentation.baseSlide.elements = [element]

    var cue = RVData_Cue()
    cue.uuid.string = "9C0D1E2F-3A4B-4C5D-8E6F-708192A3B4C5"
    cue.actions = [action]

    var group = RVData_Presentation.CueGroup()
    group.group.uuid.string = "AD1E2F3A-4B5C-4D6E-9F70-8192A3B4C5D6"
    group.group.name = "Psalm 23"
    group.group.color.red = 0.2
    group.group.color.green = 0.4
    group.group.color.blue = 0.8
    group.group.color.alpha = 1
    group.cueIdentifiers = [cue.uuid]

    var presentation = RVData_Presentation()
    presentation.uuid.string = "BE2F3A4B-5C6D-4E7F-8091-A2B3C4D5E6F7"
    presentation.name = "Round-trip test"
    presentation.cueGroups = [group]
    presentation.cues = [cue]
    return presentation
}

private func varint(_ value: UInt64) -> Data {
    var value = value
    var bytes = Data()
    while value >= 0x80 {
        bytes.append(UInt8(value & 0x7F) | 0x80)
        value >>= 7
    }
    bytes.append(UInt8(value))
    return bytes
}
