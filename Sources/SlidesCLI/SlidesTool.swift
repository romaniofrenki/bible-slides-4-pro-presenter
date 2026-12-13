import Foundation
import OnlineSources
import ProPresenterFormat
import SlidesCore

/// What a command prints and how it ends.
public struct CommandResult: Equatable, Sendable {
    /// 0: everything went through; 1: written, but some entries gave no slides; 2: nothing written.
    public var exitCode: Int32
    public var stdout: String
    public var stderr: String

    public init(exitCode: Int32, stdout: String, stderr: String) {
        self.exitCode = exitCode
        self.stdout = stdout
        self.stderr = stderr
    }
}

/// Everything a command takes from the Mac it runs on, so tests can run it with a made-up home
/// folder, their own temporary folders, a fixed installed version, a fake measurer, their own
/// variables, a fake network and their own online services.
public struct CommandEnvironment {
    /// The home folder: where ProPresenter's folders and the default theme are.
    public var home: URL
    /// Relative paths on the command line start here.
    public var currentDirectory: URL
    /// A new, empty folder; the command removes it when done.
    public var makeTemporaryFolder: () throws -> URL
    public var installedVersion: () -> ProPresenterVersion.Check
    public var measurer: any Measurer
    /// The environment variables: where an online service's key is read (`YOUVERSION_API_KEY`).
    public var variables: [String: String]
    /// What reaches an online service.
    public var transport: any Transport
    /// The online services `make` and `online` know, one library each.
    public var providers: [any OnlineProvider]

    public init(home: URL, currentDirectory: URL, makeTemporaryFolder: @escaping () throws -> URL,
                installedVersion: @escaping () -> ProPresenterVersion.Check, measurer: any Measurer,
                variables: [String: String], transport: any Transport,
                providers: [any OnlineProvider] = OnlineProviders.all) {
        self.home = home
        self.currentDirectory = currentDirectory
        self.makeTemporaryFolder = makeTemporaryFolder
        self.installedVersion = installedVersion
        self.measurer = measurer
        self.variables = variables
        self.transport = transport
        self.providers = providers
    }

    /// This Mac: the user's home, the process's current folder, the system's temporary folder,
    /// the installed ProPresenter, TextKit, the process's variables, the network and the app's
    /// online services.
    public static var live: CommandEnvironment {
        CommandEnvironment(
            home: FileManager.default.homeDirectoryForCurrentUser,
            currentDirectory: URL(fileURLWithPath: FileManager.default.currentDirectoryPath),
            makeTemporaryFolder: {
                let folder = FileManager.default.temporaryDirectory.appendingPathComponent("slides-cli-\(UUID().uuidString)")
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
                return folder
            },
            installedVersion: { ProPresenterVersion.check() },
            measurer: TextKitMeasurer(),
            variables: ProcessInfo.processInfo.environment,
            transport: URLSessionTransport()
        )
    }

    /// A path from the command line: absolute, or from the current folder.
    func url(for path: String) -> URL {
        path.hasPrefix("/") ? URL(fileURLWithPath: path) : currentDirectory.appendingPathComponent(path)
    }
}

/// `slides-cli`: picks the command named by the first argument.
public enum SlidesTool {
    /// Every command's usage, one per line.
    static let usage = [MakeArguments.usage, OnlineCommand.usage, FitCheckCommand.usage].joined(separator: "\n")

    /// `arguments`: the command line without the program's name.
    public static func run(_ arguments: [String], environment: CommandEnvironment) async -> CommandResult {
        let rest = Array(arguments.dropFirst())
        return switch arguments.first {
        case "make": await MakeCommand.run(arguments: rest, environment: environment)
        case "online": await OnlineCommand.run(arguments: rest, environment: environment)
        case "fit-check": FitCheckCommand.run(arguments: rest, environment: environment)
        case nil: .usageError("no command given", usage: usage)
        case let command?: .usageError("unknown command \(command)", usage: usage)
        }
    }
}

extension CommandResult {
    /// Nothing done: the message on standard error.
    static func failure(_ message: String, stdout: String = "") -> CommandResult {
        CommandResult(exitCode: 2, stdout: stdout, stderr: "error: \(message)\n")
    }

    /// Nothing done: the message and the command's usage on standard error.
    static func usageError(_ message: String, usage: String) -> CommandResult {
        failure("\(message)\n\(usage)")
    }
}
