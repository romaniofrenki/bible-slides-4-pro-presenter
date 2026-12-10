import Foundation
import OnlineSources

/// A transport for tests: answers from a table of path and query (`/v1/bibles?page=2`, the query
/// as written, not percent-encoded) to an answer or a failure, records every request it is sent,
/// and fails on a request it has no answer for. A held path keeps its requests open until it is
/// released, so a test controls when they are answered, with no clock; `untilOpen` waits until
/// that many are open and `mostAtOnce` counts the most open at one time. Never touches the network.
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
    private var held: Set<String> = []
    private var holding: [String: [CheckedContinuation<Void, Never>]] = [:]
    private let open = Tally()

    public init() {}

    /// Answers `pathAndQuery` with this status, headers and body from now on.
    public func answer(_ pathAndQuery: String, status: Int = 200, headers: [String: String] = [:], body: String = "") {
        answer(pathAndQuery, status: status, headers: headers, data: Data(body.utf8))
    }

    public func answer(_ pathAndQuery: String, status: Int = 200, headers: [String: String] = [:], data: Data) {
        lock.withLock { table[pathAndQuery] = .answer(status: status, headers: headers, body: data) }
    }

    /// Answers, for every entry in the table now, the same for its path and query with `query`
    /// appended (`token=k`), as a service whose key goes in a query item is asked.
    public func answerAlso(withQuery query: String) {
        lock.withLock {
            for (key, reply) in table {
                table[key + (key.contains("?") ? "&" : "?") + query] = reply
            }
        }
    }

    /// Throws `error` for `pathAndQuery` from now on, as a failed connection does.
    public func fail(_ pathAndQuery: String, with error: any Error) {
        lock.withLock { table[pathAndQuery] = .failure(error) }
    }

    /// Keeps every request for `pathAndQuery` open from now until `release`.
    public func hold(_ pathAndQuery: String) {
        lock.withLock { _ = held.insert(pathAndQuery) }
    }

    /// Answers the held requests for `pathAndQuery` from the table as it is now, and holds no more.
    public func release(_ pathAndQuery: String) {
        let waiting = lock.withLock {
            held.remove(pathAndQuery)
            return holding.removeValue(forKey: pathAndQuery) ?? []
        }
        waiting.forEach { $0.resume() }
    }

    /// Returns once `count` requests or more are open (sent and not yet answered).
    public func untilOpen(_ count: Int) async {
        await open.until(count)
    }

    /// Every request sent, in order, answered or not.
    public var requests: [URLRequest] { lock.withLock { sent } }

    /// The most requests that were open (sent and not yet answered) at one time.
    public var mostAtOnce: Int { open.highest }

    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let key = Self.pathAndQuery(of: request)
        lock.withLock { sent.append(request) }
        open.add()
        defer { open.add(-1) }
        await withCheckedContinuation { continuation in
            let answerNow = lock.withLock {
                guard held.contains(key) else { return true }
                holding[key, default: []].append(continuation)
                return false
            }
            if answerNow { continuation.resume() }
        }
        switch lock.withLock({ table[key] }) {
        case let .answer(status, headers, body):
            let url = request.url ?? URL(string: "about:blank")!
            return (body, HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!)
        case let .failure(error):
            throw error
        case nil:
            throw Unanswered(pathAndQuery: key)
        }
    }

    /// The table's key for `request`: its path and query, as written.
    static func pathAndQuery(of request: URLRequest) -> String {
        guard let url = request.url, let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return ""
        }
        return components.path + (components.query.map { "?" + $0 } ?? "")
    }
}
