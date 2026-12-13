import SlidesCore

/// Every failure of an online service, each in its sentence with the service's name. No case holds
/// the key, a URL or the system's description of a failure (a URL could hold a key in a query).
public enum OnlineError: ExplainedError, TransientError, Equatable, Sendable {
    /// There's no key for a service that needs one.
    case noKey(service: String)
    /// The service refused the key (401).
    case badKey(service: String)
    /// No network: not connected, the host can't be found or reached, a timeout.
    case offline(service: String)
    /// Any other failure of the connection.
    case connectionFailed(service: String)
    /// The service asked the app to slow down (429).
    case rateLimited(service: String)
    /// The key may not use this translation (403, or not in the key's listing). `translation` is
    /// its name, else its ID.
    case notAvailable(service: String, translation: String)
    /// The service has no such thing (404): `what` is `translation 999`.
    case notFound(service: String, what: String)
    /// The service failed to answer (5xx after one more try, or an unexpected status: only a 5xx
    /// may pass by itself).
    case serviceFailed(service: String, status: Int)
    /// The answer couldn't be decoded; `reason` in the service's terms (`no "data"`), never the bytes.
    case unreadable(service: String, reason: String)
    /// A provider built a request for a host other than its service's own (a provider's slip).
    case notAllowedHost(service: String, host: String, allowed: String)
    /// A test tried to reach the network.
    case networkInTests

    public func sentence(themeFile: String) -> String {
        switch self {
        case let .noKey(service): "no API key for \(service): add it in the Translations sheet"
        case let .badKey(service): "\(service) doesn't accept this API key"
        case let .offline(service): "can't reach \(service): check the internet connection"
        case let .connectionFailed(service): "the connection to \(service) failed: try again"
        case let .rateLimited(service): "\(service) is asking the app to slow down: try again in a minute"
        case let .notAvailable(service, translation): "\"\(translation)\" isn't available to this \(service) API key"
        case let .notFound(service, what): "\(service) has no \(what)"
        case let .serviceFailed(service, status): "\(service) couldn't answer (error \(status))"
        case let .unreadable(service, reason): "\(service)'s answer couldn't be read: \(reason)"
        case let .notAllowedHost(_, host, allowed): "the app only talks to \(allowed), not \(host)"
        case .networkInTests: "a test tried to reach the network: use FakeTransport"
        }
    }

    /// The failures that may pass by themselves: a key added or changed, the network back, the
    /// service less busy or back up (a 5xx). The others stay until something else changes.
    public var isTransient: Bool {
        switch self {
        case .noKey, .badKey, .offline, .connectionFailed, .rateLimited: true
        case let .serviceFailed(_, status): (500...599).contains(status)
        case .notAvailable, .notFound, .unreadable, .notAllowedHost, .networkInTests: false
        }
    }
}
