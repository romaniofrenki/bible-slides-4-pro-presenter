import Foundation
import OnlineSources

/// A transport for tests: answers from a table of path and query (`/v1/bibles?page=2`, the query
/// as written, not percent-encoded) to an answer or a failure, records every request it is sent,
/// and fails on a request it has no answer for. Never touches the network.
public final class FakeTransport: Transport, @unchecked Sendable {
    /// A request the table has no answer for.
    public struct Unanswered: Error, Equatable {
        public var pathAndQuery: String

        public init(pathAndQuery: String) {
            self.pathAndQuery = pathAndQuery
        }
    }

    private enum Reply {
        case answer(status: Int, headers: [String: String], body: Data)
        case failure(any Error)
    }

    private let lock = NSLock()
    private var table: [String: Reply] = [:]
    private var sent: [URLRequest] = []

    public init() {}

    /// Answers `pathAndQuery` with this status, headers and body from now on.
    public func answer(_ pathAndQuery: String, status: Int = 200, headers: [String: String] = [:], body: String = "") {
        answer(pathAndQuery, status: status, headers: headers, data: Data(body.utf8))
    }

    public func answer(_ pathAndQuery: String, status: Int = 200, headers: [String: String] = [:], data: Data) {
        lock.withLock { table[pathAndQuery] = .answer(status: status, headers: headers, body: data) }
    }

    /// Throws `error` for `pathAndQuery` from now on, as a failed connection does.
    public func fail(_ pathAndQuery: String, with error: any Error) {
        lock.withLock { table[pathAndQuery] = .failure(error) }
    }

    /// Every request sent, in order, answered or not.
    public var requests: [URLRequest] { lock.withLock { sent } }

    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let key = Self.pathAndQuery(of: request)
        let reply = lock.withLock {
            sent.append(request)
            return table[key]
        }
        switch reply {
        case let .answer(status, headers, body):
            let url = request.url ?? URL(string: "about:blank")!
            return (body, HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!)
        case let .failure(error):
            throw error
        case nil:
            throw Unanswered(pathAndQuery: key)
        }
    }

    private static func pathAndQuery(of request: URLRequest) -> String {
        guard let url = request.url, let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return ""
        }
        return components.path + (components.query.map { "?" + $0 } ?? "")
    }
}
