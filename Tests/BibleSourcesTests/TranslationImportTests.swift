import BibleSources
import Foundation
import SlidesCore
import Testing
import TestSupport

/// A made-up translation in the app's own format: made-up words only.
func madeUpTranslation(id: String = "made-up", books: [TranslationData.BookData]? = nil,
                       corrections: [Numbering.Correction] = []) -> TranslationData {
    TranslationData(
        info: TranslationInfo(id: id, name: "Выдуманный перевод", shortName: "ВП", language: "ru",
                              numbering: Numbering(scheme: "rsc", corrections: corrections)),
        books: books ?? [
            TranslationData.BookData(code: "GEN", name: "Начало", chapters: [[nil, "Слово  одно.", "Слово--два."], [nil, "Слово три."]]),
            TranslationData.BookData(code: "JHN", name: "От Выдуманного", chapters: [["Заглавие.", "Слово четыре.", nil, "Слово пять."]]),
        ]
    )
}

/// Made-up USFM files: Genesis with its `\toc2`, John with its `\h` only, front matter.
let madeUpUSFM: [(name: String, text: String)] = [
    ("02-GEN.usfm", #"\id GEN\n\h Книга Начал\n\toc2 Начало\n\c 1\n\p\n\v 1 Слово  одно\n\q1 и  дело.\n\v 2 Слово--два.\n\c 2\n\v 1 Слово три."#.lines),
    ("44-JHN.usfm", #"\id JHN\n\h От Выдуманного\n\c 1\n\d Заглавие.\n\v 1 Слово четыре.\n\v 3 Слово пять."#.lines),
    ("00-FRT.usfm", #"\id FRT\n\c 1\n\v 1 Предисловие."#.lines),
]

private func importError(_ body: () throws -> Void) -> TranslationImportError? {
    do {
        try body()
        return nil
    } catch {
        return error as? TranslationImportError
    }
}

private func zip(_ members: [(name: String, text: String)], _ change: (inout ZipWriter) -> Void = { _ in }) -> Data {
    var writer = ZipWriter(members.map { ZipWriter.Member($0.name, Data($0.text.utf8)) })
    change(&writer)
    return writer.data()
}

struct TranslationImportTests {
    // MARK: - The two formats

    @Test func theAppsOwnFileIsTakenAsItIs() throws {
        let folder = try TemporaryFolder()
        let file = folder.url.appendingPathComponent("mine.json")
        let data = madeUpTranslation(corrections: [Numbering.Correction(from: "GEN 2:1", to: "GEN 1:3")])
        try data.encoded().write(to: file)

        let draft = try TranslationImport.read(file)

        #expect(draft.file == "mine.json")
        #expect(draft.data == data, "its text is already ours: nothing is cleaned")
        #expect(draft.proposed == data.info, "it proposes its own info, corrections included")
        #expect(draft.counts == TranslationImport.Counts(books: 2, chapters: 3, verses: 5))
    }

    @Test func aFolderOfUSFMIsReadWithItsBookNamesAndCleanedOfWhitespaceOnly() throws {
        let sandbox = try TemporaryFolder()
        let folder = sandbox.url.appendingPathComponent("Made Up_usfm")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for file in madeUpUSFM { try Data(file.text.utf8).write(to: folder.appendingPathComponent(file.name)) }

        let draft = try TranslationImport.read(folder)

        #expect(draft.file == "Made Up_usfm")
        #expect(draft.data.books == [
            TranslationData.BookData(code: "GEN", name: "Начало", chapters: [[nil, "Слово одно и дело.", "Слово--два."], [nil, "Слово три."]]),
            TranslationData.BookData(code: "JHN", name: "От Выдуманного", chapters: [["Заглавие.", "Слово четыре.", nil, "Слово пять."]]),
        ])
        #expect(draft.proposed == TranslationInfo(id: "made-up-usfm", name: "Made Up_usfm", shortName: "", language: "",
                                                  numbering: Numbering(scheme: "eng", corrections: [])))
        #expect(draft.counts == TranslationImport.Counts(books: 2, chapters: 3, verses: 5))
    }

    /// macOS's resource forks are not text: a folder copied by the Finder or unpacked from a ZIP can
    /// hold a `._*` beside each file, as a ZIP's members do.
    @Test func aFolderLeavesResourceForksAlone() throws {
        let sandbox = try TemporaryFolder()
        let folder = sandbox.url.appendingPathComponent("made-up")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for file in madeUpUSFM { try Data(file.text.utf8).write(to: folder.appendingPathComponent(file.name)) }
        try Data([0x00, 0x05, 0x16, 0x07, 0xFF]).write(to: folder.appendingPathComponent("._02-GEN.usfm"))
        try Data([0x00, 0x05]).write(to: folder.appendingPathComponent("._Book.usfm"))

        let draft = try TranslationImport.read(folder)

        #expect(draft.counts == TranslationImport.Counts(books: 2, chapters: 3, verses: 5))
    }

    /// A file's size is checked before it is read. The files are sparse: their size is set, no bytes are written.
    private func sparse(_ url: URL, size: Int) throws {
        FileManager.default.createFile(atPath: url.path, contents: nil)
        let handle = try FileHandle(forWritingTo: url)
        try handle.truncate(atOffset: UInt64(size))
        try handle.close()
    }

    @Test func aTranslationFileAboveTheCapIsRefusedBeforeItIsRead() throws {
        let sandbox = try TemporaryFolder()
        try sparse(sandbox.url.appendingPathComponent("huge.json"), size: ZipArchive.maxTotalSize + 1)

        let error = importError { _ = try TranslationImport.read(sandbox.url.appendingPathComponent("huge.json")) }

        #expect(error == .tooLarge(file: "huge.json", limitMB: 512))
    }

    @Test func aFolderFileAboveTheCapIsRefusedBeforeItIsRead() throws {
        let sandbox = try TemporaryFolder()
        let folder = sandbox.url.appendingPathComponent("made-up")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try sparse(folder.appendingPathComponent("02-GEN.usfm"), size: ZipArchive.maxMemberSize + 1)

        let error = importError { _ = try TranslationImport.read(folder) }

        #expect(error == .tooLarge(file: "02-GEN.usfm", limitMB: 256))
    }

    @Test func aFolderWithMoreFilesThanAnArchiveMayHoldIsRefused() throws {
        let sandbox = try TemporaryFolder()
        let folder = sandbox.url.appendingPathComponent("made-up")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for number in 0...ZipArchive.maxMembers { try Data().write(to: folder.appendingPathComponent("\(number).usfm")) }

        let error = importError { _ = try TranslationImport.read(folder) }

        #expect(error == .tooManyFiles(file: "made-up", limit: ZipArchive.maxMembers))
    }

    /// A ZIP is read in memory: the members in any order and under any folder give the folder's
    /// books, its other members are left alone, and nothing is written anywhere.
    @Test func aZipOfTheFilesGivesTheFoldersDraftAndWritesNothing() throws {
        let sandbox = try TemporaryFolder()
        let folder = sandbox.url.appendingPathComponent("made-up")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for file in madeUpUSFM { try Data(file.text.utf8).write(to: folder.appendingPathComponent(file.name)) }
        let members = madeUpUSFM.reversed().map { (name: "usfm/" + $0.name, text: $0.text) }
            + [(name: "readme.txt", text: "не USFM"), (name: "__MACOSX/usfm/._02-GEN.usfm", text: "\u{0}\u{5}")]
        let file = sandbox.url.appendingPathComponent("made-up.zip")
        try zip(members).write(to: file)
        let before = try FileManager.default.subpathsOfDirectory(atPath: sandbox.url.path).sorted()

        let draft = try TranslationImport.read(file)

        #expect(draft.data.books == (try TranslationImport.read(folder)).data.books)
        #expect(draft.proposed.name == "made-up")
        #expect(draft.proposed.id == "made-up")
        #expect(try FileManager.default.subpathsOfDirectory(atPath: sandbox.url.path).sorted() == before)
    }

    /// A member's name only chooses it: `../` and a leading `/` reach no file.
    @Test func hostileMemberNamesAreOnlyKeys() throws {
        let sandbox = try TemporaryFolder()
        let file = sandbox.url.appendingPathComponent("hostile.zip")
        try zip([(name: "../../GEN.usfm", text: madeUpUSFM[0].text), (name: "/tmp/JHN.usfm", text: madeUpUSFM[1].text)]).write(to: file)
        let before = try FileManager.default.subpathsOfDirectory(atPath: sandbox.url.path).sorted()
        let parent = sandbox.url.deletingLastPathComponent()

        let draft = try TranslationImport.read(file)

        #expect(draft.data.books.map(\.code) == ["GEN", "JHN"])
        #expect(try FileManager.default.subpathsOfDirectory(atPath: sandbox.url.path).sorted() == before)
        #expect(!FileManager.default.fileExists(atPath: parent.appendingPathComponent("GEN.usfm").path))
        #expect(!FileManager.default.fileExists(atPath: "/tmp/JHN.usfm"))
    }

    @Test func aHostileArchiveIsRefusedWithTheArchivesErrorAndNothingIsWritten() throws {
        let sandbox = try TemporaryFolder()
        let inflating = sandbox.url.appendingPathComponent("inflating.zip")
        try zip([(name: "../GEN.usfm", text: madeUpUSFM[0].text), (name: "/JHN.usfm", text: madeUpUSFM[1].text)]) { writer in
            writer.members[0].declaredSize = 10
        }.write(to: inflating)
        let many = sandbox.url.appendingPathComponent("many.zip")
        try zip((0...ZipArchive.maxMembers).map { (name: "../\($0).usfm", text: "") }).write(to: many)
        let before = try FileManager.default.subpathsOfDirectory(atPath: sandbox.url.path).sorted()

        let first = importError { _ = try TranslationImport.read(inflating) }
        #expect(first == .damaged(file: "inflating.zip", .wrongSize(member: "../GEN.usfm")))
        #expect(first?.sentence == ZipArchive.Error.wrongSize(member: "../GEN.usfm").sentence(file: "inflating.zip"))
        #expect(importError { _ = try TranslationImport.read(many) }
            == .damaged(file: "many.zip", .tooManyMembers(ZipArchive.maxMembers + 1)))
        #expect(try FileManager.default.subpathsOfDirectory(atPath: sandbox.url.path).sorted() == before)
    }

    // MARK: - What can't be read

    @Test func filesThatArentATranslation() throws {
        let folder = try TemporaryFolder()
        try folder.write("notes.txt", "не перевод")
        try folder.write("broken.json", "{ не JSON")
        try folder.write("other.json", #"{"books": []}"#)
        try folder.write("wrong.json", #"{"info": {"id": 1}, "books": []}"#)
        try folder.write("not.zip", "не ZIP")
        try FileManager.default.createDirectory(at: folder.url.appendingPathComponent("empty"), withIntermediateDirectories: true)
        try zip([(name: "readme.txt", text: "не USFM")]).write(to: folder.url.appendingPathComponent("plain.zip"))
        var binary = ZipWriter([ZipWriter.Member("GEN.usfm", Data([0xFF, 0xFE, 0x00]))])
        binary.members[0].deflate = false
        try binary.data().write(to: folder.url.appendingPathComponent("binary.zip"))
        func read(_ name: String) -> TranslationImportError? {
            importError { _ = try TranslationImport.read(folder.url.appendingPathComponent(name)) }
        }

        #expect(read("notes.txt") == .notATranslation(file: "notes.txt"))
        #expect(read("broken.json") == .notATranslationFile(file: "broken.json", reason: "it isn't JSON"))
        #expect(read("other.json") == .notATranslationFile(file: "other.json", reason: "no \"info\""))
        #expect(read("wrong.json") == .notATranslationFile(file: "wrong.json", reason: "\"info.id\" has the wrong type"))
        #expect(read("not.zip") == .damaged(file: "not.zip", .notAZip))
        #expect(read("empty") == .noUSFMFiles(file: "empty"))
        #expect(read("plain.zip") == .noUSFMFiles(file: "plain.zip"))
        #expect(read("binary.zip") == .notText(file: "binary.zip", member: "GEN.usfm"))
        guard case .unreadable(let file, _) = read("gone.json") else {
            Issue.record("a missing file is unreadable")
            return
        }
        #expect(file == "gone.json")
    }

    /// The reader's own error, with the member's name and the line.
    @Test func aUSFMFileTheReaderRefusesGivesItsErrorWithFileAndLine() throws {
        let folder = try TemporaryFolder()
        try zip([(name: "usfm/GEN.usfm", text: #"\id GEN\n\c 1\n\q2 Слово.\n\v 1 Слово."#.lines)])
            .write(to: folder.url.appendingPathComponent("marker.zip"))
        try zip([(name: "GEN.usfm", text: #"\id GEN\n\c 1\n\v 1-2 Слово."#.lines)])
            .write(to: folder.url.appendingPathComponent("bridge.zip"))
        try zip([(name: "GEN.usfm", text: #"\id GEN\n\c 1\n\v 301 Слово."#.lines)])
            .write(to: folder.url.appendingPathComponent("high.zip"))

        let marker = importError { _ = try TranslationImport.read(folder.url.appendingPathComponent("marker.zip")) }
        #expect(marker == .usfm(file: "marker.zip", .unknownMarker(#"\q2"#, file: "usfm/GEN.usfm", line: 3)))
        #expect(marker?.sentence == #""marker.zip" can't be imported: "usfm/GEN.usfm", line 3: the marker \q2 isn't one the app reads here"#)
        #expect(importError { _ = try TranslationImport.read(folder.url.appendingPathComponent("bridge.zip")) }
            == .usfm(file: "bridge.zip", .invalidNumber(#"\v 1-2"#, file: "GEN.usfm", line: 3)))
        let high = importError { _ = try TranslationImport.read(folder.url.appendingPathComponent("high.zip")) }
        #expect(high == .usfm(file: "high.zip", .numberOutOfRange(#"\v 301"#, file: "GEN.usfm", line: 3)))
        #expect(high?.sentence == #""high.zip" can't be imported: "GEN.usfm", line 3: \v 301 is above the numbers the app takes (200 chapters, 300 verses)"#)
    }

    // MARK: - The draft's checks

    private func readJSON(_ data: TranslationData) throws -> TranslationImportError? {
        let folder = try TemporaryFolder()
        let file = folder.url.appendingPathComponent("mine.json")
        try data.encoded().write(to: file)
        return importError { _ = try TranslationImport.read(file) }
    }

    @Test func everyBookIsOneOfTheSixtySixOnce() throws {
        let verse: [[String?]] = [[nil, "Слово."]]
        #expect(try readJSON(madeUpTranslation(books: [TranslationData.BookData(code: "XYZ", name: "Нечто", chapters: verse)]))
            == .unknownBook(file: "mine.json", code: "XYZ"))
        #expect(try readJSON(madeUpTranslation(books: [TranslationData.BookData(code: "GEN", name: "А", chapters: verse),
                                                       TranslationData.BookData(code: "GEN", name: "Б", chapters: verse)]))
            == .bookTwice(file: "mine.json", code: "GEN"))
    }

    @Test func chapterAndVerseNumbersStayUnderTheCaps() throws {
        let chapters = Array(repeating: [nil, "Слово."] as [String?], count: 201)
        #expect(try readJSON(madeUpTranslation(books: [TranslationData.BookData(code: "PSA", name: "Песни", chapters: chapters)]))
            == .numberOutOfRange(file: "mine.json", place: "Песни 201"))
        let verses: [String?] = [nil] + Array(repeating: "Слово.", count: 301)
        #expect(try readJSON(madeUpTranslation(books: [TranslationData.BookData(code: "PSA", name: "Песни", chapters: [verses])]))
            == .numberOutOfRange(file: "mine.json", place: "Песни 1:301"))
        let atTheCaps = Array(chapters.dropLast(2)) + [Array(verses.dropLast())]  // 200 chapters, the last with 300 verses
        let error = try readJSON(madeUpTranslation(books: [TranslationData.BookData(code: "PSA", name: "Песни", chapters: atTheCaps)]))
        #expect(error == nil)
    }

    @Test func atLeastOneVerseHasText() throws {
        #expect(try readJSON(madeUpTranslation(books: [TranslationData.BookData(code: "GEN", name: "Начало", chapters: [["Заглавие.", nil, "  "]])]))
            == .noVerses(file: "mine.json"))
        let folder = try TemporaryFolder()
        try folder.write("00-FRT.usfm", madeUpUSFM[2].text)
        #expect(importError { _ = try TranslationImport.read(folder.url) } == .noVerses(file: folder.url.lastPathComponent))
    }

    /// The edition's corrections are read by a `VerseMapper` to each scheme, so a file that would
    /// fail at planning is refused now; a range above the caps is refused before it is expanded.
    @Test func theCorrectionsAreReadThroughAMapperToEachScheme() throws {
        #expect(try readJSON(madeUpTranslation(corrections: [Numbering.Correction(from: "GEN 1:x", to: "GEN 1:2")]))
            == .badCorrection(file: "mine.json", entry: "GEN 1:x"))
        #expect(try readJSON(madeUpTranslation(corrections: [Numbering.Correction(from: "GEN 1:1", to: "ZZZ 1:2")]))
            == .badCorrection(file: "mine.json", entry: "ZZZ 1:2"))
        #expect(try readJSON(madeUpTranslation(corrections: [Numbering.Correction(from: "GEN 1:1-999999999", to: nil)]))
            == .badCorrection(file: "mine.json", entry: "GEN 1:1-999999999"))
    }

    // MARK: - Confirming

    private var draft: TranslationImport.Draft {
        get throws {
            let folder = try TemporaryFolder()
            let file = folder.url.appendingPathComponent("mine.json")
            try madeUpTranslation().encoded().write(to: file)
            return try TranslationImport.read(file)
        }
    }

    private func confirmError(_ change: (inout TranslationInfo) -> Void, used: Set<String> = []) throws -> TranslationImportError? {
        let draft = try draft
        var info = draft.proposed
        change(&info)
        return importError { _ = try TranslationImport.confirm(draft, as: info, usedIDs: used) }
    }

    @Test func aConfirmedDraftGivesItsDataWithTheConfirmedInfo() throws {
        let draft = try draft
        var info = draft.proposed
        info.id = "choices"
        info.numbering.scheme = "eng"
        let data = try TranslationImport.confirm(draft, as: info, usedIDs: ["russyn", "kjv"])
        #expect(data == TranslationData(info: info, books: draft.data.books))
    }

    @Test(arguments: ["", "A", "a b", "..", "a/b", "../x", "propresenter:x", "ид", "a.json"])
    func anIDOfOtherCharactersIsRefused(id: String) throws {
        #expect(try confirmError { $0.id = id } == .badID(id))
    }

    @Test func theIDIsUsedByNoOtherSource() throws {
        #expect(try confirmError({ $0.id = "russyn" }, used: ["russyn", "kjv"]) == .idUsed("russyn"))
    }

    @Test func theNameAbbreviationLanguageAndNumberingRules() throws {
        #expect(try confirmError { $0.name = "  " } == .emptyName)
        #expect(try confirmError { $0.shortName = "" } == .emptyAbbreviation)
        #expect(try confirmError { $0.language = "" } == .emptyLanguage)
        #expect(try confirmError { $0.numbering.scheme = "lxx" } == .unknownScheme("lxx"))
        #expect(try confirmError { $0.numbering.corrections = [Numbering.Correction(from: "GEN 1", to: nil)] }
            == .badCorrection(file: "mine.json", entry: "GEN 1"))
    }

    @Test func aUSFMDraftCantBeAddedUntilItHasAnAbbreviationAndALanguage() throws {
        let folder = try TemporaryFolder()
        for file in madeUpUSFM { try folder.write(file.name, file.text) }
        let draft = try TranslationImport.read(folder.url)
        #expect(importError { _ = try TranslationImport.confirm(draft, as: draft.proposed, usedIDs: []) } == .emptyAbbreviation)
    }

    @Test func theNumberingIsGuessedFromTheLanguage() {
        #expect(TranslationImport.guessedScheme(language: "ru") == "rsc")
        #expect(TranslationImport.guessedScheme(language: "uk") == "rsc")
        #expect(TranslationImport.guessedScheme(language: "en") == "eng")
        #expect(TranslationImport.guessedScheme(language: "") == "eng")
    }

    // MARK: - Sentences

    @Test func theErrorsAreExplained() {
        let sentences: [(TranslationImportError, String)] = [
            (.unreadable(file: "a.json", reason: "no such file"), #"can't read "a.json": no such file"#),
            (.notATranslation(file: "a.txt"), #""a.txt" isn't a translation file (.json), a folder of USFM files or a ZIP of them"#),
            (.notATranslationFile(file: "a.json", reason: "no \"info\""), #""a.json" isn't a translation file: no "info""#),
            (.noUSFMFiles(file: "a.zip"), #""a.zip" holds no USFM files (*.usfm)"#),
            (.damaged(file: "a.zip", .notAZip), #""a.zip" isn't a ZIP file, or is cut short"#),
            (.notText(file: "a.zip", member: "GEN.usfm"), #""a.zip" can't be imported: "GEN.usfm" isn't UTF-8 text"#),
            (.tooLarge(file: "a.json", limitMB: 512), #""a.json" is larger than 512 MB"#),
            (.tooManyFiles(file: "a", limit: 1000), #""a" has more than 1000 files"#),
            (.unknownBook(file: "a.json", code: "XYZ"), #""a.json" has a book the app doesn't know: XYZ"#),
            (.bookTwice(file: "a.json", code: "GEN"), #""a.json" gives the book GEN twice"#),
            (.numberOutOfRange(file: "a.json", place: "Песни 1:301"),
             #""a.json" has a chapter or verse number the app doesn't take: Песни 1:301"#),
            (.badCorrection(file: "a.json", entry: "GEN 1:x"), #""a.json" has a numbering correction the app can't read: GEN 1:x"#),
            (.noVerses(file: "a.json"), #""a.json" holds no verses"#),
            (.idUsed("russyn"), #"the ID "russyn" is already used by another translation"#),
            (.badID(""), "the ID is empty"),
            (.badID("a b"), #"the ID "a b" can only have lowercase letters, digits and "-""#),
            (.emptyName, "the name is empty"),
            (.emptyAbbreviation, "the abbreviation is empty"),
            (.emptyLanguage, "the language is empty"),
            (.unknownScheme("lxx"), #"no numbering "lxx"; the numberings: rsc, eng"#),
        ]
        for (error, sentence) in sentences {
            #expect(error.sentence == sentence)
            #expect(error.sentence(themeFile: "Theme") == sentence)
        }
    }

    @Test func theUSFMReadersErrorsAreExplainedWithFileAndLine() {
        let sentences: [(USFMError, String)] = [
            (.unknownMarker(#"\x"#, file: "g.usfm", line: 4), #""g.usfm", line 4: the marker \x isn't one the app reads here"#),
            (.invalidNumber(#"\v 1-2"#, file: "g.usfm", line: 3), #""g.usfm", line 3: \v 1-2 isn't a chapter or verse number the app reads"#),
            (.numberOutOfRange(#"\c 201"#, file: "g.usfm", line: 3),
             #""g.usfm", line 3: \c 201 is above the numbers the app takes (200 chapters, 300 verses)"#),
            (.missingBookID(file: "g.usfm"), #""g.usfm" doesn't start with \id and its book's code"#),
            (.verseOutsideChapter(file: "g.usfm", line: 2), #""g.usfm", line 2: a verse before any chapter"#),
            (.duplicateVerse(file: "g.usfm", chapter: 1, verse: 2), #""g.usfm": verse 1:2 is given twice"#),
            (.duplicateBook("GEN", file: "b.usfm"), #""b.usfm": the book GEN is in another file too"#),
            (.chapterOutOfOrder(file: "g.usfm", chapter: 3, line: 5), #""g.usfm", line 5: chapter 3 doesn't follow the chapter before"#),
            (.chapterWithoutVerses(file: "g.usfm", chapter: 2), #""g.usfm": chapter 2 has no verses"#),
            (.unclosedNote(file: "g.usfm", line: 3), #""g.usfm", line 3: a note (\f) doesn't end on its line"#),
            (.styleNotOpen(#"\add*"#, file: "g.usfm", line: 3), #""g.usfm", line 3: \add* closes a style that isn't open"#),
            (.unclosedStyle(#"\add"#, file: "g.usfm", line: 3), #""g.usfm", line 3: \add isn't closed"#),
        ]
        for (error, sentence) in sentences {
            #expect(error.sentence == sentence)
        }
    }
}
