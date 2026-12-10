import BibleSources
import Foundation
import SlidesCore
import Testing
import TestSupport

/// A catalog over made-up folders: the user's and the shared one, a cache and a store, all in a sandbox.
private struct CatalogSandbox {
    let sandbox = Sandbox()
    var user: URL { sandbox.root.appendingPathComponent("user/RVBibles/v2") }
    var shared: URL { sandbox.root.appendingPathComponent("shared/RVBibles/v2") }
    var store: TranslationStore { try! TranslationStore(folder: sandbox.root.appendingPathComponent("Translations"), home: sandbox.root) }

    func catalog() -> TranslationCatalog {
        TranslationCatalog(proPresenterFolders: [user, shared], cacheFolder: sandbox.cache, store: store)
    }

    func install(_ fixture: Fixture, as name: String, inShared: Bool = false) {
        _ = sandbox.install(fixture, as: name, in: inShared ? shared : user)
    }
}

private func named(_ name: String, abbreviation: String = "MUB", language: String = "Russian",
                   books: [Fixture.Book] = [johnLike]) -> Fixture {
    var fixture = Fixture(books: books)
    fixture.metadata = (name, abbreviation)
    fixture.language = language
    return fixture
}

extension TranslationCatalog {
    /// `load`, for a source the catalog loads whole (bundled, installed, imported): its data.
    func loadData(_ id: String) async throws -> TranslationData {
        try #require(try await load(id) as? TranslationData)
    }
}

struct TranslationCatalogTests {
    @Test func theBundledComeFirstThenProPresentersEachByName() async throws {
        let place = CatalogSandbox()
        place.install(named("Zeta Made-up", language: "English"), as: "zeta-en.rvbible")
        place.install(named("Alpha Made-up"), as: "alpha-ru.rvbible", inShared: true)
        try Data("not a Bible".utf8).write(to: place.user.appendingPathComponent("notes.txt"))

        let entries = await place.catalog().entries()
        #expect(entries.map(\.id) == ["kjv", "russyn", "propresenter:alpha-ru", "propresenter:zeta-en"])
        #expect(entries.map(\.group) == [.bundled, .bundled, .proPresenter, .proPresenter])
        #expect(entries.map(\.schemeCanChange) == [false, false, true, true])
        let zeta = entries[3]
        #expect(zeta.name == "Zeta Made-up")
        #expect(zeta.shortName == "MUB")
        #expect(zeta.language == "en")
        #expect(zeta.scheme == "eng")
        #expect(zeta.state == .available)
        #expect(zeta.notes.isEmpty)
        #expect(entries[2].scheme == "rsc")
        #expect(entries[1].name == "Синодальный перевод")
    }

    /// A file name in both folders is listed once, from the user's folder.
    @Test func aNameInBothFoldersIsListedOnceFromTheUsers() async throws {
        let place = CatalogSandbox()
        place.install(named("The User's"), as: "same.rvbible")
        place.install(named("The Shared"), as: "same.rvbible", inShared: true)
        let installed = await place.catalog().entries().filter { $0.group == .proPresenter }
        #expect(installed.map(\.name) == ["The User's"])
    }

    @Test func aMissingFolderListsNothing() async {
        let place = CatalogSandbox()
        let entries = await place.catalog().entries()
        #expect(entries.map(\.group) == [.bundled, .bundled])
    }

    @Test func aFileThatCantBeListedIsUnavailableWithItsSentence() async throws {
        let place = CatalogSandbox()
        try FileManager.default.createDirectory(at: place.user, withIntermediateDirectories: true)
        try Data("broken".utf8).write(to: place.user.appendingPathComponent("broken.rvbible"))
        let entry = await place.catalog().entries().first { $0.id == "propresenter:broken" }
        #expect(entry?.state == .unavailable("\"broken.rvbible\" isn't a ProPresenter Bible file"))
        #expect(entry?.name == "broken")
    }

    /// A file in the newer layout is listed by the Bible's name, not its file name; without a name
    /// in it, by the file name.
    @Test func aBibleInTheNewerFormatIsNamedByItsName() async throws {
        let place = CatalogSandbox()
        try FileManager.default.createDirectory(at: place.user, withIntermediateDirectories: true)
        func newer(_ metadata: String) -> Data {
            ZipWriter([
                ZipWriter.Member("metadata.xml", Data(metadata.utf8)),
                ZipWriter.Member("release/USX_1/GEN.usx", Data("<usx/>".utf8)),
            ]).data()
        }
        try newer("<DBLMetadata><identification><name>Made-up Newer</name></identification></DBLMetadata>")
            .write(to: place.user.appendingPathComponent("newer.rvbible"))
        try newer("<DBLMetadata/>").write(to: place.user.appendingPathComponent("nameless.rvbible"))
        let entries = await place.catalog().entries()
        #expect(entries.first { $0.id == "propresenter:newer" }?.name == "Made-up Newer")
        #expect(entries.first { $0.id == "propresenter:nameless" }?.name == "nameless")
    }

    @Test func loadingAnInstalledBibleKeepsItsNotes() async throws {
        let place = CatalogSandbox()
        place.install(named("Made-up", books: [genesisLike, psalmsLike]), as: "made-up.rvbible")
        let catalog = place.catalog()
        let data = try await catalog.loadData("propresenter:made-up")
        #expect(data.info.id == "propresenter:made-up")
        #expect(data.info.numbering == Numbering(scheme: "rsc", corrections: []))
        #expect(data.books.map(\.code) == ["GEN", "PSA"])
        let entry = await catalog.entries().first { $0.id == "propresenter:made-up" }
        #expect(entry?.notes == ["Песни 1 is missing", "Песни 2 is missing"])
    }

    @Test func loadingABundledTranslation() async throws {
        let data = try await CatalogSandbox().catalog().loadData("kjv")
        #expect(data.info.id == "kjv")
        #expect(data.books.count == 66)
    }

    @Test func anUnknownIDIsAnError() async {
        let catalog = CatalogSandbox().catalog()
        await #expect(throws: TranslationCatalogError.unknownID("propresenter:none")) { try await catalog.load("propresenter:none") }
        #expect(TranslationCatalogError.unknownID("propresenter:none").sentence(themeFile: "") == "no translation \"propresenter:none\"")
    }

    /// A Bible listed as available can still fail to load; from then on it is unavailable with the same sentence.
    @Test func aLoadThatFailsMarksTheEntryUnavailable() async throws {
        let place = CatalogSandbox()
        place.install(named("Too Big", books: [Fixture.Book(19, "Песни", [Fixture.Chapter(1, [(9999, "Слово.")])])]), as: "big.rvbible")
        let catalog = place.catalog()
        #expect(await catalog.entries().first { $0.id == "propresenter:big" }?.state == .available)
        let sentence = "\"Too Big\" has a chapter or verse number the app doesn't take: Песни 1:9999"
        await #expect(throws: RVBibleError.numberOutOfRange(name: "Too Big", place: "Песни 1:9999")) {
            try await catalog.load("propresenter:big")
        }
        #expect(await catalog.entries().first { $0.id == "propresenter:big" }?.state == .unavailable(sentence))
    }

    @Test func theNumberingCanBeChangedForAnInstalledBibleAndIsKept() async throws {
        let place = CatalogSandbox()
        place.install(named("Made-up"), as: "made-up.rvbible")
        let catalog = place.catalog()
        try await catalog.setScheme("eng", for: "propresenter:made-up")
        #expect(await catalog.entries().first { $0.id == "propresenter:made-up" }?.scheme == "eng")
        #expect(try await catalog.load("propresenter:made-up").translation.numbering.scheme == "eng")
        // Kept in the store: a new catalog has it.
        #expect(await place.catalog().entries().first { $0.id == "propresenter:made-up" }?.scheme == "eng")
        #expect(place.store.scheme(for: "propresenter:made-up") == "eng")
    }

    @Test func theNumberingOfABundledTranslationCantBeChanged() async {
        let catalog = CatalogSandbox().catalog()
        await #expect(throws: TranslationCatalogError.schemeFixed("Синодальный перевод")) {
            try await catalog.setScheme("eng", for: "russyn")
        }
        await #expect(throws: TranslationCatalogError.unknownScheme("lxx")) {
            try await catalog.setScheme("lxx", for: "propresenter:made-up")
        }
        #expect(TranslationCatalogError.schemeFixed("Синодальный перевод").sentence(themeFile: "")
            == "the numbering of \"Синодальный перевод\" is fixed: it comes with the app")
        #expect(TranslationCatalogError.unknownScheme("lxx").sentence(themeFile: "") == "no numbering \"lxx\"; the numberings: rsc, eng")
    }

    /// Listing and loading only read the made-up folders: their files, bytes and dates stay.
    @Test func theOriginalsAreUnchanged() async throws {
        let place = CatalogSandbox()
        place.install(named("One"), as: "one.rvbible")
        place.install(named("Two"), as: "two.rvbible", inShared: true)
        place.install(named("One shared"), as: "one.rvbible", inShared: true)
        let files = [place.user.appendingPathComponent("one.rvbible"), place.shared.appendingPathComponent("two.rvbible"),
                     place.shared.appendingPathComponent("one.rvbible")]
        let date = Date(timeIntervalSince1970: 1_100_000_000)
        for file in files { try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: file.path) }
        let bytes = try files.map { try Data(contentsOf: $0) }

        let catalog = place.catalog()
        _ = await catalog.entries()
        _ = try await catalog.load("propresenter:one")
        _ = try await catalog.load("propresenter:two")

        #expect(try files.map { try Data(contentsOf: $0) } == bytes)
        for file in files {
            #expect(try FileManager.default.attributesOfItem(atPath: file.path)[.modificationDate] as? Date == date)
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: place.user.path) == ["one.rvbible"])
        #expect(try FileManager.default.contentsOfDirectory(atPath: place.shared.path).sorted() == ["one.rvbible", "two.rvbible"])
        #expect(try FileManager.default.contentsOfDirectory(atPath: place.sandbox.cache.appendingPathComponent("bibles").path) == [])
    }

    @Test func leftoverCopiesAreRemovedWhenTheCatalogStarts() throws {
        let place = CatalogSandbox()
        let leftover = place.sandbox.cache.appendingPathComponent("bibles/\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: leftover, withIntermediateDirectories: true)
        try Data("left by a crash".utf8).write(to: leftover.appendingPathComponent("bible.sqlite3"))
        let other = place.sandbox.cache.appendingPathComponent("other.txt")
        try Data("not a copy".utf8).write(to: other)

        _ = place.catalog()
        #expect(try FileManager.default.contentsOfDirectory(atPath: place.sandbox.cache.appendingPathComponent("bibles").path) == [])
        #expect(FileManager.default.fileExists(atPath: other.path))
    }
}
