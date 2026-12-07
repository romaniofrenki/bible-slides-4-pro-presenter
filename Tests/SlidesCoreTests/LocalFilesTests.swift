import Foundation
import Testing
import TestSupport

@Suite("LocalFiles")
struct LocalFilesTests {
    @Test func envWinsWhenSet() throws {
        try withTempFolder { root in
            let checkout = try makeCheckout(in: root)
            try touch(checkout.appendingPathComponent("local/data.txt"))
            let elsewhere = root.appendingPathComponent("elsewhere.txt")
            try touch(elsewhere)

            let url = LocalFiles.url(
                env: "DATA_FILE", default: "local/data.txt",
                filePath: checkout.appendingPathComponent("Tests/X/XTests.swift").path,
                environment: ["DATA_FILE": elsewhere.path]
            )

            #expect(url?.standardizedFileURL == elsewhere.standardizedFileURL)
        }
    }

    @Test func envPointingNowhereGivesNil() throws {
        try withTempFolder { root in
            let checkout = try makeCheckout(in: root)
            try touch(checkout.appendingPathComponent("local/data.txt"))

            let url = LocalFiles.url(
                env: "DATA_FILE", default: "local/data.txt",
                filePath: checkout.appendingPathComponent("Tests/X/XTests.swift").path,
                environment: ["DATA_FILE": root.appendingPathComponent("missing.txt").path]
            )

            #expect(url == nil)
        }
    }

    @Test func resolvesAgainstThePackageRoot() throws {
        try withTempFolder { root in
            let checkout = try makeCheckout(in: root)
            let data = checkout.appendingPathComponent("local/scratch/data.txt")
            try touch(data)

            let url = LocalFiles.url(
                env: "DATA_FILE", default: "local/scratch/data.txt",
                filePath: checkout.appendingPathComponent("Tests/X/Deeper/XTests.swift").path,
                environment: [:]
            )

            #expect(url?.standardizedFileURL == data.standardizedFileURL)
        }
    }

    @Test func fromAWorktreeUsesTheMainCheckout() throws {
        try withTempFolder { root in
            let checkout = try makeCheckout(in: root)
            let worktree = try makeCheckout(in: checkout.appendingPathComponent(".worktrees/E01-T01"))
            let data = checkout.appendingPathComponent("local/data.txt")
            try touch(data)

            let url = LocalFiles.url(
                env: "DATA_FILE", default: "local/data.txt",
                filePath: worktree.appendingPathComponent("Tests/X/XTests.swift").path,
                environment: [:]
            )

            #expect(url?.standardizedFileURL == data.standardizedFileURL)
        }
    }

    @Test func missingFileGivesNil() throws {
        try withTempFolder { root in
            let checkout = try makeCheckout(in: root)

            let url = LocalFiles.url(
                env: "DATA_FILE", default: "local/data.txt",
                filePath: checkout.appendingPathComponent("Tests/X/XTests.swift").path,
                environment: [:]
            )

            #expect(url == nil)
        }
    }

    // MARK: - Helpers

    private func withTempFolder(_ body: (URL) throws -> Void) throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("LocalFilesTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try body(root)
    }

    /// A folder with a Package.swift, like the repo or one of its worktrees.
    private func makeCheckout(in folder: URL) throws -> URL {
        try touch(folder.appendingPathComponent("Package.swift"))
        return folder
    }

    private func touch(_ url: URL) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try Data().write(to: url)
    }
}
