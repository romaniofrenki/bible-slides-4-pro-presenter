import Foundation

/// protoc from Homebrew, run on the community schema in `spikes/` (E02-T02's format gate).
/// Tests that use it are enabled only where `url` is set.
public enum Protoc {
    public enum Failure: Error, Equatable, CustomStringConvertible {
        /// No protoc here: a test that runs it without its gate on `url` fails alone.
        case notInstalled
        case exited(status: Int32)

        public var description: String {
            switch self {
            case .notInstalled: "protoc is not installed; gate the test on Protoc.url"
            case .exited(let status): "protoc exited with \(status)"
            }
        }
    }

    /// The protoc on `PATH` or in Homebrew's folders; nil where it isn't installed.
    public static let url: URL? = {
        let path = ProcessInfo.processInfo.environment["PATH"] ?? ""
        let folders = path.split(separator: ":").map(String.init) + ["/opt/homebrew/bin", "/usr/local/bin"]
        return folders
            .map { URL(fileURLWithPath: $0).appendingPathComponent("protoc") }
            .first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }()

    /// The package root: this file sits in `Sources/TestSupport/`.
    static let packageRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// `protoc --decode rv.data.Presentation` of a `.pro` file's bytes, as text.
    /// - Throws: `Failure.notInstalled` without protoc, `.exited` when it can't decode them.
    public static func decodePresentation(_ data: Data) throws -> String {
        guard let url else { throw Failure.notInstalled }
        let process = Process()
        process.executableURL = url
        process.currentDirectoryURL = packageRoot
        process.arguments = [
            "-I", "spikes/proto", "-I", "spikes/pro-generator",
            "--decode", "rv.data.Presentation", "all.proto",
        ]
        // stdin from a file, so reading stdout to the end can't deadlock on a full pipe.
        let input = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).pro")
        try data.write(to: input)
        defer { try? FileManager.default.removeItem(at: input) }
        let output = Pipe()
        process.standardInput = try FileHandle(forReadingFrom: input)
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw Failure.exited(status: process.terminationStatus) }
        return text
    }

    /// The lines of decoded text that are fields the schema doesn't know: protoc prints those by
    /// number instead of name.
    public static func unknownFieldLines(in text: String) -> [Substring] {
        text.split(separator: "\n").filter { line in
            line.drop { $0 == " " }.first?.isNumber == true
        }
    }
}
