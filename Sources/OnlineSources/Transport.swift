import Foundation
import MachO

/// What sends a request and brings its answer back. The library speaks only to this, so tests
/// give it a fake. A failure of the connection is thrown as the system's error (a `URLError`);
/// the library turns it into an `OnlineError`.
public protocol Transport: Sendable {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

/// The real network: an ephemeral `URLSession` with no `URLCache`, no cookies and a 20 s timeout,
/// so the system writes nothing a service sends to disk. Inside a test process it refuses with
/// `OnlineError.networkInTests` unless `YOUVERSION_LIVE=1`, so the default suite can't reach the
/// network even by mistake.
public struct URLSessionTransport: Transport {
    let session: URLSession
    /// Whether `send` refuses: in a test process, without the live tests' switch.
    let refusesNetwork: Bool

    /// `environment`: where the live tests' switch is read (the process's by default).
    /// `inTestProcess`: whether this process runs tests (found out by default).
    public init(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        inTestProcess: Bool = URLSessionTransport.isTestProcess
    ) {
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
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        return (data, response)
    }

    /// Whether XCTest or Swift Testing is loaded into this process.
    public static let isTestProcess: Bool = {
        if NSClassFromString("XCTestCase") != nil { return true }
        return (0..<_dyld_image_count()).contains { index in
            guard let name = _dyld_get_image_name(index) else { return false }
            let path = String(cString: name)
            return path.contains("/XCTest.framework/") || path.contains("/Testing.framework/")
        }
    }()
}
