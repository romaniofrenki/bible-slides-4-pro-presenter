import Foundation
import OnlineSources
import Testing
import TestSupport

private func service(_ id: String) -> OnlineService {
    OnlineService(id: id, name: id.capitalized, host: "api.example.org", needsKey: true, languages: ["en"], numberings: [:])
}

/// The built-in keys: the file `make-app.sh` writes into the app's resources, read from a bundle
/// that is a temporary folder here. Every key is made up.
@Suite struct BuiltInKeyStoreTests {
    /// A store over a new temporary folder holding `data` as the keys' file (none when nil). The
    /// store reads the file once, when made, so the folder may go after.
    private func store(holding data: Data?) throws -> BuiltInKeyStore {
        let folder = try TemporaryFolder()
        if let data { try data.write(to: folder.url.appendingPathComponent(BuiltInKeyStore.fileName)) }
        return BuiltInKeyStore(bundle: try #require(Bundle(url: folder.url)))
    }

    @Test func scrambledKeysReadBackByTheirServicesID() throws {
        let data = BuiltInKeyStore.scrambled(["stub": "made-up-key-1", "other": "made-up-key-2-ключ"])
        let keys = try store(holding: data)
        #expect(keys.key(for: service("stub")) == "made-up-key-1")
        #expect(keys.key(for: service("other")) == "made-up-key-2-ключ")
        #expect(keys.key(for: service("third")) == nil)
    }

    /// The file never holds a key as it is, and each scrambling draws a new pad.
    @Test func theFileHoldsNoKeyInPlainAndEachScramblingDiffers() {
        let key = "a-made-up-key-long-enough-to-find-0123456789"
        let first = BuiltInKeyStore.scrambled(["stub": key])
        let second = BuiltInKeyStore.scrambled(["stub": key])
        #expect(first.range(of: Data(key.utf8)) == nil)
        #expect(first != second)
        #expect(first.count == second.count)
    }

    /// In an app, the file is in `Contents/Resources`, where `make-app.sh` puts it.
    @Test func anAppFindsItsFileInItsResources() throws {
        let folder = try TemporaryFolder()
        let app = folder.url.appendingPathComponent("Made Up.app", isDirectory: true)
        let resources = app.appendingPathComponent("Contents/Resources", isDirectory: true)
        try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
        try folder.write("Made Up.app/Contents/Info.plist", "<plist version=\"1.0\"><dict/></plist>")
        try BuiltInKeyStore.scrambled(["stub": "made-up-key"]).write(to: resources.appendingPathComponent(BuiltInKeyStore.fileName))
        #expect(BuiltInKeyStore(bundle: try #require(Bundle(url: app))).key(for: service("stub")) == "made-up-key")
    }

    @Test func noFileIsNoKey() throws {
        let keys = try store(holding: nil)
        #expect(keys.key(for: service("stub")) == nil)
    }

    /// Anything but a whole file of the format gives no key at all, and never crashes.
    @Test func anUnreadableFileIsNoKey() throws {
        let whole = BuiltInKeyStore.scrambled(["stub": "made-up-key"])
        let broken: [Data] = [
            Data(),
            Data("not a keys file".utf8),
            whole.dropLast(),
            whole.prefix(6),
            whole + Data([1]),
            Data("XXXX".utf8) + whole.dropFirst(4),
        ]
        for data in broken {
            let keys = try store(holding: data)
            #expect(keys.key(for: service("stub")) == nil, "\(Array(data))")
        }
    }

    @Test func noKeysIsAFileWithNoKey() throws {
        let keys = try store(holding: BuiltInKeyStore.scrambled([:]))
        #expect(keys.key(for: service("stub")) == nil)
    }

    /// An empty key is none, as in every other store.
    @Test func anEmptyKeyIsNone() throws {
        let keys = try store(holding: BuiltInKeyStore.scrambled(["stub": "", "other": "k"]))
        #expect(keys.key(for: service("stub")) == nil)
        #expect(keys.key(for: service("other")) == "k")
    }
}

/// The app's store: the typed key (the Keychain's, a `MemoryKeyStore` here) over the built-in one.
@Suite struct LayeredKeyStoreTests {
    let stub = service("stub")

    @Test func theTypedKeyWinsOverTheBuiltInOne() {
        let keys = LayeredKeyStore(typed: MemoryKeyStore(["stub": "typed"]), builtIn: MemoryKeyStore(["stub": "built-in"]))
        #expect(keys.key(for: stub) == "typed")
        #expect(keys.origin(for: stub) == .typed)
        #expect(keys.hasBuiltInKey(for: stub))
    }

    @Test func withoutATypedKeyTheBuiltInOneApplies() {
        let keys = LayeredKeyStore(typed: MemoryKeyStore(), builtIn: MemoryKeyStore(["stub": "built-in"]))
        #expect(keys.key(for: stub) == "built-in")
        #expect(keys.origin(for: stub) == .builtIn)
    }

    @Test func withNeitherThereIsNoKey() {
        let keys = LayeredKeyStore(typed: MemoryKeyStore(), builtIn: MemoryKeyStore())
        #expect(keys.key(for: stub) == nil)
        #expect(keys.origin(for: stub) == nil)
        #expect(!keys.hasBuiltInKey(for: stub))
    }

    /// Saving writes the typed store only; removing deletes the typed key, so the built-in one
    /// applies again.
    @Test func savingAndRemovingChangeTheTypedKeyOnly() {
        let typed = MemoryKeyStore()
        let builtIn = MemoryKeyStore(["stub": "built-in"])
        let keys = LayeredKeyStore(typed: typed, builtIn: builtIn)
        #expect(keys.setKey("typed", for: stub))
        #expect(typed.key(for: stub) == "typed")
        #expect(keys.key(for: stub) == "typed")
        #expect(keys.setKey(nil, for: stub))
        #expect(typed.key(for: stub) == nil)
        #expect(builtIn.key(for: stub) == "built-in")
        #expect(keys.key(for: stub) == "built-in")
        #expect(keys.origin(for: stub) == .builtIn)
    }

    @Test func aRefusalOfTheTypedStoreIsTheLayersRefusal() {
        let typed = MemoryKeyStore(["stub": "typed"])
        typed.refusesChanges = true
        let keys = LayeredKeyStore(typed: typed, builtIn: MemoryKeyStore(["stub": "built-in"]))
        #expect(!keys.setKey(nil, for: stub))
        #expect(keys.key(for: stub) == "typed")
    }
}
