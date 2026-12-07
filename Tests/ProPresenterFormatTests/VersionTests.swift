import Foundation
import ProPresenterFormat
import Testing

/// The target version and the installed one, found in made-up app bundles in a temporary folder.
@Suite("ProPresenterVersion")
struct VersionTests {
    private static let identifier = "com.renewedvision.propresenter"

    @Test func targetIs21_2() {
        let target = ProPresenterVersion.target

        #expect(target.major == 21 && target.minor == 2 && target.patch == 0)
        #expect(target.build == "352452646")
        #expect(target.description == "21.2")
    }

    @Test func descriptionShowsAPatch() {
        #expect(ProPresenterVersion(major: 21, minor: 2, patch: 1, build: "1").description == "21.2.1")
    }

    @Test func findsTheAppByBundleIdentifierNotByName() throws {
        let folder = try temporaryFolder()
        try makeApp("ProPresenter 14.20.03.app", in: folder, identifier: Self.identifier, version: "21.2", build: "352452646")

        let installed = ProPresenterVersion.installed(in: [folder])

        #expect(installed == ProPresenterVersion(major: 21, minor: 2, patch: 0, build: "352452646"))
    }

    @Test func ignoresOtherApps() throws {
        let folder = try temporaryFolder()
        try makeApp("ProPresenter.app", in: folder, identifier: "com.example.other", version: "30.0", build: "1")
        try makeApp("Other.app", in: folder, identifier: Self.identifier, version: "21.2", build: "2")
        try makeApp("Notes", in: folder, identifier: Self.identifier, version: "40.0", build: "3")   // not an .app

        #expect(ProPresenterVersion.installed(in: [folder]) == ProPresenterVersion(major: 21, minor: 2, patch: 0, build: "2"))
    }

    @Test func newestOfTwoInstallsWins() throws {
        let first = try temporaryFolder()
        let second = try temporaryFolder()
        try makeApp("ProPresenter.app", in: first, identifier: Self.identifier, version: "21.2", build: "352452646")
        try makeApp("ProPresenter 7.app", in: first, identifier: Self.identifier, version: "7.16.3", build: "1")
        try makeApp("ProPresenter.app", in: second, identifier: Self.identifier, version: "21.10", build: "9")

        #expect(ProPresenterVersion.installed(in: [first, second]) == ProPresenterVersion(major: 21, minor: 10, patch: 0, build: "9"))
    }

    @Test func versionsOrderNumerically() {
        let v21_2 = ProPresenterVersion(major: 21, minor: 2, patch: 0, build: "352452646")
        #expect(v21_2 < ProPresenterVersion(major: 21, minor: 10, patch: 0, build: "1"))
        #expect(v21_2 < ProPresenterVersion(major: 21, minor: 2, patch: 1, build: "1"))
        #expect(ProPresenterVersion(major: 21, minor: 2, patch: 0, build: "99") < v21_2)
    }

    @Test func noAppMeansNotInstalled() throws {
        let empty = try temporaryFolder()
        let missing = empty.appendingPathComponent("No such folder")

        #expect(ProPresenterVersion.installed(in: [empty, missing]) == nil)
        #expect(ProPresenterVersion.check(in: [empty, missing]) == .notInstalled)
    }

    @Test func differentVersionDiffers() throws {
        let folder = try temporaryFolder()
        try makeApp("ProPresenter.app", in: folder, identifier: Self.identifier, version: "22.1", build: "400000000")

        let installed = ProPresenterVersion(major: 22, minor: 1, patch: 0, build: "400000000")
        #expect(ProPresenterVersion.check(in: [folder]) == .differs(installed: installed))
    }

    @Test func sameVersionMatches() throws {
        let folder = try temporaryFolder()
        // Another build of 21.2 is still 21.2.
        try makeApp("ProPresenter.app", in: folder, identifier: Self.identifier, version: "21.2", build: "352452999")

        #expect(ProPresenterVersion.check(in: [folder]) == .matches)
    }

    @Test func unreadablePlistIsSkipped() throws {
        let folder = try temporaryFolder()
        let broken = folder.appendingPathComponent("Broken.app/Contents")
        try FileManager.default.createDirectory(at: broken, withIntermediateDirectories: true)
        try Data("not a plist".utf8).write(to: broken.appendingPathComponent("Info.plist"))
        try makeApp("NoVersion.app", in: folder, identifier: Self.identifier, version: "twenty", build: "1")
        try makeApp("ProPresenter.app", in: folder, identifier: Self.identifier, version: "21.2", build: "5")

        #expect(ProPresenterVersion.installed(in: [folder]) == ProPresenterVersion(major: 21, minor: 2, patch: 0, build: "5"))
    }

    @Test func applicationFoldersAreTheMacsOwn() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        #expect(ProPresenterVersion.applicationFolders == [
            URL(fileURLWithPath: "/Applications"), home.appendingPathComponent("Applications"),
        ])
    }

    /// Whether a ProPresenter app sits in the Mac's application folders, judged by name only.
    static let realInstallExists = ProPresenterVersion.applicationFolders.contains { folder in
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.contains { $0.hasPrefix("ProPresenter") && $0.hasSuffix(".app") }
    }

    /// E02-T03: reads the real install, read-only. Runs only where a ProPresenter app is in
    /// /Applications or ~/Applications; skips with this reason elsewhere.
    @Test(.enabled(if: realInstallExists, "no ProPresenter app in /Applications or ~/Applications (E02-T03)"))
    func readsTheRealInstall() throws {
        let installed = try #require(ProPresenterVersion.installed())
        print("Installed ProPresenter: \(installed) (build \(installed.build)); check: \(ProPresenterVersion.check())")
    }

    // MARK: - Helpers

    private func temporaryFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("VersionTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private func makeApp(_ name: String, in folder: URL, identifier: String, version: String, build: String) throws {
        let contents = folder.appendingPathComponent(name).appendingPathComponent("Contents")
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        let plist: [String: Any] = [
            "CFBundleIdentifier": identifier,
            "CFBundleShortVersionString": version,
            "CFBundleVersion": build,
        ]
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try data.write(to: contents.appendingPathComponent("Info.plist"))
    }
}
