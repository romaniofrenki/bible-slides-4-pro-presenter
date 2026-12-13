import Foundation
import OnlineSources
import ProPresenterFixtures
import ProPresenterFormat
@testable import SlidesCLI
import SlidesCore
import TestSupport

/// A temporary folder for one test: a made-up home folder with an empty `Documents/ProPresenter`,
/// a theme file (the fixture), a list file and an output folder, and the environment the command
/// runs in. The command never sees the real home folder. Removed by `remove()`.
final class Sandbox {
    let root: URL
    /// The temporary folders the command asked for, in order.
    private(set) var temporaryFolders: [URL] = []
    /// The command's network: answers only what a test puts in it, and records every request.
    let transport = FakeTransport()
    /// The command's environment variables: none unless a test sets them (an online key).
    var variables: [String: String] = [:]
    /// The command's online services: the test-only `PlainJSONProvider`, never YouVersion's.
    var providers: [any OnlineProvider] = [PlainJSONProvider()]

    var home: URL { root.appendingPathComponent("home") }
    var proPresenterFolder: URL { home.appendingPathComponent("Documents/ProPresenter") }
    var themeFile: URL { root.appendingPathComponent("theme/Theme") }
    var listFile: URL { root.appendingPathComponent("list.txt") }
    var outFolder: URL { root.appendingPathComponent("out") }
    var outFile: URL { outFolder.appendingPathComponent("Sunday.pro") }

    /// Verse boxes hold 2 lines of 20 characters, reference boxes 1 line of 40: line counts
    /// that the expected texts can be worked out from by hand, on any Mac.
    static let measurer = FakeMeasurer(charactersPerLine: 20, linesPerBox: 2, perBoxName: ["Reference": (40, 1)])

    init(list: String, theme: Data = BasicThemeFixture.data()) throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("SlidesCLITests-\(UUID().uuidString)")
        for folder in [proPresenterFolder, themeFile.deletingLastPathComponent(), outFolder] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        try theme.write(to: themeFile)
        try Data(list.utf8).write(to: listFile)
    }

    func remove() {
        try? FileManager.default.removeItem(at: root)
    }

    func environment(measurer: any Measurer = Sandbox.measurer,
                     installed: ProPresenterVersion.Check = .matches) -> CommandEnvironment {
        CommandEnvironment(
            home: home,
            currentDirectory: outFolder,
            makeTemporaryFolder: { [self] in
                let folder = root.appendingPathComponent("tmp-\(temporaryFolders.count + 1)")
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
                temporaryFolders.append(folder)
                return folder
            },
            installedVersion: { installed },
            measurer: measurer,
            variables: variables,
            transport: transport,
            providers: providers
        )
    }

    /// `slides-cli make <list> --theme <theme> <arguments>`.
    func make(_ arguments: [String], measurer: any Measurer = Sandbox.measurer,
              installed: ProPresenterVersion.Check = .matches) async -> CommandResult {
        await SlidesTool.run(["make", listFile.path, "--theme", themeFile.path] + arguments,
                       environment: environment(measurer: measurer, installed: installed))
    }
}
