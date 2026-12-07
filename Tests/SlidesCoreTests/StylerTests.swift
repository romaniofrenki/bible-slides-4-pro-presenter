import AppKit
import SlidesCore
import Testing

@Suite("Styler")
struct StylerTests {
    typealias Segment = BoxText.Segment

    private let white = RGBAColor(red: 1, green: 1, blue: 1, alpha: 1)

    /// The box style of the RTF note's recipe: HelveticaNeue 90, left, white, tab interval 84.
    private func verseStyle(
        alignment: BoxStyle.Alignment = .left,
        capitalization: BoxStyle.Capitalization = .none
    ) -> BoxStyle {
        BoxStyle(
            fontName: "HelveticaNeue", fontSize: 90, textColor: white, alignment: alignment,
            defaultTabInterval: 84, capitalization: capitalization
        )
    }

    private let twoVerses = BoxText([
        Segment(text: "Hello there.", verseNumber: 1),
        Segment(text: "Пример", verseNumber: 2),
    ])

    @Test func writtenStringJoinsSegmentsWithOneSpace() throws {
        let written = try Styler.writtenString(for: twoVerses, style: verseStyle())

        #expect(written.string == "1Hello there. 2Пример")
        for index in 0..<written.length {
            let superscript = written.attribute(.superscript, at: index, effectiveRange: nil) as? Int
            #expect(superscript == ([0, 14].contains(index) ? 1 : nil), "index \(index)")
            let font = try #require(written.attribute(.font, at: index, effectiveRange: nil) as? NSFont)
            #expect(font.fontName == "HelveticaNeue")
            #expect(font.pointSize == 90)
        }
    }

    @Test func writtenRTFMatchesProPresentersForm() throws {
        // The example block of docs/research/2026-12-07-rtf-through-nsattributedstring.md, §The recipe.
        let expected = #"""
        {\rtf1\ansi\ansicpg1252\cocoartf2908
        \cocoatextscaling0\cocoaplatform0{\fonttbl\f0\fnil\fcharset0 HelveticaNeue;}
        {\colortbl;\red255\green255\blue255;\red255\green255\blue255;}
        {\*\expandedcolortbl;;\cssrgb\c100000\c100000\c100000;}
        \deftab1680
        \pard\pardeftab1680\pardirnatural\partightenfactor0

        \f0\fs180 \cf2 \super 1\nosupersub Hello there. \super 2\nosupersub \uc0\u1055 \u1088 \u1080 \u1084 \u1077 \u1088 }
        """#

        let written = try Styler.writtenString(for: twoVerses, style: verseStyle())

        #expect(withoutCocoaVersion(try rtf(written)) == withoutCocoaVersion(expected))
    }

    @Test func rightAlignedStyleWritesQR() throws {
        let written = try Styler.writtenString(for: BoxText(plain: "Пример 1:2"), style: verseStyle(alignment: .right))

        #expect(try rtf(written).contains(#"\qr"#))
    }

    @Test func emptyTextGivesEmptyString() throws {
        let written = try Styler.writtenString(for: .empty, style: verseStyle())

        #expect(written.length == 0)
        let text = try rtf(written)
        #expect(!text.contains(#"\pard"#))
        #expect(!text.contains(#"\fs"#))
    }

    @Test func segmentWithoutNumberHasNoSuperscript() throws {
        let written = try Styler.writtenString(for: BoxText(plain: "Hello there."), style: verseStyle())

        #expect(written.string == "Hello there.")
        for index in 0..<written.length {
            #expect(written.attribute(.superscript, at: index, effectiveRange: nil) == nil)
        }
    }

    @Test func lineBreakAndNonLatinTextSurviveRTFRoundTrip() throws {
        let original = "Раз\nдва — «три»"
        let written = try Styler.writtenString(for: BoxText(plain: original), style: verseStyle())

        let data = try written.data(
            from: NSRange(location: 0, length: written.length),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
        )
        let readBack = try NSAttributedString(
            data: data, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil
        )

        #expect(readBack.string == original)
    }

    @Test func drawnStringScalesNumbersAndDropsSuperscript() throws {
        let drawn = try Styler.drawnString(for: twoVerses, style: verseStyle())

        #expect(drawn.string == "1Hello there. 2Пример")
        for index in 0..<drawn.length {
            #expect(drawn.attribute(.superscript, at: index, effectiveRange: nil) == nil, "index \(index)")
            let font = try #require(drawn.attribute(.font, at: index, effectiveRange: nil) as? NSFont)
            #expect(font.fontName == "HelveticaNeue")
            if [0, 14].contains(index) {
                #expect(abs(font.pointSize - 90 * Styler.verseNumberScale) < 0.001, "index \(index)")
            } else {
                #expect(font.pointSize == 90, "index \(index)")
            }
        }
    }

    @Test func drawnStringAppliesCapitalization() throws {
        let style = verseStyle(capitalization: .allCaps)

        let drawn = try Styler.drawnString(for: twoVerses, style: style)
        let written = try Styler.writtenString(for: twoVerses, style: style)

        #expect(drawn.string == "1HELLO THERE. 2ПРИМЕР")
        #expect(written.string == "1Hello there. 2Пример")
    }

    /// Title and start case raise the first letter of each word and leave the rest as typed:
    /// lowering "LORD" would draw text narrower than ProPresenter does, and the fit check
    /// would then pass text that overflows.
    @Test(arguments: [BoxStyle.Capitalization.titleCase, .startCase])
    func titleCaseRaisesFirstLettersOnly(_ capitalization: BoxStyle.Capitalization) throws {
        let text = BoxText(plain: "the LORD is my shepherd")

        let drawn = try Styler.drawnString(for: text, style: verseStyle(capitalization: capitalization))

        #expect(drawn.string == "The LORD Is My Shepherd")
    }

    @Test func emptySegmentWithoutNumberAddsNoSpace() throws {
        let text = BoxText([Segment(text: "a"), Segment(text: ""), Segment(text: "b")])

        #expect(try Styler.writtenString(for: text, style: verseStyle()).string == "a b")
        #expect(try Styler.drawnString(for: text, style: verseStyle()).string == "a b")
    }

    /// Kerning and line spacing are written into RTF by ProPresenter when a box sets them
    /// (RTF note, §What the RTF carries), so both strings carry them.
    @Test func kerningAndLineHeightReachBothStrings() throws {
        var style = verseStyle()
        style.kerning = -3
        style.lineHeightMultiple = 1.8

        for string in [
            try Styler.writtenString(for: twoVerses, style: style),
            try Styler.drawnString(for: twoVerses, style: style),
        ] {
            #expect(string.attribute(.kern, at: 3, effectiveRange: nil) as? Double == -3)
            let paragraph = try #require(string.attribute(.paragraphStyle, at: 3, effectiveRange: nil) as? NSParagraphStyle)
            #expect(paragraph.lineHeightMultiple == 1.8)
        }
    }

    @Test func missingFontThrows() {
        let style = BoxStyle(fontName: "NoSuchFont-XYZ", fontSize: 90)

        #expect(throws: StylerError.fontNotFound("NoSuchFont-XYZ")) {
            try Styler.writtenString(for: twoVerses, style: style)
        }
        #expect(throws: StylerError.fontNotFound("NoSuchFont-XYZ")) {
            try Styler.drawnString(for: twoVerses, style: style)
        }
    }

    // MARK: - Helpers

    private func rtf(_ string: NSAttributedString) throws -> String {
        let data = try string.data(
            from: NSRange(location: 0, length: string.length),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
        )
        return String(decoding: data, as: UTF8.self)
    }

    /// The `\cocoartfN` number is the running Cocoa's, not ours (RTF note).
    private func withoutCocoaVersion(_ rtf: String) -> String {
        rtf.replacingOccurrences(of: #"\\cocoartf[0-9]+"#, with: #"\\cocoartf"#, options: .regularExpression)
    }

    /// A part (SPL-5) is information for the preview and the report: it draws and writes as a
    /// segment without one.
    @Test func stylerIgnoresThePart() throws {
        let parts = BoxText(twoVerses.segments.enumerated().map { index, segment in
            var part = segment
            part.part = .init(index: index + 1, count: 2)
            return part
        })
        #expect(try Styler.writtenString(for: parts, style: verseStyle())
                == (try Styler.writtenString(for: twoVerses, style: verseStyle())))
        #expect(try Styler.drawnString(for: parts, style: verseStyle())
                == (try Styler.drawnString(for: twoVerses, style: verseStyle())))
    }
}
