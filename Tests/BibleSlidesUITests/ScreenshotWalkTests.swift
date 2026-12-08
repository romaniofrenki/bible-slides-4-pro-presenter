@testable import BibleSlidesUI
import Foundation
import Testing

/// What the screenshot walk runs on: nothing it does may outlive it or reach the user's files.
@MainActor
struct ScreenshotWalkTests {
    @Test func itRemembersSettingsOnlyInMemoryAndCachesInATemporaryFolder() throws {
        let theme = URL(fileURLWithPath: "/nowhere/Theme")
        let dependencies = ScreenshotWalk.dependencies(theme: theme)
        #expect(dependencies.themeFile == theme)
        #expect(dependencies.preferences !== UserDefaults.standard)
        let temporary = FileManager.default.temporaryDirectory.standardizedFileURL.path
        #expect(dependencies.cacheFolder.standardizedFileURL.path.hasPrefix(temporary))

        let key = "BibleSlidesScreenshotWalkTests.\(UUID().uuidString)"
        dependencies.preferences.set("joinIfFits", forKey: key)
        dependencies.preferences.set(true, forKey: key + ".on")
        #expect(dependencies.preferences.object(forKey: key) as? String == "joinIfFits")
        #expect(dependencies.preferences.object(forKey: key + ".on") as? Bool == true)
        #expect(UserDefaults.standard.object(forKey: key) == nil)
        #expect(UserDefaults.standard.object(forKey: key + ".on") == nil)
        #expect(ScreenshotWalk.dependencies(theme: nil).preferences.object(forKey: key) == nil)
    }

    /// Building the real catalog tidies the app's own cache folder, so only the running app may do
    /// it: `live()` reads and writes nothing, and the catalog is built when the model starts.
    /// Planted in a made-up cache folder, never the real one.
    @Test func liveBuildsNoCatalogUntilTheModelStarts() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("BibleSlidesLive-" + UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let caches = root.appendingPathComponent("Caches", isDirectory: true)
        let leftover = caches.appendingPathComponent("app.bibleslides.BibleSlides/Bibles/bibles/\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: leftover, withIntermediateDirectories: true)

        let dependencies = AppModel.Dependencies.live(home: root.appendingPathComponent("home", isDirectory: true), caches: caches)
        #expect(FileManager.default.fileExists(atPath: leftover.path), "live() touched the cache folder")
        _ = dependencies.makeCatalog()
        #expect(!FileManager.default.fileExists(atPath: leftover.path), "the catalog the model builds tidies the cache")
    }

    /// The walk's catalog is over the walk's own temporary folders: it tidies the walk's cache,
    /// and its ProPresenter folders are inside it.
    @Test func theWalksCatalogIsOverTemporaryFoldersOnly() throws {
        let dependencies = ScreenshotWalk.dependencies(theme: nil)
        let temporary = FileManager.default.temporaryDirectory.standardizedFileURL.path
        let leftover = dependencies.cacheFolder.appendingPathComponent("Bibles/bibles/\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: leftover, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dependencies.cacheFolder) }

        _ = dependencies.makeCatalog()
        #expect(!FileManager.default.fileExists(atPath: leftover.path))
        #expect(dependencies.bibleFolders.allSatisfy { $0.standardizedFileURL.path.hasPrefix(temporary) })
        #expect(dependencies.translationsProblem == nil)
    }

    /// Pictures 50 to 52 need the made-up Bibles: without `--bibles`, or with a file missing from
    /// it, the walk fails instead of showing an empty ProPresenter section.
    @Test func aMadeUpBibleThatIsMissingFailsTheWalk() async throws {
        let harness = try Harness()
        let model = await harness.model()
        let shots = harness.folder.appendingPathComponent("shots", isDirectory: true)
        let without = ScreenshotWalk(model: model, folder: shots, cacheFolder: harness.cacheFolder)
        #expect(throws: ScreenshotWalk.Failure.self) { try without.installMadeUpBible("readable") }

        let bibles = harness.folder.appendingPathComponent("bibles", isDirectory: true)
        try FileManager.default.createDirectory(at: bibles, withIntermediateDirectories: true)
        let empty = ScreenshotWalk(model: model, folder: shots, cacheFolder: harness.cacheFolder, madeUpBibles: bibles)
        #expect(throws: ScreenshotWalk.Failure.self) { try empty.installMadeUpBible("readable") }

        try Data("made up".utf8).write(to: bibles.appendingPathComponent("readable.rvbible"))
        try empty.installMadeUpBible("readable")
        let copy = AppModel.Dependencies.temporaryBibleFolders(in: harness.cacheFolder)[0].appendingPathComponent("readable.rvbible")
        #expect(FileManager.default.fileExists(atPath: copy.path))
        try empty.installMadeUpBible("readable", present: false)
        #expect(!FileManager.default.fileExists(atPath: copy.path))
    }

    @Test func withoutAThemeItReadsTheDefaultOne() {
        #expect(ScreenshotWalk.dependencies(theme: nil).themeFile == AppModel.Dependencies.live().themeFile)
    }
}
