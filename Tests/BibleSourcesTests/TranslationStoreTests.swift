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
}
