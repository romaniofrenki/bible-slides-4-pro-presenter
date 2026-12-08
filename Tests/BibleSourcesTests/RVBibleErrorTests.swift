import BibleSources
import Foundation
import SlidesCore
import Testing
import TestSupport

/// Every cause in the design's table of files that can't be read, with its sentence.
struct RVBibleErrorTests {
    private func listingError(_ fixture: Fixture) async -> RVBibleError? {
        await listingError(fixture.data())
    }

    private func listingError(_ data: Data, as name: String = "made-up.rvbible") async -> RVBibleError? {
        let sandbox = Sandbox()
        let file = sandbox.install(data, as: name)
        let listed = await readError { _ = try await RVBibleReader.metadata(installed: file, cacheFolder: sandbox.cache) }
        let read = await readError { _ = try await RVBibleReader.read(installed: file, cacheFolder: sandbox.cache) }
        #expect(listed == read, "listing and loading give the same error")
        return listed
    }

    private func loadingError(_ fixture: Fixture) async -> RVBibleError? {
        let sandbox = Sandbox()
        let file = sandbox.install(fixture)
        return await readError { _ = try await RVBibleReader.read(installed: file, cacheFolder: sandbox.cache) }
    }

    @Test func notAZipOrCutShort() async {
        let whole = madeUp().data()
        #expect(await listingError(Data("plain text".utf8), as: "x.rvbible") == .notABibleFile(file: "x.rvbible"))
        #expect(await listingError(whole.prefix(whole.count - 30)) == .notABibleFile(file: "made-up.rvbible"))
        #expect(RVBibleError.notABibleFile(file: "x.rvbible").sentence == "\"x.rvbible\" isn't a ProPresenter Bible file")
    }

    @Test func aZipWithoutADatabaseIsNotABibleFile() async {
        let zip = ZipWriter([ZipWriter.Member("readme.txt", Data("made up".utf8))]).data()
        #expect(await listingError(zip) == .notABibleFile(file: "made-up.rvbible"))
    }

    @Test func theNewerLayout() async {
        let metadata = "<?xml version=\"1.0\"?><DBLMetadata><identification><name>New Made-up Translation</name></identification></DBLMetadata>"
        let zip = ZipWriter([
            ZipWriter.Member("metadata.xml", Data(metadata.utf8)),
            ZipWriter.Member("release/USX_1/GEN.usx", Data("<usx/>".utf8)),
        ]).data()
        #expect(await listingError(zip) == .newerFormat(name: "New Made-up Translation"))
        #expect(RVBibleError.newerFormat(name: "New Made-up Translation").sentence
            == "\"New Made-up Translation\" is in ProPresenter's newer Bible format, which the app doesn't read yet")
    }

    @Test func anEncryptedMemberOrADatabaseSQLiteCantOpen() async {
        var encrypted = madeUp()
        encrypted.changeDatabaseMember = { $0.flags = 0x01 }
        #expect(await listingError(encrypted) == .encryptedOrDamaged(name: "Made-up Bible"))
        var garbage = madeUp()
        garbage.changeDatabaseMember = { $0.contents = Data(repeating: 0x5A, count: 4096) }
        #expect(await listingError(garbage) == .encryptedOrDamaged(name: "Made-up Bible"))
        #expect(RVBibleError.encryptedOrDamaged(name: "Made-up Bible").sentence
            == "\"Made-up Bible\" can't be read: its file is encrypted or damaged")
    }

    @Test func aDamagedArchiveOrOneTheAppDoesntRead() async {
        let damaged = "\"made-up.rvbible\" is damaged, or a kind of ZIP file the app doesn't read"
        var method = madeUp()
        method.changeDatabaseMember = { $0.method = 12 }
        var checksum = madeUp()
        checksum.changeDatabaseMember = { $0.crc = 1 }
        var size = madeUp()
        size.changeDatabaseMember = { $0.declaredSize = 10 }
        var outside = madeUp()
        outside.changeDatabaseMember = { $0.localOffset = 9_999_999 }
        var tooLarge = madeUp()
        tooLarge.changeDatabaseMember = { $0.declaredSize = 300 << 20 }
        var zip64 = ZipWriter([ZipWriter.Member("a.sqlite3", Data("x".utf8))])
        zip64.zip64Locator = true
        let tooMany = ZipWriter((0...1000).map { ZipWriter.Member("m\($0)", Data(), deflate: false) })

        let causes: [(Data, ZipArchive.Error)] = [
            (method.data(), .unsupportedMethod(member: "Made-up Bible.sqlite3", method: 12)),
            (checksum.data(), .wrongChecksum(member: "Made-up Bible.sqlite3")),
            (size.data(), .wrongSize(member: "Made-up Bible.sqlite3")),
            (outside.data(), .outsideTheFile),
            (tooLarge.data(), .tooLarge(member: "Made-up Bible.sqlite3")),
            (zip64.data(), .zip64),
            (tooMany.data(), .tooManyMembers(1001)),
        ]
        for (data, cause) in causes {
            let error = await listingError(data)
            #expect(error == .damaged(file: "made-up.rvbible", cause))
            #expect(error?.sentence.hasPrefix(damaged + ": ") == true)
        }
    }

    @Test func aDatabaseTheAppDoesntKnow() async {
        var two = madeUp()
        two.extraMembers = [ZipWriter.Member("second.sqlite3", Data("x".utf8))]
        #expect(await listingError(two) == .unknownDatabase(name: "Made-up Bible", reason: "more than one .sqlite3 member"))

        var noColumn = madeUp()
        noColumn.extraSQL = ["ALTER TABLE ZVERSE DROP COLUMN ZVERSE_CONTENT"]
        #expect(await listingError(noColumn) == .unknownDatabase(name: "Made-up Bible", reason: "no column ZVERSE_CONTENT"))

        var noTable = madeUp()
        noTable.extraSQL = ["DROP TABLE ZCHAPTER"]
        #expect(await listingError(noTable) == .unknownDatabase(name: "Made-up Bible", reason: "no table ZCHAPTER"))

        var view = madeUp()
        view.extraSQL = ["ALTER TABLE ZBOOK RENAME TO ZBOOK_REAL", "CREATE VIEW ZBOOK AS SELECT * FROM ZBOOK_REAL"]
        #expect(await listingError(view) == .unknownDatabase(name: "Made-up Bible", reason: "ZBOOK is a view, not a table"))

        #expect(RVBibleError.unknownDatabase(name: "Made-up Bible", reason: "no column ZVERSE_CONTENT").sentence
            == "\"Made-up Bible\" has a database the app doesn't know: no column ZVERSE_CONTENT")
    }

    @Test func aBookOrderTheAppDoesntKnow() async {
        let outside = madeUp([Fixture.Book(67, "Лишняя", [Fixture.Chapter(1, texts: ["Слово."])])])
        let zero = madeUp([Fixture.Book(0, "Нулевая", [Fixture.Chapter(1, texts: ["Слово."])])])
        let twice = madeUp([genesisLike, Fixture.Book(1, "Снова", [Fixture.Chapter(1, texts: ["Слово."])])])
        for fixture in [outside, zero, twice] {
            #expect(await loadingError(fixture) == .unknownBookOrder(name: "Made-up Bible"))
        }
        #expect(RVBibleError.unknownBookOrder(name: "Made-up Bible").sentence
            == "\"Made-up Bible\" orders its books in a way the app doesn't know")
    }

    @Test func aNumberTheAppDoesntTake() {
        #expect(RVBibleError.numberOutOfRange(name: "Made-up Bible", place: "Песни 1:9999").sentence
            == "\"Made-up Bible\" has a chapter or verse number the app doesn't take: Песни 1:9999")
    }

    @Test func noVerses() async {
        #expect(await loadingError(madeUp([])) == .noVerses(name: "Made-up Bible"))
        #expect(await loadingError(madeUp([Fixture.Book(1, "Пустая", [Fixture.Chapter(1, [])])])) == .noVerses(name: "Made-up Bible"))
        #expect(RVBibleError.noVerses(name: "Made-up Bible").sentence == "\"Made-up Bible\" holds no verses")
    }

    @Test func aFileThatCantBeCopiedIsASystemErrorWithItsName() async {
        let sandbox = Sandbox()
        let missing = sandbox.installed.appendingPathComponent("gone.rvbible")
        let error = await readError { _ = try await RVBibleReader.read(installed: missing, cacheFolder: sandbox.cache) }
        guard case .copyFailed(let file, _) = error else {
            Issue.record("expected a copy error, got \(String(describing: error))")
            return
        }
        #expect(file == "gone.rvbible")
        #expect(error?.sentence.hasPrefix("can't copy \"gone.rvbible\": ") == true)
    }

    @Test func theErrorsAreExplained() {
        let error: any Error = RVBibleError.noVerses(name: "Made-up Bible")
        #expect(Explanation.sentence(of: error, themeFile: "Theme") == "\"Made-up Bible\" holds no verses")
    }
}
