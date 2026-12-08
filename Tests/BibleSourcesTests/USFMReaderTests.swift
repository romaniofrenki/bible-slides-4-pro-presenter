import BibleSources
import Foundation
import Testing
import TestSupport

// The samples are raw strings (#"""…"""#), so every backslash is a USFM marker, never a Swift escape.
@Suite struct USFMReaderTests {
    @Test func readsChaptersAndVerses() throws {
        let book = try USFMReader.book(from: #"""
            \id JHN
            \h Евангелие от Иоанна
            \toc1 Евангелие от Иоанна
            \toc2 Иоанна
            \toc3 Ин
            \mt1 Евангелие от Иоанна
            \c 1
            \p
            \v 1 Альфа бета гамма.
            \v 2 Дельта эпсилон.
            \c 2
            \p
            \v 1 Дзета эта.
            """#, file: "jhn.usfm")

        #expect(book == USFMBook(code: "JHN", chapters: [
            [nil, "Альфа бета гамма.", "Дельта эпсилон."],
            [nil, "Дзета эта."],
        ], shortName: "Иоанна", header: "Евангелие от Иоанна"))
    }

    @Test func aMissingVerseIsAGap() throws {
        let book = try USFMReader.book(from: #"""
            \id JHN
            \c 1
            \v 1 Альфа.
            \v 3 Гамма.
            """#, file: "jhn.usfm")

        #expect(book.chapters == [[nil, "Альфа.", nil, "Гамма."]])
    }

    @Test func joinsAVerseAcrossParagraphLines() throws {
        // Trailing spaces, a bare marker line, a line with no marker, and marker lines with text.
        // One string per line: a multi-line literal would lose the trailing spaces in an editor.
        let lines = [
            #"\id PSA"#,
            #"\c 1  "#,
            #"\q1"#,
            #"\v 1 Альфа бета,   "#,
            #"\q1"#,
            #"гамма дельта;"#,
            #"\m эпсилон дзета,  "#,
            #"\p"#,
            #"\q1 эта."#,
            #"\v 2 Тета."#,
        ]
        let book = try USFMReader.book(from: lines.joined(separator: "\n"), file: "psa.usfm")

        #expect(book.chapters == [[nil, "Альфа бета, гамма дельта; эпсилон дзета, эта.", "Тета."]])
    }

    @Test func textIsKeptRaw() throws {
        // Cleaning is the builder's job: the reader keeps the spaced hyphen and the inner spaces.
        let book = try USFMReader.book(from: #"""
            \id PSA
            \c 1
            \v 1 Господь - Пастырь  мой;
            """#, file: "psa.usfm")

        #expect(book.chapters.last == [nil, "Господь - Пастырь  мой;"])
    }

    @Test func titleLineBecomesVerseZero() throws {
        let book = try USFMReader.book(from: #"""
            \id PSA
            \c 1
            \d Заглавие первое.
            \q1
            \v 1 Альфа.
            """#, file: "psa.usfm")

        #expect(book.chapters == [["Заглавие первое.", "Альфа."]])
    }

    @Test func paragraphTextBeforeVerseOneIsTheTitle() throws {
        // Psalm 72 in the source: a \m line, no \d.
        let book = try USFMReader.book(from: #"""
            \id PSA
            \c 1
            \m Псалом Асафа.
            \q1
            \v 1 Альфа.
            """#, file: "psa.usfm")

        #expect(book.chapters == [["Псалом Асафа.", "Альфа."]])
    }

    @Test func titleAfterDescriptorAndParagraph() throws {
        // Psalms 10 and 13 in the source: a \d line, then a \m line, then verse 1.
        let book = try USFMReader.book(from: #"""
            \id PSA
            \c 1
            \d Начальнику хора.
            \m Псалом Давида.
            \q1
            \v 1 Альфа.
            """#, file: "psa.usfm")

        #expect(book.chapters == [["Начальнику хора. Псалом Давида.", "Альфа."]])
    }

    @Test(arguments: [
        // A cross reference inside a verse (a note kind no source file uses).
        (#"\id GEN\n\c 1\n\v 1 Альфа \x + ссылка\x*"#, "\\x", 3),
        // A header marker the files don't use.
        (#"\id GEN\n\ide UTF-8\n\c 1\n\v 1 Альфа."#, "\\ide", 2),
        // A header marker after the first chapter.
        (#"\id GEN\n\c 1\n\h Бытие\n\v 1 Альфа."#, "\\h", 3),
        // A paragraph marker before the first chapter.
        (#"\id GEN\n\p\n\c 1\n\v 1 Альфа."#, "\\p", 2),
        // A backslash with no marker name.
        (#"\id GEN\n\c 1\n\v 1 Альфа \ бета."#, "\\", 3),
    ])
    func unknownMarkerNamesItAndItsLine(sample: String, marker: String, line: Int) {
        #expect(throws: USFMError.unknownMarker(marker, file: "gen.usfm", line: line)) {
            try USFMReader.book(from: sample.lines, file: "gen.usfm")
        }
    }

    @Test func verseBridgeIsAnError() {
        #expect(throws: USFMError.invalidNumber(#"\v 1-2"#, file: "gen.usfm", line: 3)) {
            try USFMReader.book(from: #"""
                \id GEN
                \c 1
                \v 1-2 Альфа.
                """#, file: "gen.usfm")
        }
    }

    @Test(arguments: [#"\c 0"#, #"\c -1"#, #"\c один"#, #"\c"#])
    func chapterNumberMustBeAPositiveInteger(chapter: String) {
        #expect(throws: USFMError.invalidNumber(chapter, file: "gen.usfm", line: 2)) {
            try USFMReader.book(from: "\\id GEN\n" + chapter + "\n\\v 1 Альфа.", file: "gen.usfm")
        }
    }

    @Test func verseZeroIsAnError() {
        #expect(throws: USFMError.invalidNumber(#"\v 0"#, file: "gen.usfm", line: 3)) {
            try USFMReader.book(from: "\\id GEN\n\\c 1\n\\v 0 Альфа.", file: "gen.usfm")
        }
    }

    @Test func verseBeforeAnyChapterIsAnError() {
        #expect(throws: USFMError.verseOutsideChapter(file: "gen.usfm", line: 2)) {
            try USFMReader.book(from: "\\id GEN\n\\v 1 Альфа.\n\\c 1", file: "gen.usfm")
        }
    }

    @Test func duplicateVerseIsAnError() {
        #expect(throws: USFMError.duplicateVerse(file: "gen.usfm", chapter: 1, verse: 2)) {
            try USFMReader.book(from: #"""
                \id GEN
                \c 1
                \v 1 Альфа.
                \v 2 Бета.
                \v 2 Гамма.
                """#, file: "gen.usfm")
        }
    }

    @Test func aVerseWithNoTextIsAGap() throws {
        let book = try USFMReader.book(from: "\\id JHN\n\\c 1\n\\v 1 Альфа.\n\\v 2  \n\\q1\n\\v 3 Гамма.", file: "jhn.usfm")

        #expect(book.chapters == [[nil, "Альфа.", nil, "Гамма."]])
    }

    @Test func crlfLineEndsReadLikeLF() throws {
        let lf = "\\id PSA\n\\c 1\n\\d Псалом.\n\\q1\n\\v 1 Альфа,\n\\q1\nбета.\n\\v 2 Гамма."
        let crlf = lf.replacingOccurrences(of: "\n", with: "\r\n")
        #expect(crlf.unicodeScalars.filter { $0 == "\r" }.count == 7)

        let book = try USFMReader.book(from: crlf, file: "psa.usfm")

        #expect(book == (try USFMReader.book(from: lf, file: "psa.usfm")))
        #expect(book.chapters == [["Псалом.", "Альфа, бета.", "Гамма."]])
    }

    @Test func crlfErrorsGiveTheRightLine() {
        #expect(throws: USFMError.unknownMarker(#"\x"#, file: "gen.usfm", line: 4)) {
            try USFMReader.book(from: "\\id GEN\r\n\\c 1\r\n\\v 1 Альфа.\r\n\\x ссылка\r\n", file: "gen.usfm")
        }
    }

    @Test func chapterWithoutVersesIsAnError() {
        #expect(throws: USFMError.chapterWithoutVerses(file: "gen.usfm", chapter: 2)) {
            try USFMReader.book(from: "\\id GEN\n\\c 1\n\\v 1 Альфа.\n\\c 2\n\\d Заголовок.\n\\c 3\n\\v 1 Бета.", file: "gen.usfm")
        }
        #expect(throws: USFMError.chapterWithoutVerses(file: "gen.usfm", chapter: 1)) {
            try USFMReader.book(from: "\\id GEN\n\\c 1", file: "gen.usfm")
        }
    }

    @Test(arguments: [
        // Chapter 2 skipped.
        ("\\id GEN\n\\c 1\n\\v 1 Альфа.\n\\c 3\n\\v 1 Бета.", 3, 4),
        // Chapter 2 twice.
        ("\\id GEN\n\\c 1\n\\v 1 Альфа.\n\\c 2\n\\v 1 Бета.\n\\c 2\n\\v 2 Гамма.", 2, 6),
        // A book that doesn't start at chapter 1.
        ("\\id GEN\n\\c 2\n\\v 1 Альфа.", 2, 2),
    ])
    func chapterOutOfOrderIsAnError(sample: String, chapter: Int, line: Int) {
        #expect(throws: USFMError.chapterOutOfOrder(file: "gen.usfm", chapter: chapter, line: line)) {
            try USFMReader.book(from: sample, file: "gen.usfm")
        }
    }

    @Test func dropsABOM() throws {
        let bom = String(Character(Unicode.Scalar(0xFEFF)!))
        let book = try USFMReader.book(from: bom + "\\id GEN\n\\c 1\n\\v 1 Альфа.", file: "gen.usfm")

        #expect(book == USFMBook(code: "GEN", chapters: [[nil, "Альфа."]]))
    }

    @Test(arguments: [
        "\\h Бытие\n\\c 1\n\\v 1 Альфа.",
        "текст\n\\id GEN\n\\c 1\n\\v 1 Альфа.",
        "\\id\n\\c 1\n\\v 1 Альфа.",
        "",
    ])
    func missingIDIsAnError(text: String) {
        #expect(throws: USFMError.missingBookID(file: "gen.usfm")) {
            try USFMReader.book(from: text, file: "gen.usfm")
        }
    }

    @Test func booksInAFolderComeInCanonOrderAndFrontMatterIsSkipped() throws {
        let folder = try TemporaryFolder()
        try folder.write("10-JHN.usfm", "\\id JHN\n\\c 1\n\\v 1 Альфа.")
        try folder.write("20-GEN.usfm", "\\id GEN\n\\c 1\n\\v 1 Бета.")
        try folder.write("00-FRT.usfm", "\\id FRT\n\\c 1\n\\v 1 Гамма.")
        try folder.write("notes.txt", "not a USFM file")

        let books = try USFMReader.books(inFolder: folder.url)

        #expect(books.map(\.code) == ["GEN", "JHN"])
    }

    @Test func aBookInTwoFilesIsAnError() throws {
        let folder = try TemporaryFolder()
        try folder.write("a.usfm", "\\id GEN\n\\c 1\n\\v 1 Альфа.")
        try folder.write("b.usfm", "\\id GEN\n\\c 1\n\\v 1 Бета.")

        #expect(throws: USFMError.duplicateBook("GEN", file: "b.usfm")) {
            try USFMReader.books(inFolder: folder.url)
        }
    }

    /// A book's name is its `\toc2`, else its `\h`, else its code; the first of each counts.
    @Test func theHeadersNamesAreKept() throws {
        let both = try USFMReader.book(from: "\\id GEN\n\\h  Книга Начал \n\\toc2 Начало\n\\toc2 Другое\n\\c 1\n\\v 1 Альфа.", file: "gen.usfm")
        #expect(both.shortName == "Начало")
        #expect(both.header == "Книга Начал")
        #expect(both.name == "Начало")

        let header = try USFMReader.book(from: "\\id GEN\n\\h Книга Начал\n\\toc2   \n\\c 1\n\\v 1 Альфа.", file: "gen.usfm")
        #expect(header.shortName == nil)
        #expect(header.name == "Книга Начал")

        let none = try USFMReader.book(from: "\\id GEN\n\\c 1\n\\v 1 Альфа.", file: "gen.usfm")
        #expect(none.shortName == nil)
        #expect(none.header == nil)
        #expect(none.name == "GEN")
    }

    /// Files' texts read in memory give what the same files in a folder give: canon order, front
    /// matter skipped, a book in two files an error naming the later file by name.
    @Test func textsInMemoryReadAsTheSameFilesInAFolder() throws {
        let files = [
            ("20-GEN.usfm", "\\id GEN\n\\toc2 Бытие\n\\c 1\n\\v 1 Бета."),
            ("10-JHN.usfm", "\\id JHN\n\\c 1\n\\v 1 Альфа."),
            ("00-FRT.usfm", "\\id FRT\n\\c 1\n\\v 1 Гамма."),
        ]
        let folder = try TemporaryFolder()
        for (name, text) in files { try folder.write(name, text) }

        let inMemory = try USFMReader.books(from: files.map { (file: $0.0, text: $0.1) })

        #expect(inMemory == (try USFMReader.books(inFolder: folder.url)))
        #expect(inMemory.map(\.code) == ["GEN", "JHN"])
        #expect(inMemory.map(\.name) == ["Бытие", "JHN"])
        #expect(throws: USFMError.duplicateBook("GEN", file: "b.usfm")) {
            try USFMReader.books(from: [(file: "b.usfm", text: "\\id GEN\n\\c 1\n\\v 1 Бета."),
                                        (file: "a.usfm", text: "\\id GEN\n\\c 1\n\\v 1 Альфа.")])
        }
    }

    /// A chapter above 200 or a verse above 300 is refused before any chapter is built for it.
    @Test func numbersAboveTheCapsAreRefused() throws {
        #expect(throws: USFMError.numberOutOfRange(#"\c 201"#, file: "gen.usfm", line: 2)) {
            try USFMReader.book(from: "\\id GEN\n\\c 201\n\\v 1 Альфа.", file: "gen.usfm")
        }
        #expect(throws: USFMError.numberOutOfRange(#"\v 999999999"#, file: "gen.usfm", line: 3)) {
            try USFMReader.book(from: "\\id GEN\n\\c 1\n\\v 999999999 Альфа.", file: "gen.usfm")
        }
        #expect(try USFMReader.book(from: "\\id GEN\n\\c 1\n\\v 300 Альфа.", file: "gen.usfm").chapters[0].count == 301)
    }
}
