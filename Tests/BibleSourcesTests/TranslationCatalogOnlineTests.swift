import BibleSources
import Foundation
import OnlineSources
import SlidesCore
import Testing
import TestSupport

/// A catalog with online libraries over fake transports: the made-up Bible served in the plain
/// JSON dialect, the key in memory, the store and the folders in a sandbox. No network.
private struct OnlinePlace {
    let sandbox = Sandbox()
    let transport = FakeTransport()
    let keys = MemoryKeyStore(["plain": "made-up-key"])
    var store: TranslationStore {
        try! TranslationStore(folder: sandbox.root.appendingPathComponent("Translations"), home: sandbox.root)
    }

    init(verseCounts: Bool = false) {
        PlainJSONFixture.serve(transport, verseCounts: verseCounts)
    }

    func library(_ provider: PlainJSONProvider = PlainJSONProvider(), transport: FakeTransport? = nil) -> OnlineLibrary {
        OnlineLibrary(provider: provider, keys: keys, transport: transport ?? self.transport)
    }

    func catalog(online: [OnlineLibrary]) -> TranslationCatalog {
        TranslationCatalog(proPresenterFolders: [sandbox.installed], cacheFolder: sandbox.cache, store: store, online: online)
    }

    func catalog(_ provider: PlainJSONProvider = PlainJSONProvider()) -> TranslationCatalog {
        catalog(online: [library(provider)])
    }
}

/// Romans' doxology, as a service's configuration may correct it.
private let doxology = Numbering.Correction(from: "ROM 16:25-27", to: "ROM 14:24-26")

struct TranslationCatalogOnlineTests {
    // MARK: - The group

    @Test func theOnlineGroupIsEachLibrarysTranslationsByName() async throws {
        let place = OnlinePlace()
        let provider = PlainJSONProvider(numberings: ["8": Numbering(scheme: "rsc", corrections: [])])
        let catalog = place.catalog(provider)

        let listed = await catalog.onlineEntries()

        let online = listed.entries
        #expect(online.map(\.id) == ["plain:7", "plain:8", "plain:9"])
        #expect(online.allSatisfy { $0.group == .online })
        #expect(online.map(\.name) == ["Made-up Version", "Second Made-up", "Third Made-up"])
        #expect(online.map(\.shortName) == ["MUV", "SMU", "TMU"])
        #expect(online.map(\.language) == ["en", "en", "en"])
        #expect(online.map(\.scheme) == ["eng", "rsc", "eng"], "the guess, else the service's numbering")
        #expect(online.allSatisfy { $0.schemeCanChange && $0.state == .available && $0.notes.isEmpty })
        #expect(online.map(\.attribution) == ["© Made-up Society. Invented words only.", nil, "© Nobody"])
        #expect(listed.problems.isEmpty)
    }

    /// Two services' translations are one group, by name.
    @Test func twoServicesTranslationsAreSortedTogether() async {
        let place = OnlinePlace()
        let other = FakeTransport()
        other.answer(PlainJSONFixture.listingPath, body: PlainJSONFixture.page(
            [OnlineListing(id: "1", name: "Prima", abbreviation: "PRI", language: "en", attribution: nil)], cursor: nil
        ))
        let otherService = PlainJSONProvider(id: "other", name: "Other")
        place.keys.setKey("other-key", for: otherService.service)
        let catalog = place.catalog(online: [place.library(otherService, transport: other), place.library()])

        #expect(await catalog.onlineEntries().entries.map(\.id) == ["plain:7", "other:1", "plain:8", "plain:9"])
    }

    /// SRC-6: the translations on the Mac are listed without the network; the online group apart.
    @Test func theOtherGroupsAreListedWithoutAskingALibrary() async throws {
        let place = OnlinePlace()
        try place.store.keep(madeUpTranslation())
        let without = await place.catalog(online: []).entries()

        let entries = await place.catalog().entries()

        #expect(entries == without)
        #expect(entries.map(\.id) == ["kjv", "russyn", "made-up"])
        #expect(entries.allSatisfy { $0.attribution == nil })
        #expect(place.transport.requests.isEmpty)
    }

    /// The services the catalog has a library for, known at once (the Translations sheet's key row).
    @Test func theOnlineServicesAreTheLibraries() {
        let place = OnlinePlace()
        let other = PlainJSONProvider(id: "other", name: "Other")
        #expect(place.catalog(online: [place.library(other), place.library()]).onlineServices.map(\.id) == ["other", "plain"])
        #expect(place.catalog(online: []).onlineServices.isEmpty)
    }

    @Test func withNoKeyTheGroupIsEmptyAndItsErrorIsAProblem() async {
        let place = OnlinePlace()
        place.keys.setKey(nil, for: PlainJSONProvider().service)
        let listed = await place.catalog().onlineEntries()

        #expect(listed.entries.isEmpty)
        #expect(listed.problems == ["plain": .noKey(service: "Plain")])
        #expect(place.transport.requests.isEmpty)
    }

    @Test func offlineTheGroupIsEmptyAndTheOthersAreListed() async {
        let place = OnlinePlace()
        place.transport.fail(PlainJSONFixture.listingPath, with: URLError(.notConnectedToInternet))
        let catalog = place.catalog()

        let listed = await catalog.onlineEntries()

        #expect(listed.entries.isEmpty)
        #expect(listed.problems == ["plain": .offline(service: "Plain")])
        #expect(await catalog.entries().map(\.id) == ["kjv", "russyn"])
    }

    /// One library's listing fails: the other's translations are still listed.
    @Test func aListingThatFailsGivesNoEntriesOnlyForItsService() async {
        let place = OnlinePlace()
        let failing = FakeTransport()
        failing.answer(PlainJSONFixture.listingPath, status: 401)
        place.keys.setKey("other-key", for: PlainJSONProvider(id: "other", name: "Other").service)
        let catalog = place.catalog(online: [
            place.library(PlainJSONProvider(id: "other", name: "Other"), transport: failing), place.library(),
        ])

        let listed = await catalog.onlineEntries()

        #expect(listed.entries.map(\.id) == ["plain:7", "plain:8", "plain:9"])
        #expect(listed.problems == ["other": .badKey(service: "Other")])
    }

    @Test func aProblemIsGoneOnceTheListingWorks() async {
        let place = OnlinePlace()
        let service = PlainJSONProvider().service
        place.keys.setKey(nil, for: service)
        let catalog = place.catalog()
        #expect(await catalog.onlineEntries().problems.keys.sorted() == ["plain"])

        place.keys.setKey("made-up-key", for: service)
        let listed = await catalog.onlineEntries()

        #expect(listed.entries.count == 3)
        #expect(listed.problems.isEmpty)
    }

    /// An ID is online by its form, for a service the catalog has a library for: no listing asked.
    @Test func anIDIsOnlineByItsFormForAServiceWithALibrary() {
        let place = OnlinePlace()
        let catalog = place.catalog()
        #expect(catalog.isOnline("plain:7"))
        #expect(catalog.isOnline("plain:unlisted"))
        #expect(!catalog.isOnline("other:7"), "no library for that service")
        #expect(!catalog.isOnline(BundledTranslations.ids[0]))
        #expect(!catalog.isOnline("propresenter:KJV"))
        #expect(place.transport.requests.isEmpty)
    }

    // MARK: - Loading

    @Test func anOnlineTranslationLoadsThroughItsLibrary() async throws {
        let place = OnlinePlace(verseCounts: true)
        let source = try await place.catalog().load("plain:7")

        let translation = try #require(source as? OnlineTranslation)
        #expect(translation.translation.id == "plain:7")
        #expect(translation.translation.name == "Made-up Version")
        #expect(translation.translation.shortName == "MUV")
        #expect(translation.translation.attribution == "© Made-up Society. Invented words only.")
        #expect(translation.translation.numbering == Numbering(scheme: "eng", corrections: []), "the language's guess")
        #expect(translation.bookName(Book(code: "1SA")!) == "Primo Saluvan")
        #expect(translation.verseCounts(in: Book(code: "PSA")!) == [4, 30])
        #expect(translation.text(at: VerseLocation(book: Book(code: "GEN")!, chapter: 1, verse: 1)) == nil, "text per job")
    }

    @Test func anOnlineTranslationTakesTheServicesNumberingWhenNoneIsChosen() async throws {
        let place = OnlinePlace()
        let configured = Numbering(scheme: "rsc", corrections: [doxology])
        let source = try await place.catalog(PlainJSONProvider(numberings: ["7": configured])).load("plain:7")
        #expect(source.translation.numbering == configured)
    }

    /// Kept in the store's choices, as an installed Bible's is: a new catalog lists and loads it.
    @Test func theChosenNumberingIsKeptAcrossCatalogs() async throws {
        let place = OnlinePlace()
        try await place.catalog().setScheme("rsc", for: "plain:7")

        #expect(place.store.scheme(for: "plain:7") == "rsc")
        let catalog = place.catalog()
        #expect(await catalog.onlineEntries().entries.first { $0.id == "plain:7" }?.scheme == "rsc")
        #expect(try await catalog.load("plain:7").translation.numbering == Numbering(scheme: "rsc", corrections: []))
    }

    /// A choice of the service's own scheme keeps its corrections; another scheme has none.
    @Test func aChosenNumberingKeepsTheServicesCorrectionsOnlyForItsScheme() async throws {
        let place = OnlinePlace()
        let provider = PlainJSONProvider(numberings: ["7": Numbering(scheme: "rsc", corrections: [doxology])])
        let catalog = place.catalog(provider)

        try await catalog.setScheme("rsc", for: "plain:7")
        #expect(try await catalog.load("plain:7").translation.numbering == Numbering(scheme: "rsc", corrections: [doxology]))

        try await catalog.setScheme("eng", for: "plain:7")
        #expect(try await catalog.load("plain:7").translation.numbering == Numbering(scheme: "eng", corrections: []))
        #expect(await catalog.onlineEntries().entries.first { $0.id == "plain:7" }?.scheme == "eng")
    }

    /// Unlike an installed Bible's, a failed online load leaves the entry available: it may pass.
    @Test func aFailedOnlineLoadDoesntMarkTheEntryUnavailable() async throws {
        let place = OnlinePlace()
        place.transport.answer(PlainJSONFixture.indexPath, status: 404)
        let catalog = place.catalog()
        _ = await catalog.onlineEntries()

        await #expect(throws: OnlineError.notFound(service: "Plain", what: "translation 7")) {
            try await catalog.load("plain:7")
        }

        #expect(await catalog.onlineEntries().entries.first { $0.id == "plain:7" }?.state == .available)
    }

    @Test func offlineALoadThrowsItsSentence() async {
        let place = OnlinePlace()
        place.transport.fail(PlainJSONFixture.listingPath, with: URLError(.notConnectedToInternet))
        await #expect(throws: OnlineError.offline(service: "Plain")) { try await place.catalog().load("plain:7") }
    }

    @Test func anIDOfAServiceWithNoLibraryIsUnknown() async {
        let catalog = OnlinePlace().catalog()
        await #expect(throws: TranslationCatalogError.unknownID("other:7")) { try await catalog.load("other:7") }
    }
}
