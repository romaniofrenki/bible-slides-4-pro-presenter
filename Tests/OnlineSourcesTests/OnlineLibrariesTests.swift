import Foundation
import OnlineSources
import SlidesCore
import Testing
import TestSupport

/// The app's and the command line's online services in one value: two made-up services, `plain`
/// with a key and `other` without, each over its own fake transport serving the made-up Bible.
struct OnlineLibrariesTests {
    let plainTransport = FakeTransport()
    let otherTransport = FakeTransport()
    let libraries: OnlineLibraries

    init() {
        PlainJSONFixture.serve(plainTransport)
        PlainJSONFixture.serve(otherTransport)
        let keys = MemoryKeyStore(["plain": "made-up-key"])
        libraries = OnlineLibraries([
            OnlineLibrary(provider: PlainJSONProvider(), keys: keys, transport: plainTransport),
            OnlineLibrary(provider: PlainJSONProvider(id: "other", name: "Other"), keys: keys, transport: otherTransport),
        ])
    }

    @Test func itKnowsItsServicesInOrder() {
        #expect(libraries.services.map(\.id) == ["plain", "other"])
        #expect(OnlineLibraries(providers: [PlainJSONProvider()], keys: MemoryKeyStore(), transport: FakeTransport())
            .services.map(\.id) == ["plain"])
    }

    /// `<service>:<id>` names its service's translation; any other ID none.
    @Test func itRoutesAnAppIDToItsService() {
        #expect(libraries.service(of: "plain:7")?.id == "plain")
        #expect(libraries.service(of: "other:7")?.id == "other")
        for id in ["russyn", "propresenter:Synodal", "plain:", "unknown:7", ""] {
            #expect(libraries.service(of: id) == nil, "\(id)")
        }
    }

    @Test func itLoadsATranslationThroughItsServicesLibrary() async throws {
        let translation = try #require(try await libraries.load("plain:7", scheme: "rsc"))
        #expect(translation.translation.id == "plain:7")
        #expect(translation.translation.numbering == Numbering(scheme: "rsc", corrections: []))
        #expect(plainTransport.requests.count > 0)
        #expect(otherTransport.requests.isEmpty)
        // `other` has no key: its own library says so.
        await #expect(throws: OnlineError.noKey(service: "Other")) { try await libraries.load("other:7", scheme: nil) }
        #expect(try await libraries.load("russyn", scheme: nil) == nil)
    }

    /// Every service's listing by the app's IDs, in order; a service's failure is its own.
    @Test func itListsEachServiceApart() async {
        let listed = await libraries.listings()
        #expect(listed.map(\.service.id) == ["plain", "other"])
        #expect((try? listed[0].listings.get())?.map(\.id) == ["plain:7", "plain:8", "plain:9"])
        #expect((try? listed[0].listings.get())?.first?.listing.id == "7")
        #expect(throws: OnlineError.noKey(service: "Other")) { try listed[1].listings.get() }
    }

    /// A listing cancelled under it is a failed connection of its service; the others list as ever.
    @Test func aCancelledListingIsAFailedConnection() async {
        plainTransport.fail(PlainJSONFixture.listingPath, with: CancellationError())
        let listed = await libraries.listings()
        #expect(throws: OnlineError.connectionFailed(service: "Plain")) { try listed[0].listings.get() }
        #expect(listed.map(\.service.id) == ["plain", "other"])
    }
}

/// The numbering of a listed translation, derived in one place for the catalog's choice and the
/// command line's default.
struct OnlineNumberingTests {
    let configured = Numbering(scheme: "rsc", corrections: [.init(from: "PSA 2:1", to: nil)])

    func listing(_ language: String = "en") -> OnlineListing {
        OnlineListing(id: "7", name: "Made-up Version", abbreviation: "MUV", language: language, attribution: nil)
    }

    @Test func noSchemeIsTheServicesThenTheLanguagesGuess() {
        #expect(PlainJSONProvider(numberings: ["7": configured]).service.numbering(for: listing()) == configured)
        #expect(PlainJSONProvider().service.numbering(for: listing()) == .guessed(language: "en"))
        #expect(PlainJSONProvider().service.numbering(for: listing("ru")).scheme == "rsc")
    }

    /// A chosen scheme keeps the service's corrections only when it is the service's own scheme.
    @Test func aChosenSchemeKeepsTheServicesCorrectionsOnlyForItsScheme() {
        let service = PlainJSONProvider(numberings: ["7": configured]).service
        #expect(service.numbering(for: listing(), scheme: "rsc") == configured)
        #expect(service.numbering(for: listing(), scheme: "eng") == Numbering(scheme: "eng", corrections: []))
        #expect(PlainJSONProvider().service.numbering(for: listing(), scheme: "rsc") == Numbering(scheme: "rsc", corrections: []))
    }
}
