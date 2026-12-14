import Foundation
import OnlineSources
import Testing
import TestSupport

/// The built `scramble-keys`, run as `make-app.sh` runs it: the keys on its standard input, one
/// `<service ID>=<key>` a line, the file's path its argument. Every key is made up.
@Suite("scramble-keys binary")
struct ScrambleKeysToolTests {
    private let stub = OnlineService(id: "stub", name: "Stub", host: "api.example.org", needsKey: true,
                                     languages: ["en"], numberings: [:])
    private let other = OnlineService(id: "other", name: "Other", host: "api.example.org", needsKey: true,
                                      languages: ["en"], numberings: [:])

    @Test func writesTheKeysOnItsInputScrambled() throws {
        let folder = try TemporaryFolder()
        let file = folder.url.appendingPathComponent(BuiltInKeyStore.fileName)
        let run = try Self.run(input: "stub=made-up-key-1\nother=made-up=key-2\n\n", output: file)
        #expect(run.status == 0, "\(run.stderr)")
        #expect(run.stdout.isEmpty && run.stderr.isEmpty, "it says nothing, so it shows no key")
        let data = try Data(contentsOf: file)
        #expect(data.range(of: Data("made-up-key-1".utf8)) == nil)
        let keys = BuiltInKeyStore(bundle: try #require(Bundle(url: folder.url)))
        #expect(keys.key(for: stub) == "made-up-key-1")
        #expect(keys.key(for: other) == "made-up=key-2", "only the first = parts the ID from the key")
    }

    /// A line that isn't `<ID>=<key>`, or no key at all: an error naming the line's number, never
    /// its text, and no file.
    @Test func refusesALineWithoutAKeyAndWritesNothing() throws {
        let folder = try TemporaryFolder()
        let file = folder.url.appendingPathComponent(BuiltInKeyStore.fileName)
        for input in ["made-up-key-without-id\n", "stub=\n", "=made-up-key\n", ""] {
            let run = try Self.run(input: input, output: file)
            #expect(run.status != 0, "\(input)")
            #expect(!run.stderr.contains("made-up-key"), "\(run.stderr)")
            #expect(!FileManager.default.fileExists(atPath: file.path))
        }
    }

    private static func run(input: String, output: URL) throws -> (status: Int32, stdout: String, stderr: String) {
        let process = Process()
        process.executableURL = try binary()
        process.arguments = [output.path]
        let stdin = Pipe()
        let stdout = Pipe()
        let stderr = Pipe()
        process.standardInput = stdin
        process.standardOutput = stdout
        process.standardError = stderr
        try process.run()
        stdin.fileHandleForWriting.write(Data(input.utf8))
        try stdin.fileHandleForWriting.close()
        let out = String(decoding: stdout.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        let err = String(decoding: stderr.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        return (process.terminationStatus, out, err)
    }

    /// `scramble-keys` next to this test bundle in the build's products folder: the test target
    /// depends on it, so it is built first.
    private static func binary() throws -> URL {
        var info = Dl_info()
        guard dladdr(#dsohandle, &info) != 0, let path = info.dli_fname else { throw CocoaError(.fileNoSuchFile) }
        var folder = URL(fileURLWithPath: String(cString: path)).deletingLastPathComponent()
        while folder.pathExtension != "xctest", folder.path != "/" {
            folder = folder.deletingLastPathComponent()
        }
        let binary = folder.deletingLastPathComponent().appendingPathComponent("scramble-keys")
        try #require(FileManager.default.isExecutableFile(atPath: binary.path), "no built scramble-keys at \(binary.path)")
        return binary
    }
}
