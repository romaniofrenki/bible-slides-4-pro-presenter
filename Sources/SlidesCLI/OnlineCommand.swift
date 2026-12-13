import OnlineSources
import SlidesCore

/// A command's online services: one library for each of the environment's providers
/// (`OnlineProviders.all` on this Mac), its key read from the command's variables
/// (`EnvironmentKeyStore`: `YOUVERSION_API_KEY`, else `YOUVERSION_API`; never the Keychain), its
/// requests sent through the command's transport. Made once per run, so
/// the arguments of one run share a library's cache. A missing key is said the command line's way:
/// which variable to set.
struct OnlineServices {
    private let libraries: [OnlineLibrary]

    init(_ environment: CommandEnvironment) {
        let keys = EnvironmentKeyStore(environment: environment.variables)
        libraries = environment.providers.map { OnlineLibrary(provider: $0, keys: keys, transport: environment.transport) }
    }

    /// The online translation an argument names, `<service>:<id>` with a known service, loaded
    /// with its service's numbering (the index, no text yet); nil for any other argument.
    func translation(_ argument: String) async throws -> OnlineTranslation? {
        for library in libraries {
            guard let id = library.service.translation(in: argument) else { continue }
            return try await Self.explained(library.service) { try await library.load(id, numbering: nil) }
        }
        return nil
    }

    /// Every translation each service's key may use, service by service, by the app's ID.
    func listings() async throws -> [(id: String, listing: OnlineListing)] {
        var all: [(id: String, listing: OnlineListing)] = []
        for library in libraries {
            let service = library.service
            all += try await Self.explained(service) { try await library.translations() }.map { (service.translationID($0.id), $0) }
        }
        return all
    }

    /// `body`'s result; a missing key becomes `MissingKey`, which names the variable to set.
    private static func explained<Value>(_ service: OnlineService, _ body: () async throws -> Value) async throws -> Value {
        do {
            return try await body()
        } catch OnlineError.noKey {
            throw MissingKey(service: service)
        }
    }

    /// No key for a service that needs one, as the command line says it: `no API key for
    /// YouVersion: set YOUVERSION_API_KEY` (the first of `EnvironmentKeyStore`'s two names).
    struct MissingKey: ExplainedError {
        var service: OnlineService

        func sentence(themeFile: String) -> String {
            "no API key for \(service.name): set \(EnvironmentKeyStore.variables(for: service)[0])"
        }
    }
}

/// `slides-cli online`: the translations each service's key may use, one per line: the ID to
/// give `make`, the abbreviation, the language and the name, separated by tabs.
enum OnlineCommand {
    static let usage = "usage: slides-cli online"

    static func run(arguments: [String], environment: CommandEnvironment) async -> CommandResult {
        guard arguments.isEmpty else { return .usageError("online takes no arguments", usage: usage) }
        do {
            let lines = try await OnlineServices(environment).listings().map { id, listing in
                [id, listing.abbreviation, listing.language, listing.name].joined(separator: "\t") + "\n"
            }
            return CommandResult(exitCode: 0, stdout: lines.joined(), stderr: "")
        } catch {
            return .failure(Explanation.sentence(of: error, themeFile: ""))
        }
    }
}
