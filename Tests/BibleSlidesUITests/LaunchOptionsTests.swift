import BibleSlidesUI
import Foundation
import Testing

/// How the app reads its command line: a plain launch, or `--screenshots <folder> [--theme <file>]`.
struct LaunchOptionsTests {
    @Test func aPlainLaunchIsTheWindow() throws {
        #expect(try LaunchOptions(arguments: ["BibleSlides"]) == .window)
    }

    /// LaunchServices and Xcode add arguments of their own; they are not the app's.
    @Test func argumentsThatAreNotTheAppsAreIgnored() throws {
        let arguments = ["BibleSlides", "-psn_0_12345", "-NSDocumentRevisionsDebugMode", "YES"]
        #expect(try LaunchOptions(arguments: arguments) == .window)
    }

    @Test func screenshotsTakeAFolderAndMaybeATheme() throws {
        #expect(try LaunchOptions(arguments: ["BibleSlides", "--screenshots", "shots"])
                == .screenshots(folder: URL(fileURLWithPath: "shots"), theme: nil))
        #expect(try LaunchOptions(arguments: ["BibleSlides", "--theme", "/t/Theme", "--screenshots", "/s"])
                == .screenshots(folder: URL(fileURLWithPath: "/s"), theme: URL(fileURLWithPath: "/t/Theme")))
    }

    @Test func aMissingValueIsRefusedWithTheUsage() {
        #expect(throws: LaunchOptions.Refusal.self) { try LaunchOptions(arguments: ["BibleSlides", "--screenshots"]) }
        #expect(throws: LaunchOptions.Refusal.self) {
            try LaunchOptions(arguments: ["BibleSlides", "--screenshots", "/s", "--theme"])
        }
        do throws(LaunchOptions.Refusal) {
            _ = try LaunchOptions(arguments: ["BibleSlides", "--screenshots"])
        } catch {
            #expect(error.message == "usage: BibleSlides [--screenshots <folder> [--theme <file>]]")
        }
    }

    /// `--theme` alone means nothing to the window: the theme is chosen in the app.
    @Test func aThemeWithoutScreenshotsIsRefused() {
        #expect(throws: LaunchOptions.Refusal.self) { try LaunchOptions(arguments: ["BibleSlides", "--theme", "/t"]) }
    }
}
