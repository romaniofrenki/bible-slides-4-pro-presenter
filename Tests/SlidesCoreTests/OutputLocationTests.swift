import Foundation
import SlidesCore
import Testing

/// PL-2: every path is checked against a made-up home folder in a temporary folder, which holds
/// the two per-user ProPresenter folders. Checking never writes; only the tests create folders.
@Suite("OutputLocation")
struct OutputLocationTests {
    @Test func listsTheThreeProtectedFolders() throws {
        try withHome { home in
            #expect(OutputLocation.protectedFolders(home: home).map(\.path) == [
                home.appendingPathComponent("Documents/ProPresenter").path,
                home.appendingPathComponent("Library/Application Support/RenewedVision").path,
                "/Library/Application Support/RenewedVision",
            ])
        }
    }

    @Test func refusesAFileInsideEachProtectedFolder() throws {
        try withHome { home in
            for folder in OutputLocation.protectedFolders(home: home) {
                let file = folder.appendingPathComponent("Presentations/Sunday.pro")
                #expect(throws: OutputLocation.Refusal.insideProPresenter(folder: folder.path)) {
                    try OutputLocation.check(file, home: home)
                }
            }
        }
    }

    @Test func refusesTheFolderItself() throws {
        try withHome { home in
            let folder = home.appendingPathComponent("Documents/ProPresenter")
            #expect(throws: OutputLocation.Refusal.insideProPresenter(folder: folder.path)) {
                try OutputLocation.check(folder, home: home)
            }
        }
    }

    @Test func refusesThroughASymlink() throws {
        try withHome { home in
            let link = home.appendingPathComponent("Desktop/shortcut")
            try FileManager.default.createDirectory(at: link.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.createSymbolicLink(
                at: link, withDestinationURL: home.appendingPathComponent("Library/Application Support/RenewedVision"))

            #expect(throws: OutputLocation.Refusal.self) {
                try OutputLocation.check(link.appendingPathComponent("Sunday.pro"), home: home)
            }
            // Through a link to a folder above it, too.
            let documents = home.appendingPathComponent("docs")
            try FileManager.default.createSymbolicLink(at: documents, withDestinationURL: home.appendingPathComponent("Documents"))
            #expect(throws: OutputLocation.Refusal.self) {
                try OutputLocation.check(documents.appendingPathComponent("ProPresenter/New/Sunday.pro"), home: home)
            }
        }
    }

    @Test func refusesThroughDotDot() throws {
        try withHome { home in
            let out = home.appendingPathComponent("out")
            try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            let file = URL(fileURLWithPath: out.path + "/../Documents/./ProPresenter/Sunday.pro")
            #expect(throws: OutputLocation.Refusal.self) { try OutputLocation.check(file, home: home) }
            // Through a folder that doesn't exist yet as well.
            let viaMissing = URL(fileURLWithPath: out.path + "/new/../../Documents/ProPresenter/Sunday.pro")
            #expect(throws: OutputLocation.Refusal.self) { try OutputLocation.check(viaMissing, home: home) }
        }
    }

    @Test func refusesARelativePath() throws {
        try withHome { home in
            let relative = URL(fileURLWithPath: "ProPresenter/Sunday.pro",
                               relativeTo: home.appendingPathComponent("Documents", isDirectory: true))
            #expect(throws: OutputLocation.Refusal.self) { try OutputLocation.check(relative, home: home) }
        }
    }

    @Test func refusesDifferentLetterCase() throws {
        try withHome { home in
            let file = home.appendingPathComponent("documents/PROPRESENTER/Sunday.pro")
            #expect(throws: OutputLocation.Refusal.self) { try OutputLocation.check(file, home: home) }
            let system = URL(fileURLWithPath: "/library/application support/renewedvision/x.pro")
            #expect(throws: OutputLocation.Refusal.self) { try OutputLocation.check(system, home: home) }
        }
    }

    @Test func allowsASiblingFolder() throws {
        try withHome { home in
            let sibling = home.appendingPathComponent("Documents/ProPresenter Backup")
            try FileManager.default.createDirectory(at: sibling, withIntermediateDirectories: true)
            try OutputLocation.check(sibling.appendingPathComponent("Sunday.pro"), home: home)
            try OutputLocation.check(home.appendingPathComponent("Library/Application Support/RenewedVisionX/a.pro"), home: home)
        }
    }

    @Test func allowsWhenTheFolderDoesNotExistYet() throws {
        try withHome { home in
            try OutputLocation.check(home.appendingPathComponent("out/new/deeper/Sunday.pro"), home: home)
        }
    }

    @Test func refusesWhenTheProtectedFolderDoesNotExistYet() throws {
        try withHome { home in
            try FileManager.default.removeItem(at: home.appendingPathComponent("Documents/ProPresenter"))
            #expect(throws: OutputLocation.Refusal.self) {
                try OutputLocation.check(home.appendingPathComponent("Documents/ProPresenter/a.pro"), home: home)
            }
        }
    }

    /// The same folder through another path: macOS reaches the data volume's folders also under
    /// `/System/Volumes/Data` (a firmlink, which `realpath` keeps as written), so only the
    /// folder's identity shows it is ProPresenter's.
    @Test(.enabled(if: Self.dataVolumeAlias(of: FileManager.default.temporaryDirectory) != nil,
                   "the temporary folder has no /System/Volumes/Data alias on this Mac"))
    func refusesTheSameFolderThroughTheDataVolumeAlias() throws {
        try withHome { home in
            let alias = try #require(Self.dataVolumeAlias(of: home))
            let folder = home.appendingPathComponent("Documents/ProPresenter").path
            for path in ["Documents/ProPresenter/Sunday.pro", "Documents/ProPresenter/new/deeper/Sunday.pro",
                         "Documents/ProPresenter", "DOCUMENTS/propresenter/x.pro"] {
                #expect(throws: OutputLocation.Refusal.insideProPresenter(folder: folder), "\(path)") {
                    try OutputLocation.check(alias.appendingPathComponent(path), home: home)
                }
            }
            try FileManager.default.createDirectory(at: home.appendingPathComponent("Documents/ProPresenter Backup"),
                                                    withIntermediateDirectories: true)
            try OutputLocation.check(alias.appendingPathComponent("Documents/ProPresenter Backup/Sunday.pro"), home: home)
            try OutputLocation.check(alias.appendingPathComponent("Documents/Sunday.pro"), home: home)
        }
    }

    /// The home reached through a link to a folder above it, and checked against the home as
    /// given: the link's path and the home's share no prefix.
    @Test func refusesTheSameFolderThroughALinkedParent() throws {
        try withHome { home in
            let link = FileManager.default.temporaryDirectory.appendingPathComponent("OutputLocationLink-\(UUID().uuidString)")
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: home.deletingLastPathComponent())
            defer { try? FileManager.default.removeItem(at: link) }
            let viaLink = link.appendingPathComponent(home.lastPathComponent)
            #expect(throws: OutputLocation.Refusal.self) {
                try OutputLocation.check(viaLink.appendingPathComponent("Documents/ProPresenter/Sunday.pro"), home: home)
            }
            // And the other way round: the home given through the link, the path as it is.
            #expect(throws: OutputLocation.Refusal.self) {
                try OutputLocation.check(home.appendingPathComponent("Documents/ProPresenter/Sunday.pro"), home: viaLink)
            }
            try OutputLocation.check(viaLink.appendingPathComponent("Documents/Sunday.pro"), home: home)
        }
    }

    /// `/System/Volumes/Data` + the folder's real path, when that alias exists.
    private static func dataVolumeAlias(of folder: URL) -> URL? {
        guard let real = realpath(folder.path, nil) else { return nil }
        defer { free(real) }
        let alias = URL(fileURLWithPath: "/System/Volumes/Data" + String(cString: real))
        return FileManager.default.fileExists(atPath: alias.path) ? alias : nil
    }

    /// A made-up home folder with the two per-user ProPresenter folders, removed afterwards.
    private func withHome(_ body: (URL) throws -> Void) throws {
        let home = FileManager.default.temporaryDirectory
            .appendingPathComponent("OutputLocationTests-\(UUID().uuidString)")
        for folder in ["Documents/ProPresenter", "Library/Application Support/RenewedVision"] {
            try FileManager.default.createDirectory(at: home.appendingPathComponent(folder), withIntermediateDirectories: true)
        }
        defer { try? FileManager.default.removeItem(at: home) }
        try body(home)
    }
}
