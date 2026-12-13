import Foundation
import ProPresenterFixtures
import ProPresenterFormat
import ProPresenterSchema
import Testing

/// The built `slides-cli` run as a process, end to end, on this Mac: its real home folder (only
/// read: the theme is passed with --theme), TextKit, and the installed ProPresenter (only read).
/// It writes into a temporary folder only.
@Suite("slides-cli binary")
struct BinaryTests {
    @Test func makesAPresentationEndToEnd() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35\n1 Фес 5:16-17\nНечто 1:1")
        defer { sandbox.remove() }

        let process = Process()
        process.executableURL = try Self.binary()
        // Relative paths, from the sandbox's root.
        process.arguments = ["make", "list.txt", "-o", "out/Sunday.pro", "--theme", "theme/Theme"]
        process.currentDirectoryURL = sandbox.root
        // The child isn't a test process, so the transport's guard wouldn't stop it: it gets no
        // online key, and no test gives it an online ID.
        process.environment = ProcessInfo.processInfo.environment.filter { !$0.key.hasSuffix("_API_KEY") && !$0.key.hasSuffix("_API") }
        let stdout = Pipe()
        process.standardOutput = stdout
        process.standardError = Pipe()
        try process.run()
        let printed = String(decoding: stdout.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()

        #expect(process.terminationStatus == 1)
        let lines = printed.split(separator: "\n").map(String.init)
        #expect(lines.first?.hasPrefix("writes for ProPresenter \(ProPresenterVersion.target)") == true)
        #expect(lines.contains("1. Ин 11:35 → Иоанна 11:35, 1 slide"))
        #expect(lines.contains("3. Нечто 1:1 → not read: no book called \"Нечто\""))
        #expect(lines.last?.hasPrefix("wrote Sunday.pro: 2 groups, ") == true)
        let data = try Data(contentsOf: sandbox.outFile)
        #expect(ProPresentationFile.issues(in: data, themeFile: try ProThemeFile(data: BasicThemeFixture.data())).isEmpty)
        #expect(try RVData_Presentation(serializedBytes: data).cueGroups.map(\.group.name)
                == ["Иоанна 11:35", "1 Фессалоникийцам 5:16-17"])
    }

    /// Without its resource bundles next to it, the tool says what is missing instead of crashing.
    @Test func withoutItsResourcesSaysWhatIsMissing() async throws {
        let sandbox = try Sandbox(list: "Ин 11:35")
        defer { sandbox.remove() }
        let alone = sandbox.root.appendingPathComponent("alone/slides-cli")
        try FileManager.default.createDirectory(at: alone.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: try Self.binary(), to: alone)

        let process = Process()
        process.executableURL = alone
        process.arguments = ["make", "list.txt", "-o", "out/Sunday.pro", "--theme", "theme/Theme"]
        process.currentDirectoryURL = sandbox.root
        process.environment = [:]
        let stderr = Pipe()
        process.standardOutput = Pipe()
        process.standardError = stderr
        try process.run()
        let printed = String(decoding: stderr.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()

        #expect(process.terminationStatus == 2, "\(printed)")
        #expect(printed.hasPrefix("error: the tool's resources are missing: no BibleVersesForProPresenter_SlidesCore.bundle in "),
                "\(printed)")
        #expect(printed.contains(alone.deletingLastPathComponent().lastPathComponent))
        #expect(printed.hasSuffix("; keep the .bundle folders next to slides-cli\n"), "\(printed)")
        #expect(!FileManager.default.fileExists(atPath: sandbox.outFile.path))
    }

    /// `slides-cli` next to this test bundle in the build's products folder: the test target
    /// depends on it, so it is built first.
    private static func binary() throws -> URL {
        var info = Dl_info()
        guard dladdr(#dsohandle, &info) != 0, let path = info.dli_fname else {
            throw CocoaError(.fileNoSuchFile)
        }
        var folder = URL(fileURLWithPath: String(cString: path)).deletingLastPathComponent()
        while folder.pathExtension != "xctest", folder.path != "/" {
            folder = folder.deletingLastPathComponent()
        }
        let binary = folder.deletingLastPathComponent().appendingPathComponent("slides-cli")
        try #require(FileManager.default.isExecutableFile(atPath: binary.path), "no built slides-cli at \(binary.path)")
        return binary
    }
}
