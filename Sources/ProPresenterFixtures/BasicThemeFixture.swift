import Foundation
import ProPresenterSchema
import SwiftProtobuf

/// A look-alike of the church's `Basic theme`, built in code, so no test needs the user's file.
///
/// It has the two Bible layouts with the frames, font sizes and alignments of the real theme
/// (the box table in docs/research/2026-12-07-pro-file-format.md). The ids are made up and the
/// placeholder words are our own; nothing is copied from the real file.
public enum BasicThemeFixture {
    public static let regularLayoutID = "0E020001-0000-4000-8000-000000000001"
    public static let doubleLayoutID = "0E020001-0000-4000-8000-000000000002"

    public static let regularVerseID = "0E020001-0000-4000-8000-000000000011"
    public static let regularReferenceID = "0E020001-0000-4000-8000-000000000012"
    public static let doubleVerseMainID = "0E020001-0000-4000-8000-000000000021"
    public static let doubleReferenceMainID = "0E020001-0000-4000-8000-000000000022"
    public static let doubleVerseSecondID = "0E020001-0000-4000-8000-000000000023"
    public static let doubleReferenceSecondID = "0E020001-0000-4000-8000-000000000024"

    public static func document() -> RVData_Template.Document {
        var document = RVData_Template.Document()
        document.applicationInfo.platform = .macos
        document.applicationInfo.application = .propresenter
        document.applicationInfo.applicationVersion.majorVersion = 21
        document.applicationInfo.applicationVersion.minorVersion = 2
        document.slides = [
            layout(id: regularLayoutID, name: "BibleVerses Regular", boxes: [
                // Reference first, as in the real theme: the element order is not the slot order.
                textBox(
                    id: regularReferenceID, name: "Reference",
                    frame: (46.8, 695.7, 1826.44, 143.67), size: 80,
                    alignment: .right, vertical: .middle, placeholder: "Reference here"
                ),
                textBox(
                    id: regularVerseID, name: "bibleVerse",
                    frame: (46.8, 54.8, 1826.44, 676.33), size: 90,
                    alignment: .left, vertical: .top, placeholder: "Verse text here"
                ),
            ]),
            layout(id: doubleLayoutID, name: "BibleVerses Double Lang", boxes: [
                textBox(
                    id: doubleVerseMainID, name: "bibleVerse_main",
                    frame: (28.8, 22.4, 1862.4, 457.56), size: 75,
                    alignment: .left, vertical: .top, placeholder: "First language verse"
                ),
                textBox(
                    id: doubleReferenceMainID, name: "reference_main",
                    frame: (28.8, 459.5, 1826.44, 102.31), size: 65,
                    alignment: .right, vertical: .middle, placeholder: "First reference"
                ),
                textBox(
                    id: doubleVerseSecondID, name: "bibleVerse_de",
                    frame: (28.8, 540, 1862.4, 457.56), size: 75,
                    alignment: .left, vertical: .top, placeholder: "Second language verse"
                ),
                textBox(
                    id: doubleReferenceSecondID, name: "reference_de",
                    frame: (28.8, 977.1, 1826.44, 102.31), size: 65,
                    alignment: .right, vertical: .middle, placeholder: "Second reference"
                ),
            ]),
        ]
        return document
    }

    public static func data() -> Data {
        // A document built in code always serializes.
        try! document().serializedData()
    }

    private static func layout(id: String, name: String, boxes: [RVData_Slide.Element]) -> RVData_Template.Slide {
        var slide = RVData_Template.Slide()
        slide.name = name
        slide.baseSlide.uuid.string = id
        slide.baseSlide.size.width = 1920
        slide.baseSlide.size.height = 1080
        slide.baseSlide.elements = boxes
        return slide
    }

    private static func textBox(
        id: String,
        name: String,
        frame: (x: Double, y: Double, width: Double, height: Double),
        size: Double,
        alignment: RVData_Graphics.Text.Attributes.Alignment,
        vertical: RVData_Graphics.Text.VerticalAlignment,
        placeholder: String
    ) -> RVData_Slide.Element {
        var font = RVData_Font()
        font.name = "HelveticaNeue"
        font.family = "Helvetica Neue"
        font.size = size

        var attributes = RVData_Graphics.Text.Attributes()
        attributes.font = font
        attributes.textSolidFill = color(1, 1, 1, 1)
        attributes.paragraphStyle.alignment = alignment
        attributes.paragraphStyle.lineHeightMultiple = 1
        attributes.paragraphStyle.defaultTabInterval = 84
        var original = RVData_Graphics.Text.Attributes.CustomAttribute()
        original.range.end = Int32(placeholder.count)
        original.originalFont = font
        attributes.customAttributes = [original]

        var text = RVData_Graphics.Text()
        text.attributes = attributes
        text.verticalAlignment = vertical
        text.scaleBehavior = .none
        text.margins = RVData_Graphics.EdgeInsets()
        text.rtfData = rtf(placeholder, size: size, rightAligned: alignment == .right)

        var element = RVData_Slide.Element()
        element.element.uuid.string = id
        element.element.name = name
        element.element.bounds.origin.x = frame.x
        element.element.bounds.origin.y = frame.y
        element.element.bounds.size.width = frame.width
        element.element.bounds.size.height = frame.height
        element.element.opacity = 1
        element.element.text = text
        return element
    }

    private static func rtf(_ words: String, size: Double, rightAligned: Bool) -> Data {
        let align = rightAligned ? #"\qr"# : ""
        let halfPoints = Int(size * 2)
        return Data(#"{\rtf1\ansi{\fonttbl\f0\fnil HelveticaNeue;}\pard\#(align)\f0\fs\#(halfPoints) \#(words)}"#.utf8)
    }

    private static func color(_ red: Float, _ green: Float, _ blue: Float, _ alpha: Float) -> RVData_Color {
        var color = RVData_Color()
        color.red = red
        color.green = green
        color.blue = blue
        color.alpha = alpha
        return color
    }
}
