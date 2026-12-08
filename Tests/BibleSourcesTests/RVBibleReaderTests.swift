import BibleSources
import Foundation
import SlidesCore
import Testing
import TestSupport

typealias Fixture = RVBibleFixture

/// A temporary folder with an `installed` folder for the made-up Bibles and a `cache` folder; removed at the end.
final class Sandbox {
    let root: URL
    var installed: URL { root.appendingPathComponent("installed") }
    var cache: URL { root.appendingPathComponent("cache") }

    init() {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("BibleSourcesTests-\(UUID().uuidString)")
        try! FileManager.default.createDirectory(at: installed, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: root)
    }

    /// Writes the fixture as `<name>` in `installed`.
    func install(_ fixture: Fixture, as name: String = "made-up.rvbible", in folder: URL? = nil) -> URL {
        let folder = folder ?? installed
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return try! fixture.write(to: folder.appendingPathComponent(name))
    }

    func install(_ data: Data, as name: String) -> URL {
        let url = installed.appendingPathComponent(name)
        try! data.write(to: url)
        return url
    }

    /// Every file and folder under the root, relative to it.
    func listing() -> [String] {
        let enumerator = FileManager.default.enumerator(atPath: root.path)!
        return (enumerator.allObjects as! [String]).sorted()
    }
}

/// Made-up words only.
let genesisLike = Fixture.Book(1, "Книга Первая", [
    Fixture.Chapter(1, texts: ["Слово один и дело.", "Слово два--то есть дело."]),
    Fixture.Chapter(2, texts: ["Слово три."]),
])
let psalmsLike = Fixture.Book(19, "Песни", [
    Fixture.Chapter(3, texts: ["^^Песнь выдуманная.^^ Слово первое.", "Слово второе."]),
    Fixture.Chapter(4, texts: ["^^Песнь вся.^^", "Слово."]),
    Fixture.Chapter(5, texts: ["^^Песнь открытая. Слово первое.", "Слово.", "Конец^^ песни."]),
])
let johnLike = Fixture.Book(43, "От Выдуманного", [Fixture.Chapter(1, texts: ["Слово `тихо' кто--то сказал --тот--кафедра."])])

func madeUp(_ books: [Fixture.Book] = [johnLike, genesisLike, psalmsLike]) -> Fixture {
    Fixture(books: books)
}

func readError(_ body: () async throws -> Void) async -> RVBibleError? {
    do {
        try await body()
        return nil
    } catch {
        return error as? RVBibleError
    }
}

struct RVBibleReaderTests {
    @Test func readsAMadeUpBibleIntoTranslationData() async throws {
        let sandbox = Sandbox()
        let file = sandbox.install(madeUp(), as: "made-up-ru.rvbible")
        let bible = try await RVBibleReader.read(installed: file, cacheFolder: sandbox.cache)
        let data = bible.data
        #expect(data.info == TranslationInfo(id: "propresenter:made-up-ru", name: "Made-up Bible", shortName: "MUB",
                                             language: "ru", numbering: Numbering(scheme: "rsc", corrections: [])))
        // Books by ZBOOK_INDEX, names as written.
        #expect(data.books.map(\.code) == ["GEN", "PSA", "JHN"])
        #expect(data.books.map(\.name) == ["Книга Первая", "Песни", "От Выдуманного"])
        #expect(data.books[0].chapters == [[nil, "Слово один и дело.", "Слово два--то есть дело."], [nil, "Слово три."]])
        // The made-up Psalms start at chapter 3.
        #expect(bible.notes == ["Песни 1 is missing", "Песни 2 is missing"])
    }

    @Test func theColumnsAreReadByNameInEitherOrder() async throws {
        let sandbox = Sandbox()
        var second = madeUp()
        second.columnOrder = .second
        let first = try await RVBibleReader.read(installed: sandbox.install(madeUp(), as: "a.rvbible"), cacheFolder: sandbox.cache)
        let other = try await RVBibleReader.read(installed: sandbox.install(second, as: "b.rvbible"), cacheFolder: sandbox.cache)
        #expect(first.data.books == other.data.books)
        #expect(first.data.info.name == other.data.info.name)
    }

    @Test func chaptersWithTheSameNumberAreOneChapter() async throws {
        let sandbox = Sandbox()
        let romansLike = Fixture.Book(45, "К Выдуманным", [
            Fixture.Chapter(14, [(1, "Один."), (2, "Два.")]),
            Fixture.Chapter(14, [(3, "Три.")]),
        ])
        let bible = try await RVBibleReader.read(installed: sandbox.install(madeUp([romansLike])), cacheFolder: sandbox.cache)
        let chapters = bible.data.books[0].chapters
        #expect(chapters.count == 14)
        #expect(chapters[13] == [nil, "Один.", "Два.", "Три."])
        // The chapters the file lacks are empty, and named in the notes.
        #expect(chapters[0] == [nil])
        #expect(bible.notes.contains("К Выдуманным 1 is missing"))
    }

    @Test func chapterZeroIsSkippedAndNamed() async throws {
        let sandbox = Sandbox()
        let micahLike = Fixture.Book(33, "Выдуманный", [Fixture.Chapter(0, [(0, "\n")]), Fixture.Chapter(1, texts: ["Слово."])])
        let bible = try await RVBibleReader.read(installed: sandbox.install(madeUp([micahLike])), cacheFolder: sandbox.cache)
        #expect(bible.data.books[0].chapters == [[nil, "Слово."]])
        #expect(bible.notes == ["Выдуманный 0 is left out: a chapter numbered 0"])
    }

    /// A gap is null; a number given twice is a gap too, and named: the reader can't tell which row is right.
    @Test func gapsAndVersesGivenTwice() async throws {
        let sandbox = Sandbox()
        let book = Fixture.Book(1, "Книга", [Fixture.Chapter(2, [(1, "Один."), (3, "Три."), (4, "Четыре а."), (4, "Четыре б."), (5, "Пять.")])])
        let bible = try await RVBibleReader.read(installed: sandbox.install(madeUp([book])), cacheFolder: sandbox.cache)
        #expect(bible.data.books[0].chapters[1] == [nil, "Один.", nil, "Три.", nil, "Пять."])
        #expect(bible.notes == [
            "Книга 1 is missing",
            "Книга 2:2 is missing",
            "Книга 2:4 is given twice, so it is left out",
        ])
        #expect(bible.data.verseCounts(in: Book(code: "GEN")!) == [0, 5])
    }

    @Test func numbersAboveTheCapsAreRefused() async throws {
        let sandbox = Sandbox()
        let bigChapter = Fixture.Book(19, "Песни", [Fixture.Chapter(201, texts: ["Слово."])])
        let bigVerse = Fixture.Book(19, "Песни", [Fixture.Chapter(1, [(9999, "Слово.")])])
        let atTheCaps = Fixture.Book(19, "Песни", [Fixture.Chapter(200, [(300, "Слово.")])])
        #expect(await readError {
            _ = try await RVBibleReader.read(installed: sandbox.install(madeUp([bigChapter]), as: "a.rvbible"), cacheFolder: sandbox.cache)
        } == .numberOutOfRange(name: "Made-up Bible", place: "Песни 201"))
        #expect(await readError {
            _ = try await RVBibleReader.read(installed: sandbox.install(madeUp([bigVerse]), as: "b.rvbible"), cacheFolder: sandbox.cache)
        } == .numberOutOfRange(name: "Made-up Bible", place: "Песни 1:9999"))
        let read = try await RVBibleReader.read(installed: sandbox.install(madeUp([atTheCaps]), as: "c.rvbible"), cacheFolder: sandbox.cache)
        #expect(read.data.books[0].chapters[199].count == 301)
    }

    /// A Psalm's verse 1 that starts with a closed `^^…^^` block and more text: the block is verse 0.
    /// A whole-verse title stays verse 1; unpaired marks are removed by the cleaner.
    @Test func aPsalmsMarkedTitleBecomesVerseZero() async throws {
        let sandbox = Sandbox()
        let bible = try await RVBibleReader.read(installed: sandbox.install(madeUp([psalmsLike, genesisTitled])), cacheFolder: sandbox.cache)
        let psalms = bible.data.books.first { $0.code == "PSA" }!.chapters
        #expect(psalms[2] == ["Песнь выдуманная.", "Слово первое.", "Слово второе."])
        #expect(psalms[3] == [nil, "Песнь вся.", "Слово."])
        #expect(psalms[4] == [nil, "Песнь открытая. Слово первое.", "Слово.", "Конец песни."])
        // Only a Psalm's title moves.
        #expect(bible.data.books.first { $0.code == "GEN" }!.chapters[0] == [nil, "Не песнь. Слово."])
    }

    @Test func theTextIsCleanedWithTheFilesSet() async throws {
        let sandbox = Sandbox()
        var rst = madeUp([johnLike])
        rst.metadata = ("Made-up RST", "RST")
        let base = madeUp([johnLike])
        let cleaned = try await RVBibleReader.read(installed: sandbox.install(rst, as: "rst.rvbible"), cacheFolder: sandbox.cache)
        let kept = try await RVBibleReader.read(installed: sandbox.install(base, as: "base.rvbible"), cacheFolder: sandbox.cache)
        #expect(cleaned.data.books[0].chapters[0][1] == "Слово “тихо” кто-то сказал — тот — кафедра.")
        #expect(kept.data.books[0].chapters[0][1] == "Слово `тихо' кто--то сказал --тот--кафедра.")
    }

    @Test func theNameComesFromTheMetadataElseTheDatabaseElseTheFile() async throws {
        let sandbox = Sandbox()
        var noMetadata = madeUp([johnLike])
        noMetadata.metadata = nil
        noMetadata.bibleName = "Database Name"
        noMetadata.abbreviation = "DBN"
        var nothing = noMetadata
        nothing.bibleName = nil
        nothing.abbreviation = nil
        let fromDatabase = try await RVBibleReader.metadata(installed: sandbox.install(noMetadata, as: "a.rvbible"), cacheFolder: sandbox.cache)
        let fromFile = try await RVBibleReader.metadata(installed: sandbox.install(nothing, as: "b-ru.rvbible"), cacheFolder: sandbox.cache)
        #expect(fromDatabase.name == "Database Name")
        #expect(fromDatabase.shortName == "DBN")
        #expect(fromFile.name == "b-ru")
        #expect(fromFile.shortName == "b-ru")
    }

    @Test func theLanguageGivesTheCodeAndTheGuessedNumbering() async throws {
        let sandbox = Sandbox()
        let cases: [(String, String, String)] = [
            ("Russian", "ru", "rsc"), ("Ukrainian", "uk", "rsc"), ("English", "en", "eng"), ("German", "German", "eng"),
        ]
        for (index, (language, code, scheme)) in cases.enumerated() {
            var fixture = madeUp([johnLike])
            fixture.language = language
            let file = sandbox.install(fixture, as: "\(index).rvbible")
            let metadata = try await RVBibleReader.metadata(installed: file, cacheFolder: sandbox.cache)
            #expect(metadata == RVBibleMetadata(id: "propresenter:\(index)", name: "Made-up Bible", shortName: "MUB",
                                                language: code, scheme: scheme))
            let read = try await RVBibleReader.read(installed: file, cacheFolder: sandbox.cache)
            #expect(read.data.info.language == code)
            #expect(read.data.info.numbering == Numbering(scheme: scheme, corrections: []))
        }
    }

    /// Listing reads no verses: a Bible whose verses can't be taken still lists.
    @Test func metadataReadsNoVerses() async throws {
        let sandbox = Sandbox()
        let file = sandbox.install(madeUp([Fixture.Book(19, "Песни", [Fixture.Chapter(1, [(9999, "Слово.")])])]))
        let metadata = try await RVBibleReader.metadata(installed: file, cacheFolder: sandbox.cache)
        #expect(metadata.name == "Made-up Bible")
    }

    // MARK: - Through a copy

    /// The original is only read: its bytes and date stay; the copy's folder is gone afterwards, also after a failure.
    @Test func theOriginalIsUntouchedAndTheCopyRemoved() async throws {
        let sandbox = Sandbox()
        let file = sandbox.install(madeUp())
        let broken = sandbox.install(Data("not a zip".utf8), as: "broken.rvbible")
        let date = Date(timeIntervalSince1970: 1_000_000_000)
        for url in [file, broken] { try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: url.path) }
        let bytes = try Data(contentsOf: file)

        _ = try await RVBibleReader.metadata(installed: file, cacheFolder: sandbox.cache)
        _ = try await RVBibleReader.read(installed: file, cacheFolder: sandbox.cache)
        _ = await readError { _ = try await RVBibleReader.read(installed: broken, cacheFolder: sandbox.cache) }

        #expect(try Data(contentsOf: file) == bytes)
        for url in [file, broken] {
            #expect(try FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate] as? Date == date)
        }
        #expect(sandbox.listing() == ["cache", "cache/bibles", "installed", "installed/broken.rvbible", "installed/made-up.rvbible"])
    }

    /// A member's name never reaches the file system: `../` and a leading `/` write nothing outside the copy's folder.
    @Test func hostileMemberNamesWriteNothingOutsideTheCopy() async throws {
        let sandbox = Sandbox()
        for (index, name) in ["../../../escape.sqlite3", "/tmp/escape-\(UUID().uuidString).sqlite3", "a/../../b.sqlite3"].enumerated() {
            var fixture = madeUp([johnLike])
            fixture.databaseName = name
            let bible = try await RVBibleReader.read(installed: sandbox.install(fixture, as: "\(index).rvbible"), cacheFolder: sandbox.cache)
            #expect(bible.data.books.count == 1)
            if name.hasPrefix("/") { #expect(!FileManager.default.fileExists(atPath: name)) }
        }
        #expect(sandbox.listing() == ["cache", "cache/bibles", "installed", "installed/0.rvbible", "installed/1.rvbible", "installed/2.rvbible"])
    }

    @Test func aCacheInsideProPresentersFoldersIsRefusedBeforeAnythingIsMade() async throws {
        let sandbox = Sandbox()
        let file = sandbox.install(madeUp())
        let cache = URL(fileURLWithPath: "/Library/Application Support/RenewedVision/BibleSlidesTest-\(UUID().uuidString)")
        let error = await readError { _ = try await RVBibleReader.read(installed: file, cacheFolder: cache) }
        guard case .refused(let sentence) = error else {
            Issue.record("expected a refusal, got \(String(describing: error))")
            return
        }
        #expect(sentence.contains("nothing is ever written into ProPresenter's folders"))
        #expect(!FileManager.default.fileExists(atPath: cache.path))
    }
}

/// A book that isn't Psalms, with a marked block at the start of verse 1.
private let genesisTitled = Fixture.Book(1, "Книга", [Fixture.Chapter(1, texts: ["^^Не песнь.^^ Слово."])])
