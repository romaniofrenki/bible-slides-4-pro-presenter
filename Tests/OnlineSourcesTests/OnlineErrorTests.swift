import OnlineSources
import SlidesCore
import Testing

@Suite struct OnlineErrorTests {
    private func said(_ error: OnlineError) -> String { Explanation.sentence(of: error, themeFile: "") }

    @Test func eachCaseSaysItselfInOneSentence() {
        let service = "YouVersion"
        #expect(said(.noKey(service: service)) == "no API key for YouVersion: add it in the Translations sheet")
        #expect(said(.badKey(service: service)) == "YouVersion doesn't accept this API key")
        #expect(said(.offline(service: service)) == "can't reach YouVersion: check the internet connection")
        #expect(said(.connectionFailed(service: service)) == "the connection to YouVersion failed: try again")
        #expect(said(.rateLimited(service: service))
            == "YouVersion is asking the app to slow down: try again in a minute")
        #expect(said(.notAvailable(service: service, translation: "New International Version"))
            == "\"New International Version\" isn't available to this YouVersion API key")
        #expect(said(.notFound(service: service, what: "translation 999")) == "YouVersion has no translation 999")
        #expect(said(.serviceFailed(service: service, status: 503)) == "YouVersion couldn't answer (error 503)")
        #expect(said(.unreadable(service: service, reason: "no \"data\""))
            == "YouVersion's answer couldn't be read: no \"data\"")
        #expect(said(.notAllowedHost(service: service, host: "example.com", allowed: "api.youversion.com"))
            == "the app only talks to api.youversion.com, not example.com")
        #expect(said(.networkInTests) == "a test tried to reach the network: use FakeTransport")
    }

    @Test func exactlyTheFailuresThatMayPassAreTransient() {
        let transient: [OnlineError] = [
            .noKey(service: "S"), .badKey(service: "S"), .offline(service: "S"),
            .connectionFailed(service: "S"), .rateLimited(service: "S"), .serviceFailed(service: "S", status: 500),
            .serviceFailed(service: "S", status: 599),
        ]
        let lasting: [OnlineError] = [
            .notAvailable(service: "S", translation: "T"), .notFound(service: "S", what: "translation 1"),
            .unreadable(service: "S", reason: "r"), .notAllowedHost(service: "S", host: "h", allowed: "a"),
            .networkInTests, .serviceFailed(service: "S", status: 400), .serviceFailed(service: "S", status: 422),
            .serviceFailed(service: "S", status: 302),
        ]
        for error in transient { #expect(Explanation.isTransient(error), "\(error)") }
        for error in lasting { #expect(!Explanation.isTransient(error), "\(error)") }
        #expect(Explanation.isTransient(TextFetchError(translationID: "s:1", underlying: OnlineError.offline(service: "S"))))
    }
}
