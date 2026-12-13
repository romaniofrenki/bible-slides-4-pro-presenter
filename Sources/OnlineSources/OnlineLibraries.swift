import Foundation

/// Every online service of the app or the command line, one library each, in order: what routes
/// a translation's app ID (`youversion:111`) to its service's library, and lists every service's
/// translations by their app IDs. The catalog, the command line and the app share it.
public struct OnlineLibraries: Sendable {
    public let all: [OnlineLibrary]

    public init(_ libraries: [OnlineLibrary]) {
        all = libraries
    }

    /// One library per provider, over the same key store and transport.
    public init(providers: [any OnlineProvider], keys: any KeyStore, transport: any Transport) {
        all = providers.map { OnlineLibrary(provider: $0, keys: keys, transport: transport) }
    }

    /// The services, in order: known at once, without a listing or the network.
    public var services: [OnlineService] { all.map(\.service) }

    /// The service whose translation `id` names, by its form; nil for any other ID.
    public func service(of id: String) -> OnlineService? {
        route(id)?.library.service
    }

    /// The online translation `id` names, through its service's library, numbered by `scheme`
    /// (`OnlineService.numbering(for:scheme:)`); nil when `id` names none.
    public func load(_ id: String, scheme: String?) async throws -> OnlineTranslation? {
        guard let (library, translation) = route(id) else { return nil }
        return try await library.load(translation, scheme: scheme)
    }

    /// Each service's listing, in order, by the app's IDs, or why it failed (a cancelled listing
    /// is a failed connection: the library throws nothing but `OnlineError`s otherwise).
    public func listings() async -> [(service: OnlineService, listings: Result<[(id: String, listing: OnlineListing)], OnlineError>)] {
        var listed: [(service: OnlineService, listings: Result<[(id: String, listing: OnlineListing)], OnlineError>)] = []
        for library in all {
            let service = library.service
            do {
                listed.append((service, .success(try await library.translations().map { (service.translationID($0.id), $0) })))
            } catch let error as OnlineError {
                listed.append((service, .failure(error)))
            } catch {
                listed.append((service, .failure(.connectionFailed(service: service.name))))
            }
        }
        return listed
    }

    private func route(_ id: String) -> (library: OnlineLibrary, translation: String)? {
        for library in all {
            if let translation = library.service.translation(in: id) { return (library, translation) }
        }
        return nil
    }
}
