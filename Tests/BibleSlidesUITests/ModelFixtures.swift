@testable import BibleSlidesUI
import BibleSources
import Foundation
import Observation
import OnlineSources
import ProPresenterFixtures
import ProPresenterFormat
import ProPresenterSchema
import SlidesCore
import SwiftProtobuf
import TestSupport

// Made-up texts only: verse v of chapter c is `И c:v` (or `J c:v`), never Bible text.

private let rsc = Numbering(scheme: "rsc", corrections: [])

/// A made-up chapter of `last` verses, `"<tag> c:v"` each, no title.
private func chapter(_ tag: String, _ number: Int, last: Int) -> [String?] {
    [nil] + (1...last).map { "\(tag) \(number):\($0)" }
}

/// A made-up translation: John 1–4 (20 verses each) and Proverbs 1–9 (18 verses each).
func madeUpTranslation(_ id: String, john: String, proverbs: String, tag: String,
                       numbering: Numbering = rsc) -> TranslationData {
    TranslationData(
        info: TranslationInfo(id: id, name: id, shortName: id, language: "ru", numbering: numbering),
        books: [
            .init(code: "PRO", name: proverbs, chapters: (1...9).map { chapter(tag + "п", $0, last: 18) }),
            .init(code: "JHN", name: john, chapters: (1...4).map { chapter(tag, $0, last: 20) }),
        ])
}

/// The translations every test model knows besides the bundled ones, imported into the harness's
/// store: `one` (the remembered choice), `two` in the same numbering, `other` in another
/// numbering; and `broken`, a file in the store that can't be read.
let testTranslations: [String: TranslationData] = [
    "one": madeUpTranslation("one", john: "Иоанна", proverbs: "Притчи", tag: "И"),
    "two": madeUpTranslation("two", john: "John", proverbs: "Proverbs", tag: "J"),
    "other": madeUpTranslation("other", john: "Jn", proverbs: "Pr", tag: "O",
                               numbering: Numbering(scheme: "eng", corrections: [])),
]

/// Verse boxes of 2 lines of 10 characters: `И 3:16` with its number is 8, so two verses share a
/// slide (8 + 1 + 8) and three don't. Reference boxes hold anything.
let fakeMeasurer = FakeMeasurer(charactersPerLine: 10, linesPerBox: 2, perBoxName: [
    "Reference": (100, 1), "reference_main": (100, 1), "reference_de": (100, 1),
])

/// Holds whoever passes it until `open()`: no timing in the tests.
final class Gate: @unchecked Sendable {
    private let condition = NSCondition()
    private var isOpen = false

    func open() {
        condition.lock()
        isOpen = true
        condition.broadcast()
        condition.unlock()
    }

    func pass() {
        condition.lock()
        while !isOpen { condition.wait() }
        condition.unlock()
    }
}

/// A measurer that blocks every measurement of a text containing `marker` until `open()`.
final class GateMeasurer: Measurer, @unchecked Sendable {
    private let marker: String
    private let gate = Gate()

    init(blockingOn marker: String) {
        self.marker = marker
    }

    func open() {
        gate.open()
    }

    func measure(_ text: BoxText, in box: Box) throws(StylerError) -> Fit {
        if text.segments.contains(where: { $0.text.contains(marker) }) { gate.pass() }
        return try fakeMeasurer.measure(text, in: box)
    }
}

/// The fake measurer, with every box that fits only just fitting.
struct TightMeasurer: Measurer {
    func measure(_ text: BoxText, in box: Box) throws(StylerError) -> Fit {
        var fit = try fakeMeasurer.measure(text, in: box)
        fit.tight = fit.fits
        return fit
    }
}

/// Reads a theme as the app does, but blocks on a file whose path contains `marker` until
/// `open()`: as when macOS's prompt for the Documents folder waits for an answer.
final class GateThemeReader: @unchecked Sendable {
    private let marker: String
    private let gate = Gate()

    init(blockingOn marker: String) {
        self.marker = marker
    }

    func open() {
        gate.open()
    }

    func read(_ file: URL, into folder: URL) throws(ProThemeFileError) -> ProThemeFile {
        if file.path.contains(marker) { gate.pass() }
        return try ProThemeFile.readCopy(of: file, into: folder)
    }
}

/// A temporary folder and a settings store in memory (the user's preferences are never
/// touched), and models over them. Holds the fixture theme as `Basic theme/Theme`, and a catalog
/// over made-up ProPresenter folders (empty until a test installs a Bible) and a store holding
/// `testTranslations` and `broken`; the settings remember `one` as language 1. Every theme
/// read goes through it: it records each read's copy, and when the harness goes it waits for
/// reads still running before it removes the folder, so none is left behind.
final class Harness: @unchecked Sendable {
    let folder: URL
    let preferences = MemorySettings()
    /// The online libraries the catalog is given: none unless a test sets them, and only ever
    /// over a `MemoryKeyStore` and a `FakeTransport`.
    var online: [OnlineLibrary] = []
    /// The typed key's store, which the Translations sheet saves and removes keys in.
    let keys = MemoryKeyStore()
    /// The built-in keys: none unless a test gives one.
    let builtInKeys = MemoryKeyStore()
    /// The model's store: the typed key over the built-in one. A test gives its online libraries
    /// the same one.
    var appKeys: LayeredKeyStore { LayeredKeyStore(typed: keys, builtIn: builtInKeys) }
    /// The theme reads still running.
    private let reads = DispatchGroup()
    private let lock = NSLock()
    private var copies: [(folder: URL, data: Data?)] = []

    init() throws {
        folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("BibleSlidesUITests-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try write(BasicThemeFixture.data(), as: "Basic theme/Theme")
        for translation in testTranslations.values { try importTranslation(translation) }
        try write(Data("not a translation".utf8), as: "Translations/imported/broken.json")
        preferences.set(["one"], forKey: "translationIDs")
    }

    deinit {
        reads.wait()
        try? FileManager.default.removeItem(at: folder)
    }

    /// Each theme read's copy folder, and the copy's bytes as the read left them, in order.
    var themeCopies: [(folder: URL, data: Data?)] {
        lock.withLock { copies }
    }

    var themeFile: URL { folder.appendingPathComponent("Basic theme/Theme") }
    var cacheFolder: URL { folder.appendingPathComponent("Cache", isDirectory: true) }
    var exportFolder: URL { folder.appendingPathComponent("Export", isDirectory: true) }
    /// The made-up home: ProPresenter's folders under it are the catalog's.
    var home: URL { folder.appendingPathComponent("home", isDirectory: true) }
    /// The two folders ProPresenter keeps its Bibles in, the user's first.
    var bibleFolders: [URL] {
        [home.appendingPathComponent("Library/Application Support/RenewedVision/RVBibles/v2", isDirectory: true),
         folder.appendingPathComponent("Library/Application Support/RenewedVision/RVBibles/v2", isDirectory: true)]
    }
    var store: TranslationStore {
        try! TranslationStore(folder: folder.appendingPathComponent("Translations", isDirectory: true), home: home)
    }

    /// Keeps `translation` in the store, as `Import…` would.
    func importTranslation(_ translation: TranslationData) throws {
        try store.keep(translation)
    }

    /// Writes a made-up Bible into the user's ProPresenter folder as `name`.
    func install(_ bible: RVBibleFixture, as name: String) throws {
        try FileManager.default.createDirectory(at: bibleFolders[0], withIntermediateDirectories: true)
        _ = try bible.write(to: bibleFolders[0].appendingPathComponent(name))
    }

    /// Writes `data` at `path` under the folder and returns its URL.
    @discardableResult
    func write(_ data: Data, as path: String) throws -> URL {
        let url = folder.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
        return url
    }

    /// The fixture theme changed by `change`, written at `path`.
    func writeTheme(as path: String, _ change: (inout RVData_Template.Document) -> Void) throws -> URL {
        var document = BasicThemeFixture.document()
        change(&document)
        return try write(document.serializedData(), as: path)
    }

    func dependencies(measurer: any Measurer = fakeMeasurer, themeFile: URL? = nil,
                      readTheme: GateThemeReader? = nil) -> AppModel.Dependencies {
        let (bibleFolders, cacheFolder, store, online) = (self.bibleFolders, self.cacheFolder, self.store, self.online)
        var dependencies = AppModel.Dependencies(
            makeCatalog: {
                TranslationCatalog(proPresenterFolders: bibleFolders,
                                   cacheFolder: cacheFolder.appendingPathComponent("Bibles", isDirectory: true), store: store,
                                   online: online)
            },
            measurer: measurer,
            // Planned with the fake measurer, drawn with real fonts: the model's tests count
            // slides and marks, the renderer's tests check the drawing.
            renderer: PreviewFixtures.renderer,
            themeFile: themeFile ?? self.themeFile,
            cacheFolder: cacheFolder,
            preferences: preferences,
            exportFolder: exportFolder)
        dependencies.bibleFolders = bibleFolders
        dependencies.home = home
        dependencies.keys = appKeys
        dependencies.readTheme = { [self] (file: URL, folder: URL) throws(ProThemeFileError) -> ProThemeFile in
            reads.enter()
            defer { reads.leave() }
            defer {
                let data = try? Data(contentsOf: folder.appendingPathComponent(file.lastPathComponent))
                lock.withLock { copies.append((folder, data)) }
            }
            if let readTheme { return try readTheme.read(file, into: folder) }
            return try ProThemeFile.readCopy(of: file, into: folder)
        }
        return dependencies
    }

    /// A new model over this harness, once its first plan is applied.
    @MainActor
    func model(measurer: any Measurer = fakeMeasurer, themeFile: URL? = nil, readTheme: GateThemeReader? = nil) async -> AppModel {
        let model = AppModel(dependencies(measurer: measurer, themeFile: themeFile, readTheme: readTheme))
        await model.settled()
        return model
    }
}

extension AppModel {
    /// Pastes `text`, reads it and waits for its plan; from the workspace, by way of a new list
    /// (the list is read on Paste only).
    func read(_ text: String) async {
        if screen == .workspace { newList() }
        pasteText = text
        readList()
        await settled()
    }

    var entries: [ListEntry] { workspace.job.entries }
    var groups: [DeckGroup] { output?.deck.groups ?? [] }

    /// The verse numbers on each slide of each group.
    var runs: [[[Int]]] {
        groups.map { $0.slides.map { $0.unitIDs.map(\.verse) } }
    }
}

/// Returns once `condition` holds, waking on every change of what it reads (no polling, no timing).
@MainActor
func waitUntil(_ condition: @escaping @MainActor () -> Bool) async {
    while !condition() {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            withObservationTracking { _ = condition() } onChange: { continuation.resume() }
        }
    }
}

let red = RGBAColor(red: 1, green: 0, blue: 0, alpha: 1)
let green = RGBAColor(red: 0, green: 1, blue: 0, alpha: 1)
