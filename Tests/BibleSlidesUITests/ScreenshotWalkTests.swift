import BibleSlidesUI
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

    @Test func withoutAThemeItReadsTheDefaultOne() {
        #expect(ScreenshotWalk.dependencies(theme: nil).themeFile == AppModel.Dependencies.live().themeFile)
    }
}
