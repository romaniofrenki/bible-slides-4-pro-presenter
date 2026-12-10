import Foundation

/// What makes two requests ask for the same answer: the method, URL and body (not the headers).
struct RequestID: Hashable {
    var method: String
    var url: URL?
    var body: Data?

    init(_ request: URLRequest) {
        method = request.httpMethod ?? "GET"
        url = request.url
        body = request.httpBody
    }
}

/// A service's answers kept in memory while their `Cache-Control` allows, never on disk; one per
/// library, gone when the app quits. An answer is kept only when it succeeded (2xx) and its
/// `Cache-Control` has a `max-age` above 0 and neither `no-store` nor `no-cache`, for that long.
/// Keyed by the request's method, URL and body before the key is attached, so the owner empties it
/// when the key changes (the answers depend on the key). Expired answers are dropped whenever one is added.
/// No revalidation.
struct HTTPCache {
    private struct Kept {
        var body: Data
        var until: Date
    }

    private let now: @Sendable () -> Date
    private var kept: [RequestID: Kept] = [:]

    /// `now`: the clock (a test's own in tests).
    init(now: @escaping @Sendable () -> Date = Date.init) {
        self.now = now
    }

    /// The body kept for `request`, while it is fresh.
    func answer(for request: RequestID) -> Data? {
        guard let entry = kept[request], now() < entry.until else { return nil }
        return entry.body
    }

    /// Keeps `body` for `request` when `response` allows, for as long as it allows.
    mutating func keep(_ body: Data, from response: HTTPURLResponse, for request: RequestID) {
        let time = now()
        kept = kept.filter { time < $0.value.until }
        guard (200...299).contains(response.statusCode),
              let maxAge = Self.maxAge(response.value(forHTTPHeaderField: "Cache-Control"))
        else { return }
        kept[request] = Kept(body: body, until: time + TimeInterval(maxAge))
    }

    /// Forgets every answer: the key changed.
    mutating func removeAll() {
        kept = [:]
    }

    /// How many answers are held, expired ones included (until the next `keep`).
    var count: Int { kept.count }

    /// The `max-age` in seconds when the header allows keeping the answer, else nil.
    private static func maxAge(_ cacheControl: String?) -> Int? {
        var maxAge: Int?
        for directive in (cacheControl ?? "").lowercased().split(separator: ",") {
            let parts = directive.split(separator: "=", maxSplits: 1)
            let name = parts.first?.trimmingCharacters(in: .whitespaces) ?? ""
            if name == "no-store" || name == "no-cache" { return nil }
            if name == "max-age", parts.count == 2 {
                maxAge = Int(parts[1].trimmingCharacters(in: .whitespaces).trimmingCharacters(in: ["\""]))
            }
        }
        guard let maxAge, maxAge > 0 else { return nil }
        return maxAge
    }
}
