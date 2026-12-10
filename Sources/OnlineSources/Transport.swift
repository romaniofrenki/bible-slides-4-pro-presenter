import Foundation
import MachO

/// What sends a request and brings its answer back. The library speaks only to this, so tests
/// give it a fake. A failure of the connection is thrown as the system's error (a `URLError`);
/// the library turns it into an `OnlineError`.
public protocol Transport: Sendable {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

/// The real network: an ephemeral `URLSession` with no `URLCache`, no cookies and a 20 s timeout,
/// so the system writes nothing a service sends to disk. It follows no redirect: a followed one
/// would carry the key's header to a host the library never checked, so the 3xx comes back as the
/// answer. Inside a test process it refuses with
/// `OnlineError.networkInTests` unless `YOUVERSION_LIVE=1`, so the default suite can't reach the
/// network even by mistake.
public struct URLSessionTransport: Transport {
    let session: URLSession
    /// Whether `send` refuses: in a test process, without the live tests' switch.
    let refusesNetwork: Bool

    public init() {
        self.init(environment: ProcessInfo.processInfo.environment, inTestProcess: Self.isTestProcess)
    }

    /// `environment`: where the live tests' switch is read. `inTestProcess`: whether this process
    /// runs tests. Internal, so that nothing outside the target can lift the guard.
    init(environment: [String: String], inTestProcess: Bool = URLSessionTransport.isTestProcess) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        configuration.urlCredentialStorage = nil
        configuration.timeoutIntervalForRequest = 20
        session = URLSession(configuration: configuration)
        refusesNetwork = inTestProcess && environment["YOUVERSION_LIVE"] != "1"
    }

    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        if refusesNetwork { throw OnlineError.networkInTests }
        let (data, response) = try await session.data(for: request, delegate: NoRedirects())
        guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        return (data, response)
    }

    /// Whether XCTest or Swift Testing is loaded into this process.
    static let isTestProcess: Bool = {
        if NSClassFromString("XCTestCase") != nil { return true }
        return (0..<_dyld_image_count()).contains { index in
            guard let name = _dyld_get_image_name(index) else { return false }
            let path = String(cString: name)
            return path.contains("/XCTest.framework/") || path.contains("/Testing.framework/")
        }
    }()
}

/// Answers every redirect with none, so the redirecting response is the answer.
final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest
    ) async -> URLRequest? { nil }
}
