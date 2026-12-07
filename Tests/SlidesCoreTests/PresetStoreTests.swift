import Foundation
import SlidesCore
import Testing

/// TH-4: named presets in one JSON file. Every test works in a made-up home folder in a
/// temporary folder, which holds the two per-user ProPresenter folders; nothing touches the real
/// home or `~/Library`.
@Suite("PresetStore")
struct PresetStoreTests {
    private let verse1 = Slot(role: .verse, language: .first)
    private let reference1 = Slot(role: .reference, language: .first)

    /// A preset as main's code wrote it before the store existed (JSONEncoder, sorted keys): the
    /// store must read it unchanged.
    private static let presetWrittenByMain = #"{"boxes":[{"id":"0E070007-0000-4000-8000-000000000031","language":1,"name":"Upper text","role":"verse"},{"id":null,"language":1,"name":"Upper source","role":"reference"},{"id":"0E070007-0000-4000-8000-000000000033","language":2,"name":"","role":"verse"},{"id":"0E070007-0000-4000-8000-000000000034","language":2,"name":"Lower source","role":"reference"}],"layout":{"id":"0E070007-0000-4000-8000-000000000003","name":"Scripture Two"},"name":"RU + EN"}"#

    private static let presetWrittenByMainValue = SlotPreset(
        name: "RU + EN",
        layout: .init(name: "Scripture Two", id: "0E070007-0000-4000-8000-000000000003"),
        boxes: [
            Slot(role: .verse, language: .first): .init(name: "Upper text", id: "0E070007-0000-4000-8000-000000000031"),
            Slot(role: .reference, language: .first): .init(name: "Upper source", id: nil),
            Slot(role: .verse, language: .second): .init(name: "", id: "0E070007-0000-4000-8000-000000000033"),
            Slot(role: .reference, language: .second): .init(name: "Lower source", id: "0E070007-0000-4000-8000-000000000034"),
        ]
    )

    private func saved(_ name: String = "RU only") -> SlotPreset {
        SlotPreset(
            name: name,
            layout: .init(name: "Scripture", id: "L-S"),
            boxes: [verse1: .init(name: "Passage", id: "B-P"), reference1: .init(name: "Source", id: "B-S")]
        )
    }

    // MARK: - The built-ins and a missing file

    @Test func aMissingFileGivesTheBuiltInsAndNoSentence() throws {
        try withStore { store, _ in
            let loaded = store.load()

            #expect(loaded.presets == StoredPreset.builtIns)
            #expect(loaded.problem == nil)
            #expect(!FileManager.default.fileExists(atPath: store.folder.path))
        }
    }

    @Test func theBuiltInsHaveFixedIDsAndBelongToBasicTheme() {
        let builtIns = StoredPreset.builtIns

        #expect(builtIns.map(\.id) == [
            UUID(uuidString: "0E070007-0000-4000-8000-0000000000B1"),
            UUID(uuidString: "0E070007-0000-4000-8000-0000000000B2"),
        ])
        #expect(builtIns.map(\.preset) == [.basicThemeSingle, .basicThemeDouble])
        #expect(builtIns.map(\.languages) == [1, 2])
        #expect(builtIns.allSatisfy { $0.themeFile == "~/Documents/ProPresenter/Themes/Basic theme/Theme" && $0.isBuiltIn })
        #expect(StoredPreset.basicThemeFile == "~/Documents/ProPresenter/Themes/Basic theme/Theme")
    }

    // MARK: - Round trip and the file

    @Test func anAddedPresetIsReadBackByAnotherStore() throws {
        try withStore { store, home in
            let theme = home.appendingPathComponent("Documents/Themes/Other/Theme")

            let added = try store.add(saved(), name: "RU only", themeFile: theme, languages: 1)

            #expect(added.name == "RU only")
            #expect(added.themeFile == "~/Documents/Themes/Other/Theme")
            #expect(added.languages == 1)
            #expect(added.preset == saved())
            #expect(!added.isBuiltIn)
            #expect(!StoredPreset.builtIns.map(\.id).contains(added.id))
            let again = try PresetStore(folder: store.folder, home: home).load()
            #expect(again.presets == StoredPreset.builtIns + [added])
            #expect(again.problem == nil)
        }
    }

    @Test func theFileIsReadableJSONWithAFormatVersionAndNoBuiltIns() throws {
        try withStore { store, home in
            _ = try store.add(saved(), name: "RU only", themeFile: home.appendingPathComponent("T/Theme"), languages: 1)

            let text = try String(contentsOf: store.folder.appendingPathComponent("presets.json"), encoding: .utf8)
            let object = try #require(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
            let entries = try #require(object["presets"] as? [[String: Any]])

            #expect(object["formatVersion"] as? Int == 1)
            #expect(text.contains("\n  \"formatVersion\" : 1"))
            #expect(text.contains("\"~/T/Theme\""))
            #expect(entries.count == 1)
            #expect(entries[0].keys.sorted() == ["id", "languages", "name", "preset", "themeFile"])
        }
    }

    @Test func aPresetInsideTheFileIsItsOwnEncoding() throws {
        try withStore { store, home in
            _ = try store.add(saved(), name: "RU only", themeFile: home.appendingPathComponent("T/Theme"), languages: 1)

            let file = try Data(contentsOf: store.folder.appendingPathComponent("presets.json"))
            let object = try #require(try JSONSerialization.jsonObject(with: file) as? [String: Any])
            let entry = try #require((object["presets"] as? [[String: Any]])?.first)
            let own = try JSONSerialization.jsonObject(with: JSONEncoder().encode(saved()))

            #expect(NSDictionary(dictionary: try #require(entry["preset"] as? [String: Any])) == (own as? NSDictionary))
        }
    }

    @Test func aPresetWrittenByMainsCodeIsReadUnchanged() throws {
        #expect(try JSONDecoder().decode(SlotPreset.self, from: Data(Self.presetWrittenByMain.utf8)) == Self.presetWrittenByMainValue)

        try withStore { store, _ in
            try write(#"""
            {"formatVersion": 1, "presets": [{"id": "6B1E0F5C-2A61-4C3E-9C55-3E1D6F3B8A01", "name": "RU + EN",
              "themeFile": "~/Documents/Themes/Second/Theme", "languages": 2, "preset": \#(Self.presetWrittenByMain)}]}
            """#, to: store)

            let loaded = store.load()

            #expect(loaded.problem == nil)
            #expect(loaded.presets.last?.preset == Self.presetWrittenByMainValue)
            #expect(loaded.presets.last?.languages == 2)
        }
    }

    // MARK: - Presets for one theme file

    @Test func presetsAreOfferedForTheirThemeFileAndLanguageCountOnly() throws {
        try withStore { store, home in
            let themeA = home.appendingPathComponent("Documents/Themes/A/Theme")
            let themeB = home.appendingPathComponent("Documents/Themes/B/Theme")
            let a1 = try store.add(saved(), name: "A one", themeFile: themeA, languages: 1)
            _ = try store.add(saved(), name: "A two", themeFile: themeA, languages: 2)
            _ = try store.add(saved(), name: "B one", themeFile: themeB, languages: 1)

            #expect(store.presets(for: themeA, languages: 1) == [a1])
            let basic = home.appendingPathComponent("Documents/ProPresenter/Themes/Basic theme/Theme")
            #expect(store.presets(for: basic, languages: 1) == [StoredPreset.builtIns[0]])
            #expect(store.presets(for: basic, languages: 2) == [StoredPreset.builtIns[1]])
        }
    }

    @Test func aThemeFileReachedThroughASymlinkIsTheSameFile() throws {
        try withStore { store, home in
            let folder = home.appendingPathComponent("Documents/Themes/A")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data().write(to: folder.appendingPathComponent("Theme"))
            let link = home.appendingPathComponent("Desktop/themes")
            try FileManager.default.createDirectory(at: link.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: folder)
            let added = try store.add(saved(), name: "A one", themeFile: folder.appendingPathComponent("Theme"), languages: 1)

            #expect(store.presets(for: link.appendingPathComponent("Theme"), languages: 1) == [added])
        }
    }

    @Test func aThemeFileOutsideTheHomeFolderIsStoredAsItsPath() throws {
        try withStore { store, home in
            let outside = home.deletingLastPathComponent().appendingPathComponent("Elsewhere-\(UUID().uuidString)/Theme")

            let added = try store.add(saved(), name: "Stick", themeFile: outside, languages: 1)

            #expect(added.themeFile == outside.standardizedFileURL.path)
            #expect(store.presets(for: outside, languages: 1) == [added])
        }
    }

    // MARK: - Changing presets

    @Test func renameReplaceAndDeleteChangeTheFile() throws {
        try withStore { store, home in
            let theme = home.appendingPathComponent("T/Theme")
            let added = try store.add(saved(), name: "RU only", themeFile: theme, languages: 1)

            try store.rename(added.id, to: "Русский")
            try store.replace(added.id, with: saved("changed"))
            #expect(store.load().presets.last?.name == "Русский")
            #expect(store.load().presets.last?.preset == saved("changed"))

            try store.delete(added.id)
            #expect(store.load().presets == StoredPreset.builtIns)
        }
    }

    @Test func aNameInUseForTheSameThemeAndLanguagesIsRefused() throws {
        try withStore { store, home in
            let theme = home.appendingPathComponent("T/Theme")
            let first = try store.add(saved(), name: "RU only", themeFile: theme, languages: 1)
            let second = try store.add(saved(), name: "Other", themeFile: theme, languages: 1)

            #expect(throws: PresetStoreError.nameInUse("ru only")) { try store.rename(second.id, to: "ru only") }
            #expect(throws: PresetStoreError.nameInUse("RU only")) {
                _ = try store.add(saved(), name: "RU only", themeFile: theme, languages: 1)
            }
            // Its own name, another language count or another theme are fine.
            try store.rename(first.id, to: "RU only")
            _ = try store.add(saved(), name: "RU only", themeFile: theme, languages: 2)
            _ = try store.add(saved(), name: "RU only", themeFile: home.appendingPathComponent("U/Theme"), languages: 1)
        }
    }

    @Test func aBuiltInNameIsInUseForBasicTheme() throws {
        try withStore { store, home in
            let basic = home.appendingPathComponent("Documents/ProPresenter/Themes/Basic theme/Theme")

            #expect(throws: PresetStoreError.nameInUse("BibleVerses Regular")) {
                _ = try store.add(saved(), name: "BibleVerses Regular", themeFile: basic, languages: 1)
            }
        }
    }

    @Test func anEmptyNameIsRefusedAndNamesAreTrimmed() throws {
        try withStore { store, home in
            #expect(throws: PresetStoreError.emptyName) {
                _ = try store.add(saved(), name: "  ", themeFile: home.appendingPathComponent("T/Theme"), languages: 1)
            }
            let added = try store.add(saved(), name: " RU only\n", themeFile: home.appendingPathComponent("T/Theme"), languages: 1)
            #expect(added.name == "RU only")
        }
    }

    @Test func theBuiltInsCantBeChangedOrRemoved() throws {
        try withStore { store, _ in
            let single = StoredPreset.builtIns[0]

            #expect(throws: PresetStoreError.builtIn("BibleVerses Regular")) { try store.rename(single.id, to: "Mine") }
            #expect(throws: PresetStoreError.builtIn("BibleVerses Regular")) { try store.replace(single.id, with: saved()) }
            #expect(throws: PresetStoreError.builtIn("BibleVerses Regular")) { try store.delete(single.id) }
            #expect(store.load().presets == StoredPreset.builtIns)
            #expect(!FileManager.default.fileExists(atPath: store.folder.path))
        }
    }

    @Test func anUnknownIDIsNotFound() throws {
        try withStore { store, _ in
            let id = UUID()

            #expect(throws: PresetStoreError.notFound(id)) { try store.rename(id, to: "x") }
            #expect(throws: PresetStoreError.notFound(id)) { try store.replace(id, with: saved()) }
            #expect(throws: PresetStoreError.notFound(id)) { try store.delete(id) }
        }
    }

    @Test func errorsSayThemselves() {
        #expect(PresetStoreError.builtIn("BibleVerses Regular").sentence(themeFile: "Theme")
            == "the preset \"BibleVerses Regular\" is built in and can't be changed or removed")
        #expect(PresetStoreError.nameInUse("RU only").sentence(themeFile: "Theme")
            == "a preset named \"RU only\" already exists for this theme")
        #expect(PresetStoreError.emptyName.sentence(themeFile: "Theme") == "a preset needs a name")
        #expect(PresetStoreError.notFound(UUID()).sentence(themeFile: "Theme") == "the preset is no longer saved")
        #expect(PresetStoreError.writeFailed("disk full").sentence(themeFile: "Theme") == "the presets can't be saved: disk full")
    }

    // MARK: - A broken file

    @Test func aFileThatIsNotJSONGivesTheBuiltInsAndASentence() throws {
        try withStore { store, _ in
            try write("not json at all", to: store)

            let loaded = store.load()

            #expect(loaded.presets == StoredPreset.builtIns)
            #expect(loaded.problem == "the saved presets in \"presets.json\" can't be read; only the built-in presets are offered")
        }
    }

    @Test(arguments: [#"[]"#, #"{"presets": 3}"#, #"{"formatVersion": 1}"#, #"{"formatVersion": "one", "presets": []}"#])
    func aFileOfAnotherShapeGivesTheBuiltInsAndASentence(json: String) throws {
        try withStore { store, _ in
            try write(json, to: store)

            let loaded = store.load()

            #expect(loaded.presets == StoredPreset.builtIns)
            #expect(loaded.problem == "the saved presets in \"presets.json\" can't be read; only the built-in presets are offered")
        }
    }

    @Test func aFileFromANewerVersionGivesTheBuiltInsAndASentence() throws {
        try withStore { store, _ in
            try write(#"{"formatVersion": 2, "presets": []}"#, to: store)

            let loaded = store.load()

            #expect(loaded.presets == StoredPreset.builtIns)
            #expect(loaded.problem
                == "the saved presets in \"presets.json\" are from a newer version of the app; only the built-in presets are offered")
        }
    }

    @Test func badEntriesAmongGoodOnesAreLeftOutWithOneSentence() throws {
        try withStore { store, home in
            let good = try store.add(saved(), name: "Good", themeFile: home.appendingPathComponent("T/Theme"), languages: 1)
            let goodJSON = try String(decoding: JSONEncoder().encode(good), as: UTF8.self)
            let builtInID = StoredPreset.builtIns[0].id.uuidString
            try write(#"""
            {"formatVersion": 1, "presets": [
              {"id": "not a uuid", "name": "x", "themeFile": "~/T", "languages": 1, "preset": \#(Self.presetWrittenByMain)},
              \#(goodJSON),
              {"id": "\#(UUID().uuidString)", "name": "three", "themeFile": "~/T", "languages": 3, "preset": \#(Self.presetWrittenByMain)},
              {"id": "\#(good.id.uuidString)", "name": "same id", "themeFile": "~/T", "languages": 1, "preset": \#(Self.presetWrittenByMain)},
              {"id": "\#(builtInID)", "name": "a built-in's id", "themeFile": "~/T", "languages": 1, "preset": \#(Self.presetWrittenByMain)},
              {"name": "no id"}
            ]}
            """#, to: store)

            let loaded = store.load()

            #expect(loaded.presets == StoredPreset.builtIns + [good])
            #expect(loaded.problem == "5 saved presets in \"presets.json\" can't be read and are left out")
        }
    }

    @Test func oneBadEntryIsSaidInTheSingular() throws {
        try withStore { store, _ in
            try write(#"{"formatVersion": 1, "presets": [{"name": "no id"}]}"#, to: store)

            #expect(store.load().problem == "1 saved preset in \"presets.json\" can't be read and is left out")
        }
    }

    @Test func savingOverABrokenFileKeepsACopyOfIt() throws {
        try withStore { store, home in
            try write("not json at all", to: store)

            let added = try store.add(saved(), name: "New", themeFile: home.appendingPathComponent("T/Theme"), languages: 1)

            #expect(store.load().presets == StoredPreset.builtIns + [added])
            #expect(store.load().problem == nil)
            let kept = store.folder.appendingPathComponent("presets (unreadable).json")
            #expect(try String(contentsOf: kept, encoding: .utf8) == "not json at all")
        }
    }

    @Test func aFailedWriteLeavesTheOldFileIntact() throws {
        try withStore { store, home in
            _ = try store.add(saved(), name: "Old", themeFile: home.appendingPathComponent("T/Theme"), languages: 1)
            let file = store.folder.appendingPathComponent("presets.json")
            let before = try Data(contentsOf: file)
            try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: store.folder.path)
            defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: store.folder.path) }

            #expect(throws: PresetStoreError.self) {
                _ = try store.add(saved(), name: "New", themeFile: home.appendingPathComponent("T/Theme"), languages: 1)
            }
            #expect(try Data(contentsOf: file) == before)
            #expect(try FileManager.default.contentsOfDirectory(atPath: store.folder.path) == ["presets.json"])
        }
    }

    @Test func aFileFromANewerVersionIsNeverChanged() throws {
        try withStore { store, home in
            let newer = #"{"formatVersion": 2, "presets": [{"something": "new"}]}"#
            try write(newer, to: store)
            let id = UUID()

            #expect(throws: PresetStoreError.newerFormat) {
                _ = try store.add(saved(), name: "New", themeFile: home.appendingPathComponent("T/Theme"), languages: 1)
            }
            #expect(throws: PresetStoreError.newerFormat) { try store.rename(id, to: "x") }
            #expect(throws: PresetStoreError.newerFormat) { try store.replace(id, with: saved()) }
            #expect(throws: PresetStoreError.newerFormat) { try store.delete(id) }
            #expect(try String(contentsOf: store.folder.appendingPathComponent("presets.json"), encoding: .utf8) == newer)
            #expect(try FileManager.default.contentsOfDirectory(atPath: store.folder.path) == ["presets.json"])
            #expect(store.load().presets == StoredPreset.builtIns)
            #expect(store.load().problem != nil)
            #expect(PresetStoreError.newerFormat.sentence(themeFile: "Theme")
                == "the saved presets are from a newer version of the app, so they can't be changed here")
        }
    }

    @Test func theFirstCopyOfAnUnreadableFileIsKept() throws {
        try withStore { store, home in
            try write("first breakage", to: store)
            _ = try store.add(saved(), name: "One", themeFile: home.appendingPathComponent("T/Theme"), languages: 1)
            try write("second breakage", to: store)

            _ = try store.add(saved(), name: "Two", themeFile: home.appendingPathComponent("T/Theme"), languages: 1)

            let kept = store.folder.appendingPathComponent("presets (unreadable).json")
            #expect(try String(contentsOf: kept, encoding: .utf8) == "first breakage")
        }
    }

    @Test(arguments: [0, 3])
    func onlyOneOrTwoLanguagesCanBeAdded(languages: Int) throws {
        try withStore { store, home in
            #expect(throws: PresetStoreError.unsupportedLanguages(languages)) {
                _ = try store.add(saved(), name: "x", themeFile: home.appendingPathComponent("T/Theme"), languages: languages)
            }
            #expect(!FileManager.default.fileExists(atPath: store.folder.path))
        }
        #expect(PresetStoreError.unsupportedLanguages(3).sentence(themeFile: "Theme") == "a preset serves 1 or 2 languages, not 3")
    }

    @Test func themeFilesAreComparedIgnoringLetterCase() throws {
        try withStore { store, home in
            let added = try store.add(saved(), name: "A one", themeFile: home.appendingPathComponent("Documents/Themes/A/Theme"), languages: 1)
            let otherCase = home.appendingPathComponent("documents/THEMES/a/Theme")

            #expect(store.presets(for: otherCase, languages: 1) == [added])
            #expect(throws: PresetStoreError.nameInUse("a ONE")) {
                _ = try store.add(saved(), name: "a ONE", themeFile: otherCase, languages: 1)
            }
        }
    }

    @Test func aFolderTurnedIntoALinkToProPresentersFolderIsRefusedOnWrite() throws {
        try withStore { store, home in
            let protected = home.appendingPathComponent("Library/Application Support/RenewedVision")
            try FileManager.default.createSymbolicLink(at: store.folder, withDestinationURL: protected)

            #expect(throws: PresetStoreError.self) {
                _ = try store.add(saved(), name: "x", themeFile: home.appendingPathComponent("T/Theme"), languages: 1)
            }
            #expect(try FileManager.default.contentsOfDirectory(atPath: protected.path).isEmpty)
        }
    }

    // MARK: - Never inside ProPresenter's folders (PL-2)

    @Test func aFolderInsideProPresentersFoldersIsRefusedAndNothingIsCreated() throws {
        try withHome { home in
            for protected in ["Documents/ProPresenter", "Library/Application Support/RenewedVision"] {
                let folder = home.appendingPathComponent(protected).appendingPathComponent("Bible Slides")

                #expect(throws: OutputLocation.Refusal.self) { try PresetStore(folder: folder, home: home) }
                #expect(!FileManager.default.fileExists(atPath: folder.path))
            }
        }
    }

    @Test func aFolderReachedThroughASymlinkIsRefusedToo() throws {
        try withHome { home in
            let link = home.appendingPathComponent("Support")
            let protected = home.appendingPathComponent("Library/Application Support/RenewedVision")
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: protected)

            #expect(throws: OutputLocation.Refusal.self) {
                try PresetStore(folder: link.appendingPathComponent("Bible Slides"), home: home)
            }
            #expect(try FileManager.default.contentsOfDirectory(atPath: protected.path).isEmpty)
        }
    }

    // MARK: - Helpers

    /// A made-up home folder with the two per-user ProPresenter folders, removed afterwards.
    private func withHome(_ body: (URL) throws -> Void) throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("PresetStoreTests-\(UUID().uuidString)")
        for folder in ["Documents/ProPresenter", "Library/Application Support/RenewedVision"] {
            try FileManager.default.createDirectory(at: home.appendingPathComponent(folder), withIntermediateDirectories: true)
        }
        defer { try? FileManager.default.removeItem(at: home) }
        try body(home)
    }

    /// A store in the made-up home's own application folder, not yet created.
    private func withStore(_ body: (PresetStore, URL) throws -> Void) throws {
        try withHome { home in
            let folder = home.appendingPathComponent("Library/Application Support/Bible Slides")
            try body(try PresetStore(folder: folder, home: home), home)
        }
    }

    private func write(_ text: String, to store: PresetStore) throws {
        try FileManager.default.createDirectory(at: store.folder, withIntermediateDirectories: true)
        try Data(text.utf8).write(to: store.folder.appendingPathComponent("presets.json"))
    }
}
