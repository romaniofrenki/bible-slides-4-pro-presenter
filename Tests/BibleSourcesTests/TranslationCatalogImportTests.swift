import BibleSources
import Foundation
import SlidesCore
import Testing
import TestSupport

/// The catalog's imported group (SRC-5): a file you supply read into a draft, added under the ID
/// you confirm, listed, loaded, renumbered and removed. Everything in a sandbox, made-up words only.
struct TranslationCatalogImportTests {
    private let sandbox = Sandbox()
    private var translations: URL { sandbox.root.appendingPathComponent("Translations") }
    private var store: TranslationStore { try! TranslationStore(folder: translations, home: sandbox.root) }

    private func catalog() -> TranslationCatalog {
        TranslationCatalog(proPresenterFolders: [sandbox.installed], cacheFolder: sandbox.cache, store: store)
    }

    /// A made-up translation file named `<name>.json` in the sandbox.
    private func supplied(_ data: TranslationData, as name: String = "mine.json") throws -> URL {
        let file = sandbox.root.appendingPathComponent(name)
        try data.encoded().write(to: file)
        return file
    }

    private func info(_ draft: TranslationImport.Draft, id: String, name: String) -> TranslationInfo {
        var info = draft.proposed
        info.id = id
        info.name = name
        return info
    }

    @Test func anAddedTranslationIsListedInTheImportedGroupAfterTheOthersByName() async throws {
        var installed = Fixture(books: [johnLike])
        installed.metadata = ("Installed Made-up", "IMU")
        _ = sandbox.install(installed, as: "installed.rvbible")
        let catalog = catalog()
        let draft = try await catalog.draft(for: try supplied(madeUpTranslation()))
        #expect(draft.counts == TranslationImport.Counts(books: 2, chapters: 3, verses: 5))

        let zeta = try await catalog.add(draft, as: info(draft, id: "zeta", name: "Zeta"))
        _ = try await catalog.add(draft, as: info(draft, id: "alpha", name: "Alpha"))

        let entries = await catalog.entries()
        #expect(entries.last == zeta)
        #expect([zeta.id, zeta.name, zeta.shortName, zeta.language, zeta.scheme] == ["zeta", "Zeta", "ВП", "ru", "rsc"])
        #expect(zeta.group == .imported)
        #expect(zeta.schemeCanChange)
        #expect(zeta.state == .available)
        #expect(zeta.notes.isEmpty)
        #expect(entries.map(\.id) == ["kjv", "russyn", "propresenter:installed", "alpha", "zeta"])
        #expect(entries.map(\.group) == [.bundled, .bundled, .proPresenter, .imported, .imported])
        #expect(FileManager.default.fileExists(atPath: translations.appendingPathComponent("imported/zeta.json").path))
        // Kept in the store: a new catalog lists it.
        #expect(await self.catalog().entries().map(\.id).suffix(2) == ["alpha", "zeta"])
    }

    @Test func anIDAlreadyUsedIsRefused() async throws {
        let catalog = catalog()
        let draft = try await catalog.draft(for: try supplied(madeUpTranslation()))
        _ = try await catalog.add(draft, as: draft.proposed)

        await #expect(throws: TranslationImportError.idUsed("made-up")) { try await catalog.add(draft, as: draft.proposed) }
        await #expect(throws: TranslationImportError.idUsed("russyn")) {
            try await catalog.add(draft, as: info(draft, id: "russyn", name: "Другой"))
        }
        await #expect(throws: TranslationImportError.badID("propresenter:installed")) {
            try await catalog.add(draft, as: info(draft, id: "propresenter:installed", name: "Другой"))
        }
    }

    @Test func aDraftThatBreaksARuleIsntAdded() async throws {
        let catalog = catalog()
        let draft = try await catalog.draft(for: try supplied(madeUpTranslation()))
        var info = draft.proposed
        info.shortName = " "
        await #expect(throws: TranslationImportError.emptyAbbreviation) { try await catalog.add(draft, as: info) }
        #expect(!FileManager.default.fileExists(atPath: translations.path))
    }

    @Test func anImportedTranslationLoadsWithItsNumberingAndCanBeRenumbered() async throws {
        let catalog = catalog()
        let original = try supplied(madeUpTranslation())
        let draft = try await catalog.draft(for: original)
        _ = try await catalog.add(draft, as: draft.proposed)
        try FileManager.default.removeItem(at: original)

        #expect(try await catalog.load("made-up") == madeUpTranslation())

        try await catalog.setScheme("eng", for: "made-up")

        #expect(try await catalog.load("made-up").info.numbering.scheme == "eng")
        #expect(await catalog.entries().last?.scheme == "eng")
        let file = translations.appendingPathComponent("imported/made-up.json")
        #expect(try TranslationData(decoding: Data(contentsOf: file)).info.numbering.scheme == "eng", "the file is written again")
        #expect(store.scheme(for: "made-up") == nil, "an imported numbering lives in its own file")
    }

    @Test func anImportedFileThatCantBeReadIsUnavailableWithItsSentence() async throws {
        let imported = translations.appendingPathComponent("imported")
        try FileManager.default.createDirectory(at: imported, withIntermediateDirectories: true)
        try Data(#"{"books": []}"#.utf8).write(to: imported.appendingPathComponent("broken.json"))
        let catalog = catalog()

        let entry = await catalog.entries().last
        #expect(entry?.id == "broken")
        #expect(entry?.name == "broken")
        #expect(entry?.group == .imported)
        #expect(entry?.state == .unavailable(#""broken.json" isn't a translation file: no "info""#))
        await #expect(throws: TranslationImportError.self) { try await catalog.load("broken") }
        // The app deletes it only when you remove it.
        #expect(FileManager.default.fileExists(atPath: imported.appendingPathComponent("broken.json").path))
        try await catalog.remove("broken")
        #expect(!FileManager.default.fileExists(atPath: imported.appendingPathComponent("broken.json").path))
    }

    @Test func removingDeletesTheFileAndOnlyAnImportedOneCanBeRemoved() async throws {
        let catalog = catalog()
        let draft = try await catalog.draft(for: try supplied(madeUpTranslation()))
        _ = try await catalog.add(draft, as: draft.proposed)

        try await catalog.remove("made-up")

        #expect(!(await catalog.entries()).contains { $0.id == "made-up" })
        #expect(try FileManager.default.contentsOfDirectory(atPath: translations.appendingPathComponent("imported").path).isEmpty)
        await #expect(throws: TranslationCatalogError.unknownID("made-up")) { try await catalog.load("made-up") }
        await #expect(throws: TranslationCatalogError.notImported("Синодальный перевод")) { try await catalog.remove("russyn") }
        await #expect(throws: TranslationCatalogError.unknownID("made-up")) { try await catalog.remove("made-up") }
        #expect(TranslationCatalogError.notImported("Синодальный перевод").sentence(themeFile: "")
            == "\"Синодальный перевод\" isn't an imported translation, so it can't be removed")
    }

    @Test func aUSFMArchiveIsImportedWithTheNameAndAbbreviationYouGive() async throws {
        let file = sandbox.root.appendingPathComponent("made-up_usfm.zip")
        try ZipWriter(madeUpUSFM.map { ZipWriter.Member($0.name, Data($0.text.utf8)) }).data().write(to: file)
        let catalog = catalog()
        let draft = try await catalog.draft(for: file)
        #expect(draft.proposed.name == "made-up_usfm")
        var info = draft.proposed
        info.name = "Выдуманный"
        info.shortName = "ВЫД"
        info.language = "uk"
        info.numbering.scheme = TranslationImport.guessedScheme(language: info.language)

        let entry = try await catalog.add(draft, as: info)

        #expect(entry.id == "made-up-usfm")
        #expect(entry.scheme == "rsc")
        let data = try await catalog.load("made-up-usfm")
        #expect(data.books.map(\.name) == ["Начало", "От Выдуманного"])
        #expect(data.text(at: VerseLocation(book: Book(code: "GEN")!, chapter: 1, verse: 1)) == "Слово одно и дело.")
    }
}
