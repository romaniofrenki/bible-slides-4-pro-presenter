@testable import BibleSlidesUI
import BibleSources
import Foundation
import OnlineSources
import SlidesCore
import Testing
import TestSupport

/// A harness whose catalog has one online library: the made-up Bible served in the plain JSON
/// dialect through a `FakeTransport`, the key in a `MemoryKeyStore` (none unless given). Never the
/// Keychain, never the network.
private struct OnlinePlace {
    let harness: Harness
    let transport = FakeTransport()
    let keys: MemoryKeyStore
    let provider = PlainJSONProvider()

    init(key: String? = "made-up-key", chosen: [String]? = nil) throws {
        harness = try Harness()
        keys = MemoryKeyStore(key.map { ["plain": $0] } ?? [:])
        PlainJSONFixture.serve(transport, verseCounts: true)
        harness.online = [OnlineLibrary(provider: provider, keys: keys, transport: transport)]
        if let chosen { harness.preferences.set(chosen, forKey: "translationIDs") }
    }

    @MainActor
    func model() async -> AppModel {
        await harness.model()
    }

    /// The requests sent for `path`.
    func requests(to path: String) -> Int {
        transport.requests.filter { $0.url?.path == path }.count
    }
}

private let madeUpID = "plain:\(OnlineFixtureBible.id)"
private let genesis = Book(code: "GEN")!

/// The whole made-up text a deck shows, every box of every slide.
@MainActor
private func shownText(_ model: AppModel) -> String {
    model.groups.flatMap { $0.slides.flatMap { $0.boxes.values.flatMap { $0.text.segments.map(\.text) } } }.joined(separator: " ")
}

/// Online translations in the app's model (E11-T02): the pickers' online group, plans that fetch
/// the text and fall back, and trying again.
@MainActor
struct OnlineInTheModelTests {
    // MARK: - The pickers

    @Test func theOnlineTranslationsAreOfferedAfterTheOthers() async throws {
        let place = try OnlinePlace()
        let model = await place.model()
        #expect(model.translationGroups.map(\.title) == ["Bundled", "Imported", "Online"])
        #expect(model.translationGroups.last?.choices.map(\.name) == ["Made-up Version", "Second Made-up", "Third Made-up"])
        #expect(model.translationName(madeUpID) == "Made-up Version")
    }

    /// With no key the online group lists nothing, but a chosen online translation is offered in
    /// it, never as imported, and the first listing doesn't fall back from it: it isn't missing.
    @Test func aChosenOnlineTranslationStaysInTheOnlineGroupWithoutAKey() async throws {
        let place = try OnlinePlace(key: nil, chosen: [madeUpID])
        let model = await place.model()
        #expect(model.workspace.translationIDs == [madeUpID])
        #expect(model.fallbackNotice == nil)
        #expect(model.translationGroups.map(\.title) == ["Bundled", "Imported", "Online"])
        #expect(model.translationGroups.last?.choices == [TranslationChoice(id: madeUpID, name: madeUpID)])
        #expect(model.onlineListing?.problems["plain"] != nil)
    }

    // MARK: - Planning

    @Test func aListInAnOnlineTranslationIsPlannedWithItsFetchedText() async throws {
        let place = try OnlinePlace(chosen: [madeUpID])
        let model = await place.model()
        await model.read("Быт 1:2")
        #expect(model.problem == nil)
        #expect(model.failedLoads.isEmpty)
        #expect(model.translations.map(\.id) == [madeUpID])
        let verse = try #require(OnlineFixtureBible.text(at: VerseLocation(book: genesis, chapter: 1, verse: 2)))
        // The fake measurer cuts the verse over two slides: its words before the comma are on one.
        #expect(shownText(model).contains(String(verse.prefix { $0 != "," })))
        #expect(place.requests(to: PlainJSONFixture.chapterPath("GEN", 1)) == 1)
    }

    /// A fetch that fails falls back as a failed load does, its sentence in the failed-load
    /// notice; the listing isn't asked for again (the online group is always listed available).
    @Test func aFailedFetchShowsInTheFailedLoadNoticeAndListsNothingAgain() async throws {
        let place = try OnlinePlace(chosen: [madeUpID])
        place.transport.answer(PlainJSONFixture.chapterPath("GEN", 1), body: "not a chapter")
        let model = await place.model()
        let listings = model.listingGeneration
        await model.read("Быт 1:2")
        #expect(model.translations.map(\.id) == [AppModel.defaultTranslationID])
        #expect(model.failedLoads.map(\.id) == [madeUpID])
        let notice = try #require(model.problemNotice)
        #expect(notice.sentence.hasPrefix("Can't load the translation \"Made-up Version\""))
        #expect(notice.detail?.hasPrefix("Plain's answer couldn't be read") == true)
        #expect(model.listingGeneration == listings)
        #expect(!model.listingIsStale(about: madeUpID))
    }

    /// A failed fetch isn't remembered: the next plan fetches again.
    @Test func theNextPlanFetchesAgain() async throws {
        let place = try OnlinePlace(chosen: [madeUpID])
        place.transport.answer(PlainJSONFixture.chapterPath("GEN", 1), body: "not a chapter")
        let model = await place.model()
        await model.read("Быт 1:2")
        #expect(model.failedLoads.map(\.id) == [madeUpID])
        PlainJSONFixture.serve(place.transport, verseCounts: true)
        model.replan()
        await model.settled()
        #expect(model.failedLoads.isEmpty)
        #expect(model.translations.map(\.id) == [madeUpID])
    }

    // MARK: - Trying again

    /// No key: the load fails with a failure that may pass, so it isn't remembered; once a key
    /// is saved, `retryOnline()` lists the group again and the list is planned in it.
    @Test func afterAKeyIsSavedTheOnlineTranslationIsUsed() async throws {
        let place = try OnlinePlace(key: nil, chosen: [madeUpID])
        let model = await place.model()
        await model.read("Быт 1:2")
        #expect(model.failedLoads.map(\.id) == [madeUpID])
        #expect(model.translations.map(\.id) == [AppModel.defaultTranslationID])
        place.keys.setKey("made-up-key", for: place.provider.service)
        model.retryOnline()
        await model.settled()
        #expect(model.failedLoads.isEmpty)
        #expect(model.translations.map(\.id) == [madeUpID])
        #expect(model.translationGroups.last?.choices.count == 3)
    }

    /// A lasting failure (the service has no such index) is remembered: a plain replan doesn't
    /// load it again. `retryOnline()` forgets it, as a new key may change the answer.
    @Test func retryingForgetsALastingOnlineFailure() async throws {
        let place = try OnlinePlace(chosen: [madeUpID])
        place.transport.answer(PlainJSONFixture.indexPath, status: 404)
        let model = await place.model()
        await model.read("Быт 1:2")
        #expect(model.failedLoads.map(\.id) == [madeUpID])
        PlainJSONFixture.serve(place.transport, verseCounts: true)
        model.replan()
        await model.settled()
        #expect(model.failedLoads.map(\.id) == [madeUpID], "remembered")
        model.retryOnline()
        await model.settled()
        #expect(model.failedLoads.isEmpty)
        #expect(model.translations.map(\.id) == [madeUpID])
    }

    /// A load still in flight when the key is saved is dropped too, not only a failed one: the
    /// replan asks again under the new key instead of waiting for the old answer.
    @Test func retryingAsksAgainForALoadInFlight() async throws {
        let place = try OnlinePlace(key: "old-key")
        let model = await place.model()
        place.transport.hold(PlainJSONFixture.indexPath)
        model.change { $0.translationIDs = [madeUpID] }
        await place.transport.untilOpen(1)
        place.keys.setKey("new-key", for: place.provider.service)
        model.retryOnline()
        place.transport.release(PlainJSONFixture.indexPath)
        await model.settled()
        let asked = place.transport.requests.filter { $0.url?.path == PlainJSONFixture.indexPath }
        #expect(asked.last?.value(forHTTPHeaderField: "Authorization") == "Bearer new-key")
        #expect(model.failedLoads.isEmpty)
        #expect(model.translations.map(\.id) == [madeUpID])
    }

    // MARK: - The reference builder

    /// The builder lists an online translation's verses from its index, before any is fetched.
    @Test func theBuilderOffersAnOnlineTranslationsVersesBeforeAnyIsFetched() async throws {
        let place = try OnlinePlace()
        let catalog = TranslationCatalog(proPresenterFolders: [], cacheFolder: place.harness.cacheFolder,
                                         store: place.harness.store, online: place.harness.online)
        let translation = try await catalog.load(madeUpID)
        let builder = Builder(text: "Быт 1:", source: translation)
        #expect(builder.verses.map(\.number) == [1, 2, 3, 4, 5])
        #expect(place.requests(to: PlainJSONFixture.chapterPath("GEN", 1)) == 0)
    }

    // MARK: - The app's libraries

    /// The app gives the catalog one library per provider; the testable live dependencies none.
    @Test func theAppHasOneLibraryPerProvider() throws {
        #expect(AppModel.Dependencies.onlineLibraries(keys: AppModel.Dependencies.live().keys).map(\.service.id) == OnlineProviders.all.map(\.service.id))
        let harness = try Harness()
        let dependencies = AppModel.Dependencies.live(home: harness.home, caches: harness.cacheFolder)
        let id = OnlineProviders.all[0].service.translationID("1")
        #expect(!dependencies.makeCatalog().isOnline(id))
    }
}
