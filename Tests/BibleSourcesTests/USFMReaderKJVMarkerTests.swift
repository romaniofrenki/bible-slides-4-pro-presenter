import BibleSources
import Foundation
import Testing
import TestSupport

// The markers of eBible's KJV (E05-T01), each with a short sample in the files' own form.
// The samples are raw strings (#"""…"""#), so every backslash is a USFM marker, never a Swift escape.
@Suite struct USFMReaderKJVMarkerTests {
    /// The verses of chapter 1 of a sample that has one chapter.
    private func chapter(_ text: String) throws -> [String?] {
        let book = try USFMReader.book(from: text, file: "kjv.usfm")
        return try #require(book.chapters.first)
    }

    @Test func aWordWithItsDictionaryNumberGivesTheWord() throws {
        let verses = try chapter(#"""
            \id GEN
            \c 1
            \p
            \v 1 In the \w beginning|strong="H7225"\w* God \w created|strong="H1254"\w* the heaven.
            """#)

        #expect(verses == [nil, "In the beginning God created the heaven."])
    }

    @Test func adjacentWordsKeepTheSourcesSpacingAroundPunctuation() throws {
        let verses = try chapter(#"""
            \id GEN
            \c 1
            \v 1 \w In|strong="H1"\w* \w the|strong="H2"\w*, \w God|strong="H3"\w*;\w and|strong="H4"\w*: \w end|strong="H5"\w*.
            """#)

        #expect(verses == [nil, "In the, God;and: end."])
    }

    @Test func addedWordsGiveTheirWordsUnmarked() throws {
        let verses = try chapter(#"""
            \id PSA
            \c 1
            \v 1 \w Blessed|strong="H0835"\w* \add is\add* the man (\add that\add*) walketh.
            """#)

        #expect(verses == [nil, "Blessed is the man (that) walketh."])
    }

    @Test func theDivineNameGivesItsWordAsWritten() throws {
        let verses = try chapter(#"""
            \id PSA
            \c 1
            \v 2 in the law of the \nd \+w LORD|strong="H3068"\+w*\nd*; and in his law.
            """#)

        #expect(verses == [nil, nil, "in the law of the LORD; and in his law."])
    }

    @Test func nestedMarkersGiveEachWordOnceWithItsAttributesDropped() throws {
        let verses = try chapter(#"""
            \id 1JN
            \c 1
            \v 1 hath the Father: \add [but] \+w he that acknowledgeth|strong="G3670"\+w* \+w the Son|strong="G5207"\+w*\add*. And \add \+nd LORD\+nd* \+w God|strong="H1"\+w*\add*.
            """#)

        #expect(verses == [nil, "hath the Father: [but] he that acknowledgeth the Son. And LORD God."])
    }

    @Test func wordsOfJesusGiveTheirWordsWithWhatIsNestedInThem() throws {
        let verses = try chapter(#"""
            \id MAT
            \c 1
            \v 13 \wj ¶ \+w Ye|strong="G5210"\+w* \+w are|strong="G2075"\+w* \+w the salt|strong="G0217"\+w* \+add  \+w of|strong="G1"\+w*\+add* \+nd LORD\+nd*:\wj* but.
            """#)

        // A made-up sample in Matthew 5:13's form. A second space after an opening marker's own
        // (the source has it after `\wj`, `\add`, `\+add`, `\nd`) stays, as does the paragraph mark:
        // the cleaner removes both.
        #expect(verses.last == "¶ Ye are the salt  of LORD: but.")
    }

    @Test func aFootnoteGivesNothing() throws {
        let verses = try chapter(#"""
            \id PSA
            \c 1
            \v 1 of the \w scornful|strong="H3887"\w*.\f + \fr 1.1 \ft ungodly: or, wicked\f*\f + \fr 1.1 \ft second note, \+nd LORD\+nd*\f*
            \v 2 Alpha\f + \fr 1.2 \ft a note\f* beta, \w gamma|strong="H1"\w*\f + \fr 1.2 \ft another\f*, delta.
            """#)

        #expect(verses == [nil, "of the scornful.", "Alpha beta, gamma, delta."])
    }

    @Test func aFootnoteBetweenTwoSpacesLeavesTheSourcesSpacesForTheCleaner() throws {
        // The reader keeps the source's characters; the two spaces that stood around the note
        // become one when the cleaner collapses whitespace (TranslationBuilderTests).
        let verses = try chapter(#"""
            \id GEN
            \c 1
            \v 1 Alpha \f + \fr 1.1 \ft note\f* beta.
            """#)

        #expect(verses == [nil, "Alpha  beta."])
    }

    @Test func headingsInsideAChapterGiveNothing() throws {
        // Psalm 119: a heading with a transliterated letter before verse 1 and between verses.
        let verses = try chapter(#"""
            \id PSA
            \c 1
            \s1 \tl  א ALEPH.\tl*
            \q1
            \v 1 \w Blessed|strong="H0835"\w* \add are\add* the undefiled.
            \q1
            \v 2 Alpha beta.
            \s1 \tl  ב BETH.\tl*
            \q1
            \v 3 Gamma.
            """#)

        #expect(verses == [nil, "Blessed are the undefiled.", "Alpha beta.", "Gamma."])
    }

    @Test func theNoteAfterALetterIsNotPartOfItsLastVerse() throws {
        let verses = try chapter(#"""
            \id ROM
            \c 1
            \v 1 \w Grace|strong="G5485"\w* \add be\add* with you. \w Amen|strong="G0281"\w*.
            \s1 Written to the Romans from Corinthus, \add and sent\add* by Phebe.
            """#)

        #expect(verses == [nil, "Grace be with you. Amen."])
    }

    @Test func aVerseGoesOnAfterAHeadingUntilTheNextVerse() throws {
        // USFM: a heading interrupts a verse; text after it, before the next `\v`, is still that verse.
        let verses = try chapter(#"""
            \id GEN
            \c 1
            \v 1 Alpha,
            \s1 A heading.
            \p beta.
            \v 2 Gamma.
            """#)

        #expect(verses == [nil, "Alpha, beta.", "Gamma."])
    }

    @Test func aBlankLineGivesNothing() throws {
        let verses = try chapter(#"""
            \id PSA
            \c 1
            \q1
            \v 3 Alpha.
            \b
            \q1
            \v 4 Beta.
            """#)

        #expect(verses == [nil, nil, nil, "Alpha.", "Beta."])
    }

    @Test func aPsalmTitleWithWordMarkersIsVerseZero() throws {
        let verses = try chapter(#"""
            \id PSA
            \c 1
            \d A \w Psalm|strong="H4210"\w* of \w David|strong="H1732"\w*, when he \w fled|strong="H1272"\w*.
            \q1
            \v 1  \nd \+w LORD|strong="H3068"\+w*\nd*, how are they increased!
            """#)

        #expect(verses == ["A Psalm of David, when he fled.", "LORD, how are they increased!"])
    }

    @Test func aSecondMainTitleInTheHeaderIsSkipped() throws {
        let book = try USFMReader.book(from: #"""
            \id 1KI 1 Kings
            \h 1 Kings
            \toc1 The First Book of the Kings
            \toc2 1 Kings
            \toc3 1Ki
            \mt1 The First Book of the Kings
            \mt2 Commonly Called the Third Book of the Kings
            \c 1
            \p
            \v 1 Alpha.
            """#, file: "1ki.usfm")

        #expect(book == USFMBook(code: "1KI", chapters: [[nil, "Alpha."]], shortName: "1 Kings", header: "1 Kings"))
    }

    @Test func theSamplesReallyHoldTheirBackslashes() {
        // A tool that saved this file could turn `\f` or `\b` into control characters.
        let sample = #"\v 1 \w a|strong="H1"\w* \f + \fr 1.1 \ft b\f*\b"#
        #expect(sample.filter { $0 == "\\" }.count == 8)
        #expect(!sample.unicodeScalars.contains { $0.properties.generalCategory == .control })
    }

    @Test(arguments: [
        // A character marker the files don't use.
        (#"\id GEN\n\c 1\n\v 1 Alpha \+wj beta\+wj*."#, "\\+wj", 3),
        // A cross reference, a note kind the files don't use.
        (#"\id GEN\n\c 1\n\v 1 Alpha \x - \xo 1.1 \xt Gen 2:1\x*."#, "\\x", 3),
        // A note's inner marker outside a note.
        (#"\id GEN\n\c 1\n\v 1 Alpha \ft beta."#, "\\ft", 3),
        // A note's end with no note open.
        (#"\id GEN\n\c 1\n\v 1 Alpha\f* beta."#, "\\f*", 3),
        // A note inside a note.
        (#"\id GEN\n\c 1\n\v 1 Alpha\f + \ft b\f + \ft c\f*\f*."#, "\\f", 3),
        // A paragraph or a verse inside a note.
        (#"\id GEN\n\c 1\n\v 1 Alpha\f + \ft b \p c\f*."#, "\\p", 3),
        (#"\id GEN\n\c 1\n\v 1 Alpha\f + \ft b \v 2 c\f*."#, "\\v", 3),
        // A heading or a character marker in the book's header.
        (#"\id GEN\n\s1 Heading\n\c 1\n\v 1 Alpha."#, "\\s1", 2),
        (#"\id GEN\n\h \w Genesis\w*\n\c 1\n\v 1 Alpha."#, "\\w", 2),
    ])
    func anUnlistedMarkerIsStillAnError(sample: String, marker: String, line: Int) {
        #expect(throws: USFMError.unknownMarker(marker, file: "kjv.usfm", line: line)) {
            try USFMReader.book(from: sample.lines, file: "kjv.usfm")
        }
    }

    @Test(arguments: [
        // A closing marker with no style open.
        (#"\id GEN\n\c 1\n\v 1 Alpha beta\add* gamma."#, "\\add*", 3),
        // A closing marker that isn't the innermost open style's.
        (#"\id GEN\n\c 1\n\v 1 \add Alpha \w beta|strong="H1"\add*\w*."#, "\\add*", 3),
        // A note's end can't close a style opened before the note.
        (#"\id GEN\n\c 1\n\v 1 \add Alpha\f + \ft b\add*\f*."#, "\\add*", 3),
    ])
    func aClosingMarkerMustCloseTheInnermostOpenStyle(sample: String, marker: String, line: Int) {
        #expect(throws: USFMError.styleNotOpen(marker, file: "kjv.usfm", line: line)) {
            try USFMReader.book(from: sample.lines, file: "kjv.usfm")
        }
    }

    @Test(arguments: [
        // Still open at the next verse, paragraph, heading, chapter, or the file's end.
        (#"\id GEN\n\c 1\n\v 1 Alpha \add beta.\n\v 2 Gamma."#, 3),
        (#"\id GEN\n\c 1\n\v 1 Alpha \add beta,\n\q1 gamma\add*."#, 3),
        (#"\id GEN\n\c 1\n\v 1 Alpha \add beta,\n\s1 Heading\n\v 2 Gamma."#, 3),
        (#"\id GEN\n\c 1\n\v 1 Alpha \add beta.\n\c 2\n\v 1 Gamma."#, 3),
        (#"\id GEN\n\c 1\n\v 1 Alpha.\n\v 2 Beta \add gamma."#, 4),
        // Still open at the end of the note it was opened in.
        (#"\id GEN\n\c 1\n\v 1 Alpha\f + \ft b \add c\f* d."#, 3),
    ])
    func aStyleMustCloseWithinItsVerseOrParagraph(sample: String, line: Int) {
        #expect(throws: USFMError.unclosedStyle("\\add", file: "kjv.usfm", line: line)) {
            try USFMReader.book(from: sample.lines, file: "kjv.usfm")
        }
    }

    @Test func aStyleMayGoOnAcrossALineWithoutAMarker() throws {
        let verses = try chapter("\\id GEN\n\\c 1\n\\v 1 Alpha \\add beta\ngamma\\add* delta.")

        #expect(verses == [nil, "Alpha beta gamma delta."])
    }

    @Test func aNoteMustCloseOnItsLine() {
        #expect(throws: USFMError.unclosedNote(file: "kjv.usfm", line: 3)) {
            try USFMReader.book(from: "\\id GEN\n\\c 1\n\\v 1 Alpha\\f + \\ft note\n\\v 2 Beta.", file: "kjv.usfm")
        }
    }

    @Test func synodalSamplesStillReadTheSame() throws {
        // The Synodal's forms, as before the KJV's markers: a title on `\d` and `\m` lines,
        // verses across `\q1` lines, lines without a marker, trailing spaces, a raw spaced hyphen.
        let lines = [
            #"\id PSA"#,
            #"\h Псалтирь"#,
            #"\toc1 Псалтирь"#,
            #"\mt1 Псалтирь"#,
            #"\c 1  "#,
            #"\d Начальнику хора.  "#,
            #"\m Псалом Давида."#,
            #"\q1"#,
            #"\v 1 Господь - Пастырь  мой;   "#,
            #"\q1"#,
            #"я ни в чем"#,
            #"\q1 не буду нуждаться:"#,
            #"\p"#,
            #"\v 2 Он покоит меня."#,
        ]

        let book = try USFMReader.book(from: lines.joined(separator: "\n"), file: "psa.usfm")

        #expect(book.chapters == [[
            "Начальнику хора. Псалом Давида.",
            "Господь - Пастырь  мой; я ни в чем не буду нуждаться:",
            "Он покоит меня.",
        ]])
    }
}
