import BibleSources
import Foundation
import SlidesCore
import Testing

/// The store keeps the numbering chosen for each installed Bible in `choices.json`, beside its
/// `imported` folder, never inside ProPresenter's folders (PL-2).
struct TranslationStoreTests {
    @Test func aChoiceIsKeptInChoicesJSON() throws {
        let sandbox = Sandbox()
        let home = sandbox.root
        let folder = home.appendingPathComponent("Translations")
        let store = try TranslationStore(folder: folder, home: home)
        #expect(store.scheme(for: "propresenter:made-up") == nil)
        #expect(!FileManager.default.fileExists(atPath: folder.path), "nothing is created before the first write")

        try store.setScheme("eng", for: "propresenter:made-up")
        try store.setScheme("rsc", for: "propresenter:other")
        #expect(store.scheme(for: "propresenter:made-up") == "eng")
        #expect(try TranslationStore(folder: folder, home: home).scheme(for: "propresenter:other") == "rsc")

        let file = folder.appendingPathComponent("choices.json")
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as! [String: Any]
        #expect(json["formatVersion"] as? Int == 1)
        #expect(json["schemes"] as? [String: String] == ["propresenter:made-up": "eng", "propresenter:other": "rsc"])
    }

    @Test func anUnreadableChoicesFileGivesNoChoices() throws {
        let sandbox = Sandbox()
        let folder = sandbox.root.appendingPathComponent("Translations")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: folder.appendingPathComponent("choices.json"))
        let store = try TranslationStore(folder: folder, home: sandbox.root)
        #expect(store.scheme(for: "propresenter:made-up") == nil)
        try store.setScheme("eng", for: "propresenter:made-up")
        #expect(store.scheme(for: "propresenter:made-up") == "eng")
    }

    /// A hand-edited file can't bring in a numbering the app has no table for.
    @Test func aSchemeTheAppDoesntKnowIsDroppedWhenRead() throws {
        let sandbox = Sandbox()
        let folder = sandbox.root.appendingPathComponent("Translations")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(#"{"formatVersion": 1, "schemes": {"propresenter:a": "eng", "propresenter:b": "lxx"}}"#.utf8)
            .write(to: folder.appendingPathComponent("choices.json"))
        let store = try TranslationStore(folder: folder, home: sandbox.root)
        #expect(store.scheme(for: "propresenter:a") == "eng")
        #expect(store.scheme(for: "propresenter:b") == nil)
    }

    @Test func aNewerVersionsFileIsNeverChanged() throws {
        let sandbox = Sandbox()
        let folder = sandbox.root.appendingPathComponent("Translations")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let newer = Data(#"{"formatVersion": 2, "schemes": {"propresenter:made-up": "eng"}}"#.utf8)
        try newer.write(to: folder.appendingPathComponent("choices.json"))
        let store = try TranslationStore(folder: folder, home: sandbox.root)
        #expect(throws: TranslationStoreError.newerFormat) { try store.setScheme("rsc", for: "propresenter:made-up") }
        #expect(try Data(contentsOf: folder.appendingPathComponent("choices.json")) == newer)
    }

    @Test func aFolderInsideProPresentersFoldersIsRefusedAndNothingIsCreated() throws {
        let sandbox = Sandbox()
        let home = sandbox.root
        for protected in ["Documents/ProPresenter", "Library/Application Support/RenewedVision"] {
            let folder = home.appendingPathComponent(protected).appendingPathComponent("Translations")
            #expect(throws: OutputLocation.Refusal.self) { try TranslationStore(folder: folder, home: home) }
            #expect(!FileManager.default.fileExists(atPath: folder.path))
        }
    }

    @Test func aFolderTurnedIntoALinkToProPresentersFolderIsRefusedOnWrite() throws {
        let sandbox = Sandbox()
        let home = sandbox.root
        let protected = home.appendingPathComponent("Library/Application Support/RenewedVision")
        try FileManager.default.createDirectory(at: protected, withIntermediateDirectories: true)
        let folder = home.appendingPathComponent("Translations")
        let store = try TranslationStore(folder: folder, home: home)
        try FileManager.default.createSymbolicLink(at: folder, withDestinationURL: protected)

        let error = #expect(throws: TranslationStoreError.self) { try store.setScheme("eng", for: "propresenter:made-up") }
        guard case .refused(let sentence) = error else {
            Issue.record("expected a refusal")
            return
        }
        #expect(sentence.contains("nothing is ever written into ProPresenter's folders"))
        #expect(try FileManager.default.contentsOfDirectory(atPath: protected.path).isEmpty)
    }

    @Test func theErrorsAreExplained() {
        #expect(TranslationStoreError.newerFormat.sentence(themeFile: "")
            == "the saved translation choices are from a newer version of the app, so they can't be changed here")
        #expect(TranslationStoreError.writeFailed("disk full").sentence(themeFile: "")
            == "the translation choices can't be saved: disk full")
    }

    // MARK: - Imported translations (SRC-5)

    private func store(_ sandbox: Sandbox) throws -> (TranslationStore, URL) {
        let folder = sandbox.root.appendingPathComponent("Translations")
        return (try TranslationStore(folder: folder, home: sandbox.root), folder)
    }

    @Test func anImportedTranslationIsKeptAsImportedIDJSONBesideTheChoices() throws {
        let sandbox = Sandbox()
        let (store, folder) = try store(sandbox)
        try store.setScheme("eng", for: "propresenter:made-up")
        let data = madeUpTranslation(id: "choices")

        try store.keep(data)

        let file = folder.appendingPathComponent("imported/choices.json")
        #expect(try Data(contentsOf: file) == data.encoded())
        #expect(try FileManager.default.contentsOfDirectory(atPath: file.deletingLastPathComponent().path) == ["choices.json"],
                "written atomically: nothing else is left beside it")
        #expect(store.scheme(for: "propresenter:made-up") == "eng", "the choices' file is untouched")
        #expect(store.importedIDs() == ["choices"])
        #expect(try store.imported("choices") == data)
    }

    @Test func importedIDsListOnlyTheFilesAnIDCanName() throws {
        let sandbox = Sandbox()
        let (store, folder) = try store(sandbox)
        #expect(store.importedIDs().isEmpty)
        try store.keep(madeUpTranslation(id: "b-2"))
        try store.keep(madeUpTranslation(id: "a"))
        let imported = folder.appendingPathComponent("imported")
        try Data("{}".utf8).write(to: imported.appendingPathComponent("Not An ID.json"))
        try Data("{}".utf8).write(to: imported.appendingPathComponent("notes.txt"))
        #expect(store.importedIDs() == ["a", "b-2"])
    }

    @Test(arguments: ["", "..", "../x", "a/b", "/x", "choices.json", "A", "propresenter:x"])
    func anIDThatCouldLeaveTheFolderIsRefusedAndNothingIsWritten(id: String) throws {
        let sandbox = Sandbox()
        let (store, folder) = try store(sandbox)
        #expect(throws: TranslationStoreError.badID(id)) { try store.keep(madeUpTranslation(id: id)) }
        #expect(throws: TranslationStoreError.badID(id)) { try store.removeImported(id) }
        #expect(!FileManager.default.fileExists(atPath: folder.path))
        #expect(sandbox.listing() == ["installed"])
    }

    @Test func numberingChangedIsWrittenAgainAndRemovingDeletesTheFile() throws {
        let sandbox = Sandbox()
        let (store, folder) = try store(sandbox)
        var data = madeUpTranslation()
        try store.keep(data)
        data.info.numbering.scheme = "eng"
        try store.keep(data)
        #expect(try store.imported("made-up").info.numbering.scheme == "eng")

        try store.removeImported("made-up")

        #expect(!FileManager.default.fileExists(atPath: folder.appendingPathComponent("imported/made-up.json").path))
        #expect(store.importedIDs().isEmpty)
        #expect(throws: TranslationStoreError.self) { try store.removeImported("made-up") }
    }

    /// A file in the folder is read with the import's checks: one that can't be read gives its sentence.
    @Test func anImportedFileThatCantBeReadGivesTheImportsError() throws {
        let sandbox = Sandbox()
        let (store, folder) = try store(sandbox)
        let imported = folder.appendingPathComponent("imported")
        try FileManager.default.createDirectory(at: imported, withIntermediateDirectories: true)
        try Data(#"{"books": []}"#.utf8).write(to: imported.appendingPathComponent("broken.json"))
        #expect(throws: TranslationImportError.notATranslationFile(file: "broken.json", reason: "no \"info\"")) {
            try store.imported("broken")
        }
    }

    @Test func anImportedFolderThatIsALinkIsNeverWrittenThrough() throws {
        let sandbox = Sandbox()
        let (store, folder) = try store(sandbox)
        let elsewhere = sandbox.root.appendingPathComponent("elsewhere")
        try FileManager.default.createDirectory(at: elsewhere, withIntermediateDirectories: true)
        try madeUpTranslation(id: "there").encoded().write(to: elsewhere.appendingPathComponent("there.json"))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let imported = folder.appendingPathComponent("imported")
        try FileManager.default.createSymbolicLink(at: imported, withDestinationURL: elsewhere)

        #expect(throws: TranslationStoreError.importedIsALink(imported.path)) { try store.keep(madeUpTranslation()) }
        #expect(throws: TranslationStoreError.importedIsALink(imported.path)) { try store.removeImported("there") }
        #expect(store.importedIDs().isEmpty)
        #expect(try FileManager.default.contentsOfDirectory(atPath: elsewhere.path) == ["there.json"])
        #expect(TranslationStoreError.importedIsALink("/t/imported").sentence(themeFile: "")
            == "refused: the folder for imported translations \"/t/imported\" is a symbolic link, and translations are only kept in a real folder")
    }

    @Test func aFolderTurnedIntoALinkToProPresentersFolderIsRefusedWhenATranslationIsKept() throws {
        let sandbox = Sandbox()
        let home = sandbox.root
        let protected = home.appendingPathComponent("Library/Application Support/RenewedVision")
        try FileManager.default.createDirectory(at: protected, withIntermediateDirectories: true)
        let folder = home.appendingPathComponent("Translations")
        let store = try TranslationStore(folder: folder, home: home)
        try FileManager.default.createSymbolicLink(at: folder, withDestinationURL: protected)

        let error = #expect(throws: TranslationStoreError.self) { try store.keep(madeUpTranslation()) }
        guard case .refused(let sentence) = error else {
            Issue.record("expected a refusal")
            return
        }
        #expect(sentence.contains("nothing is ever written into ProPresenter's folders"))
        #expect(throws: TranslationStoreError.self) { try store.removeImported("made-up") }
        #expect(try FileManager.default.contentsOfDirectory(atPath: protected.path).isEmpty)
    }

    @Test func theImportedFilesErrorsAreExplained() {
        #expect(TranslationStoreError.badID("../x").sentence(themeFile: "")
            == "the ID \"../x\" can't name a file: only lowercase letters, digits and \"-\"")
        #expect(TranslationStoreError.keepFailed(file: "a.json", reason: "disk full").sentence(themeFile: "")
            == "the imported translation \"a.json\" can't be saved: disk full")
        #expect(TranslationStoreError.removeFailed(file: "a.json", reason: "no such file").sentence(themeFile: "")
            == "the imported translation \"a.json\" can't be removed: no such file")
    }
}
