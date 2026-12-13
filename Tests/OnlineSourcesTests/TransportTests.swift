import Foundation
@testable import OnlineSources
import Testing
import TestSupport

private func request(_ url: String) -> URLRequest { URLRequest(url: URL(string: url)!) }

@Suite struct URLSessionTransportTests {
    /// Without the live switch, whatever this run's environment holds: with `YOUVERSION_LIVE=1` a
    /// full run must not send this request.
    @Test func itRefusesInATestProcess() async {
        await #expect(throws: OnlineError.networkInTests) {
            _ = try await URLSessionTransport(environment: [:]).send(request("https://api.example.org/v1/bibles"))
        }
    }

    /// The public transport reads the switch from this process's environment (nothing is sent).
    @Test func thePublicTransportReadsTheSwitchFromTheProcess() {
        let live = ProcessInfo.processInfo.environment["YOUVERSION_LIVE"] == "1"
        #expect(URLSessionTransport().refusesNetwork == !live)
    }

    @Test func itRefusesInATestProcessUnlessTheLiveSwitchIsOn() {
        #expect(URLSessionTransport.isTestProcess)
        #expect(URLSessionTransport(environment: [:]).refusesNetwork)
        #expect(URLSessionTransport(environment: ["YOUVERSION_LIVE": "0"]).refusesNetwork)
        #expect(URLSessionTransport(environment: ["YOUVERSION_LIVE": "yes"]).refusesNetwork)
        #expect(!URLSessionTransport(environment: ["YOUVERSION_LIVE": "1"]).refusesNetwork)
        #expect(!URLSessionTransport(environment: [:], inTestProcess: false).refusesNetwork)
    }

    @Test func itAnswersARedirectWithoutFollowingIt() async throws {
        // A followed redirect would carry the key header to a host the library never checked.
        let task = URLSession(configuration: .ephemeral).dataTask(with: request("https://api.example.org/a"))
        let redirect = HTTPURLResponse(
            url: URL(string: "https://api.example.org/a")!, statusCode: 302, httpVersion: nil,
            headerFields: ["Location": "https://evil.example.com/a"])!
        var key = request("https://evil.example.com/a")
        key.setValue("secret", forHTTPHeaderField: "X-YVP-App-Key")
        let followed = await NoRedirects().urlSession(
            URLSession.shared, task: task, willPerformHTTPRedirection: redirect, newRequest: key)
        #expect(followed == nil)
        task.cancel()
    }

    @Test func itKeepsNothingAndWaitsTwentySeconds() {
        let configuration = URLSessionTransport(environment: [:]).session.configuration
        #expect(configuration.urlCache == nil)
        #expect(configuration.requestCachePolicy == .reloadIgnoringLocalCacheData)
        #expect(configuration.httpCookieStorage == nil)
        #expect(!configuration.httpShouldSetCookies)
        #expect(configuration.httpCookieAcceptPolicy == .never)
        #expect(configuration.urlCredentialStorage == nil)
        #expect(configuration.timeoutIntervalForRequest == 20)
    }
}

@Suite struct FakeTransportTests {
    @Test func itAnswersFromItsTableByPathAndQuery() async throws {
        let transport = FakeTransport()
        transport.answer("/v1/bibles?language=ru&page=2", status: 200, headers: ["Cache-Control": "max-age=60"],
                         body: "{}")
        let (data, response) = try await transport.send(request("https://api.example.org/v1/bibles?language=ru&page=2"))
        #expect(String(decoding: data, as: UTF8.self) == "{}")
        #expect(response.statusCode == 200)
        #expect(response.value(forHTTPHeaderField: "cache-control") == "max-age=60")
        #expect(response.url?.absoluteString == "https://api.example.org/v1/bibles?language=ru&page=2")
    }

    @Test func itAnswersAStatusWithoutABody() async throws {
        let transport = FakeTransport()
        transport.answer("/v1/bibles/999", status: 404)
        let (data, response) = try await transport.send(request("https://api.example.org/v1/bibles/999"))
        #expect(data.isEmpty)
        #expect(response.statusCode == 404)
    }

    @Test func itRecordsEveryRequestItIsSentInOrder() async throws {
        let transport = FakeTransport()
        transport.answer("/a", body: "1")
        transport.answer("/b", body: "2")
        var second = request("https://api.example.org/b")
        second.setValue("k", forHTTPHeaderField: "Key")
        _ = try await transport.send(request("https://api.example.org/a"))
        _ = try await transport.send(second)
        _ = try? await transport.send(request("https://api.example.org/c"))
        #expect(transport.requests.map { $0.url?.path } == ["/a", "/b", "/c"])
        #expect(transport.requests[1].value(forHTTPHeaderField: "Key") == "k")
    }

    @Test(.timeLimit(.minutes(1)))
    func aHeldRequestStaysOpenUntilReleasedAndTheMostAtOnceAreCounted() async throws {
        let transport = FakeTransport()
        transport.answer("/slow", body: "1")
        transport.answer("/fast", body: "2")
        #expect(transport.mostAtOnce == 0)
        _ = try await transport.send(request("https://api.example.org/fast"))
        #expect(transport.mostAtOnce == 1)
        transport.hold("/slow")
        let held = (1...3).map { _ in Task { try await transport.send(request("https://api.example.org/slow")) } }
        await transport.untilOpen(3)
        let (fast, _) = try await transport.send(request("https://api.example.org/fast"))
        #expect(fast == Data("2".utf8))
        #expect(transport.mostAtOnce == 4)
        transport.answer("/slow", body: "after")
        transport.release("/slow")
        for request in held { #expect(try await request.value.0 == Data("after".utf8)) }
        _ = try await transport.send(request("https://api.example.org/slow"))
        #expect(transport.mostAtOnce == 4)
    }

    @Test func itFailsOnARequestItHasNoAnswerFor() async {
        let transport = FakeTransport()
        transport.answer("/a?x=1", body: "1")
        await #expect(throws: FakeTransport.Unanswered(pathAndQuery: "/a?x=2")) {
            _ = try await transport.send(request("https://api.example.org/a?x=2"))
        }
    }

    @Test func itThrowsTheFailureItIsGiven() async {
        let transport = FakeTransport()
        transport.fail("/a", with: URLError(.notConnectedToInternet))
        await #expect(throws: URLError(.notConnectedToInternet)) {
            _ = try await transport.send(request("https://api.example.org/a"))
        }
    }

    @Test func answerAlsoWithAQueryAnswersEveryEntryWithThatQueryAppended() async throws {
        let transport = FakeTransport()
        transport.answer("/a", body: "no query")
        transport.answer("/b?page=2", body: "a query")
        transport.answerAlso(withQuery: "token=k")
        let sent = { (url: String) async throws -> String in
            String(decoding: try await transport.send(request(url)).0, as: UTF8.self)
        }
        #expect(try await sent("https://api.example.org/a?token=k") == "no query")
        #expect(try await sent("https://api.example.org/b?page=2&token=k") == "a query")
        #expect(try await sent("https://api.example.org/a") == "no query")
    }

    @Test func aLaterAnswerReplacesAnEarlierOne() async throws {
        let transport = FakeTransport()
        transport.answer("/a", status: 500)
        transport.answer("/a", body: "ok")
        #expect(try await transport.send(request("https://api.example.org/a")).1.statusCode == 200)
    }
}
