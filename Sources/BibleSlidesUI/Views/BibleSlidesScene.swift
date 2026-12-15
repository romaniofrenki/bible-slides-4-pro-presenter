import AppKit
import SwiftUI

/// The app: one window over one model, and its menus. Started with `--screenshots <folder>
/// [--theme <file>] [--bibles <folder>]`, it walks its screens into pictures instead, in the background, and quits.
public struct BibleSlidesApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model: AppModel
    private let walk: ScreenshotWalk?

    public init() {
        let options: LaunchOptions
        do {
            options = try LaunchOptions(arguments: CommandLine.arguments)
        } catch {
            FileHandle.standardError.write(Data((error.message + "\n").utf8))
            exit(2)
        }
        // Dark always, like ProPresenter and the dim booth, whatever the system's setting: the
        // window, its sheets, its questions and the walk's pictures (E13).
        NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
        switch options {
        case .window:
            NSApplication.shared.setActivationPolicy(.regular)
            _model = State(initialValue: AppModel(.live()))
            walk = nil
        case .screenshots(let folder, let theme, let bibles):
            // Not a foreground app: no Dock icon, no menu bar, never takes the keyboard.
            NSApplication.shared.setActivationPolicy(.accessory)
            UserDefaults.standard.setVolatileDomain(["ApplePersistenceIgnoreState": true], forName: UserDefaults.argumentDomain)
            let online = OnlinePictures()
            let dependencies = ScreenshotWalk.dependencies(theme: theme, online: online)
            let model = AppModel(dependencies)
            _model = State(initialValue: model)
            walk = ScreenshotWalk(model: model, folder: folder, cacheFolder: dependencies.cacheFolder, online: online,
                                  madeUpBibles: bibles)
        }
    }

    public var body: some Scene {
        Window("Bible Slides", id: "main") {
            RootView()
                .environment(model)
                .environment(\.screenRegions, walk?.regions)
                .task { await walk?.run() }
        }
        // The window keeps its name (the Window menu, Mission Control), but the toolbar doesn't
        // show it: the system puts a shown title after the `.navigation` groups, not at the
        // leading edge as the new look's mockup does, and at 1000 wide its width sends `Export…`
        // into the toolbar's overflow menu.
        .windowToolbarStyle(.unified(showsTitle: false))
        .defaultSize(ScreenshotWalk.windowSize)
        .windowResizability(.contentMinSize)
        .commands { AppCommands(model: model) }
    }
}

/// One window: closing it ends the app.
private final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
