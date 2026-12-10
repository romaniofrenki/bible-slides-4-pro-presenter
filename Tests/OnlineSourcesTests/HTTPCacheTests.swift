import Foundation
@testable import OnlineSources
import Testing

/// A clock the test moves by hand.
private final class TestClock: @unchecked Sendable {
    private let lock = NSLock()
    private var time = Date(timeIntervalSinceReferenceDate: 0)
    var now: Date { lock.withLock { time } }
    func advance(_ seconds: TimeInterval) { lock.withLock { time += seconds } }
}

private let chapter = URL(string: "https://api.example.org/v1/bibles/1/passages/JHN.3")!
private let other = URL(string: "https://api.example.org/v1/bibles/1/passages/JHN.4")!

private func response(_ url: URL = chapter, status: Int = 200, cacheControl: String?) -> HTTPURLResponse {
    HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1",
                    headerFields: cacheControl.map { ["Cache-Control": $0] } ?? [:])!
}

@Suite struct HTTPCacheTests {
    private let clock = TestClock()
    private var cache: HTTPCache

    init() {
        let clock = clock
        cache = HTTPCache(now: { clock.now })
    }

    @Test mutating func anAnswerWithMaxAgeIsKeptForThatLong() {
        cache.keep(Data("text".utf8), from: response(cacheControl: "max-age=3600"), for: chapter)
        #expect(cache.answer(for: chapter) == Data("text".utf8))
        clock.advance(3599)
        #expect(cache.answer(for: chapter) == Data("text".utf8))
        clock.advance(1)
        #expect(cache.answer(for: chapter) == nil)
    }

    @Test mutating func itIsKeyedByURL() {
        cache.keep(Data("3".utf8), from: response(cacheControl: "max-age=60"), for: chapter)
        #expect(cache.answer(for: other) == nil)
        cache.keep(Data("4".utf8), from: response(other, cacheControl: "max-age=60"), for: other)
        #expect(cache.answer(for: chapter) == Data("3".utf8))
        #expect(cache.answer(for: other) == Data("4".utf8))
    }

    @Test(arguments: [
        nil, "", "public", "max-age=0", "max-age=-5", "max-age=soon", "no-store, max-age=3600",
        "max-age=3600, no-cache", "no-cache=\"Set-Cookie\", max-age=60", "NO-STORE,MAX-AGE=60",
    ])
    mutating func anAnswerIsKeptOnlyWithMaxAgeAndWithoutNoStoreOrNoCache(cacheControl: String?) {
        cache.keep(Data("text".utf8), from: response(cacheControl: cacheControl), for: chapter)
        #expect(cache.answer(for: chapter) == nil)
    }

    @Test(arguments: ["private, max-age=60", "public,max-age=60", " Max-Age=60 ", "max-age=\"60\""])
    mutating func directivesAreReadWhateverTheirCaseSpacesAndQuotes(cacheControl: String) {
        cache.keep(Data("text".utf8), from: response(cacheControl: cacheControl), for: chapter)
        #expect(cache.answer(for: chapter) == Data("text".utf8))
        clock.advance(60)
        #expect(cache.answer(for: chapter) == nil)
    }

    @Test(arguments: [301, 400, 401, 403, 404, 429, 500, 503])
    mutating func aFailedOrNonSuccessAnswerIsNeverKept(status: Int) {
        cache.keep(Data("no".utf8), from: response(status: status, cacheControl: "max-age=3600"), for: chapter)
        #expect(cache.answer(for: chapter) == nil)
    }

    @Test mutating func removeAllEmptiesItForANewKey() {
        cache.keep(Data("3".utf8), from: response(cacheControl: "max-age=60"), for: chapter)
        cache.removeAll()
        #expect(cache.answer(for: chapter) == nil)
        #expect(cache.count == 0)
    }

    @Test mutating func expiredAnswersAreDroppedWhenOneIsAdded() {
        cache.keep(Data("3".utf8), from: response(cacheControl: "max-age=10"), for: chapter)
        clock.advance(10)
        #expect(cache.count == 1)
        cache.keep(Data("4".utf8), from: response(other, cacheControl: "max-age=10"), for: other)
        #expect(cache.count == 1)
        #expect(cache.answer(for: other) == Data("4".utf8))
    }

    @Test mutating func aNewAnswerReplacesTheOneBefore() {
        cache.keep(Data("old".utf8), from: response(cacheControl: "max-age=10"), for: chapter)
        cache.keep(Data("new".utf8), from: response(cacheControl: "max-age=100"), for: chapter)
        clock.advance(50)
        #expect(cache.answer(for: chapter) == Data("new".utf8))
    }
}
