@testable import BibleSlidesUI
import BibleSources
import Foundation
import OnlineSources
import SlidesCore
import Testing
import TestSupport

/// The Translations sheet's `Online` group (E11-T04), without any view: the key, the state line,
/// the rows with their notice. Its catalog has one online library: the made-up Bible served in the
/// plain JSON dialect through a `FakeTransport`, the key in the harness's `MemoryKeyStore`. Never
/// the Keychain, never the network.
@MainActor
struct OnlineGroupTests {
    let harness: Harness
    let transport = FakeTransport()
    /// A service that lists three languages, as a real one lists the ones it has: the library keeps
    /// only a listing in one of the service's `languages`.
    let provider = PlainJSONProvider(languages: ["en", "ru", "de"])
    /// The models of the open sheets, kept for the test's length: a sheet holds its model weakly.
    let models = Recorder<AppModel>()

    /// The library's clock: a test moves it past the cool-down that follows a failure.
    let clock = OnlineClock()

    init() throws {
        harness = try Harness()
        PlainJSONFixture.serve(transport, verseCounts: true)
        for language in ["ru", "de"] {
            transport.answer("/api/v2/translations?language=\(language)", body: PlainJSONFixture.page([], cursor: nil))
        }
        newLibrary()
    }

    /// A library of its own for the next model: no cache, no cool-down. A 5xx is tried again at once.
    func newLibrary() {
        let clock = clock
        harness.online = [OnlineLibrary(provider: provider, keys: harness.appKeys, transport: transport,
                                        now: { clock.now }, sleep: { _ in })]
    }

    var service: OnlineService { provider.service }

    /// A model whose store holds `key`, choosing `chosen` when given, settled.
    func model(key: String? = "made-up-key", chosen: [String]? = nil) async -> AppModel {
        harness.keys.setKey(key, for: service)
        if let chosen { harness.preferences.set(chosen, forKey: "translationIDs") }
        let model = await harness.model()
        models.record(model)
        return model
    }

    func opened(_ model: AppModel) async throws -> TranslationsSheet {
        model.openTranslationsSheet()
        await model.settled()
        return try #require(model.translationsSheet)
    }

    func group(_ sheet: TranslationsSheet) throws -> TranslationsSheet.OnlineGroup {
        let groups = sheet.onlineGroups
        try #require(groups.count == 1)
        return groups[0]
    }

    func rows(_ sheet: TranslationsSheet) throws -> [TranslationsSheet.Row] {
        try group(sheet).languages.flatMap(\.rows)
    }

    /// The listing's one page holds `listings` (the made-up Bible's ID serves its index): each
    /// language's request gets the listings of that language.
    func list(_ listings: [OnlineListing]) {
        for language in provider.service.languages {
            transport.answer("/api/v2/translations?language=\(language)",
                             body: PlainJSONFixture.page(listings.filter { $0.language == language }, cursor: nil))
        }
    }

    func requests(to path: String) -> Int {
        transport.requests.filter { $0.url?.path == path }.count
    }

    // MARK: - The group

    @Test func noOnlineLibraryMeansNoGroup() async throws {
        harness.online = []
        let sheet = try await opened(await model())
        #expect(sheet.onlineGroups.isEmpty)
        #expect(sheet.sections.map(\.title) == ["Bundled", "ProPresenter", "Imported"])
    }

    @Test func withNoKeyTheGroupAsksForOne() async throws {
        let sheet = try await opened(await model(key: nil))
        let group = try group(sheet)
        #expect(group.id == "plain")
        #expect(group.title == "Online", "one service: the group's title names none")
        #expect(group.keyLabel == "Plain API key")
        #expect(group.key == .none)
        #expect(group.state == .noKey)
        #expect(group.stateLine == "Add a Plain API key to use its translations.")
        #expect(!group.canCheckAgain)
        #expect(group.languages.isEmpty)
    }

    @Test func withAKeyTheGroupCountsAndListsTheKeysTranslations() async throws {
        let sheet = try await opened(await model())
        let group = try group(sheet)
        #expect(group.key == .typed)
        #expect(group.state == .ready(count: 3))
        #expect(group.stateLine == "3 translations available to this key")
        // One language: no heading.
        #expect(group.languages.map(\.heading) == [nil])
        let rows = try rows(sheet)
        #expect(rows.map(\.name) == ["Made-up Version", "Second Made-up", "Third Made-up"])
        #expect(rows.map(\.detail) == ["MUV · en", "SMU · en", "TMU · en"])
        #expect(rows.allSatisfy { $0.numberingChoices.map(\.scheme) == ["rsc", "eng"] && $0.removal == nil })
        #expect(rows.map(\.numbering) == ["English (eng)", "English (eng)", "English (eng)"])
    }

    @Test func theCountIsWordedForOneAndNone() {
        typealias Group = TranslationsSheet.OnlineGroup
        #expect(Group.countLine(25) == "25 translations available to this key")
        #expect(Group.countLine(1) == "1 translation available to this key")
        #expect(Group.countLine(0) == "No translations available to this key")
    }

    /// Two or more languages: a heading for each, by the language's name in English, the rows by
    /// name under it; a language whose code has no name is shown by its code.
    @Test func severalLanguagesAreHeadedByName() async throws {
        list([
            OnlineListing(id: "1", name: "Zeta", abbreviation: "Z", language: "ru", attribution: nil),
            OnlineListing(id: "2", name: "Beta", abbreviation: "B", language: "en", attribution: nil),
            OnlineListing(id: "3", name: "Alpha", abbreviation: "A", language: "ru", attribution: nil),
            OnlineListing(id: "4", name: "Gamma", abbreviation: "G", language: "de", attribution: nil),
        ])
        let sheet = try await opened(await model())
        let group = try group(sheet)
        #expect(group.languages.map(\.heading) == ["English", "German", "Russian"])
        #expect(group.languages.map { $0.rows.map(\.name) } == [["Beta"], ["Gamma"], ["Alpha", "Zeta"]])
        #expect(group.lines.map(\.id) == ["heading.en", "plain:2", "heading.de", "plain:4", "heading.ru", "plain:3", "plain:1"])
    }

    // MARK: - The state line

    @Test func whileTheKeyIsCheckedTheLineSaysSoAndNoRowsShow() async throws {
        let model = await model()
        transport.hold(PlainJSONFixture.listingPath)
        model.openTranslationsSheet()
        await transport.untilOpen(1)
        let sheet = try #require(model.translationsSheet)
        let group = try group(sheet)
        #expect(group.state == .checking)
        #expect(group.stateLine == "Checking the key…")
        #expect(group.languages.isEmpty, "a stale listing isn't shown while the key is checked")
        #expect(try !self.group(sheet).canRemoveKey, "a removal during the check would race it")
        transport.release(PlainJSONFixture.listingPath)
        await model.settled()
        #expect(try self.group(sheet).state == .ready(count: 3))
        #expect(try self.group(sheet).canRemoveKey)
    }

    @Test func aRefusedKeyIsItsSentenceWithNoCheckAgain() async throws {
        transport.answer(PlainJSONFixture.listingPath, status: 401)
        let sheet = try await opened(await model())
        let group = try group(sheet)
        #expect(group.state == .failed)
        #expect(group.stateLine == "Plain doesn't accept this API key")
        #expect(!group.canCheckAgain, "the same key would be refused again")
        #expect(group.languages.isEmpty)
    }

    @Test func aFailureThatMayPassOffersCheckAgain() async throws {
        transport.fail(PlainJSONFixture.listingPath, with: URLError(.notConnectedToInternet))
        let model = await model(chosen: ["plain:\(OnlineFixtureBible.id)"])
        let sheet = try await opened(model)
        var group = try group(sheet)
        #expect(group.state == .failed)
        #expect(group.stateLine == "Can't reach Plain: check the internet connection")
        #expect(group.canCheckAgain)

        PlainJSONFixture.serve(transport, verseCounts: true)
        clock.now += 31
        sheet.checkAgain(for: service.id)
        await model.settled()
        group = try self.group(sheet)
        #expect(group.state == .ready(count: 3))
    }

    @Test func theOtherTransientFailuresOfferCheckAgainToo() async throws {
        for (status, line) in [(429, "Plain is asking the app to slow down: try again in a minute"),
                               (503, "Plain couldn't answer (error 503)")] {
            transport.answer(PlainJSONFixture.listingPath, status: status)
            newLibrary()
            let model = await model()
            let sheet = try await opened(model)
            #expect(try group(sheet).stateLine == line)
            #expect(try group(sheet).canCheckAgain)
            model.closeTranslationsSheet()
        }
    }

    /// Only a failure `OnlineError.isTransient` calls so offers it: an unexpected status can't pass
    /// by itself, and a refused key is for the key field.
    @Test func anUnexpectedStatusOffersNoCheckAgain() async throws {
        transport.answer(PlainJSONFixture.listingPath, status: 418)
        let group = try group(try await opened(await model()))
        #expect(group.state == .failed)
        #expect(group.stateLine == "Plain couldn't answer (error 418)")
        #expect(!group.canCheckAgain)
    }

    /// `Check Again` inside the service's cool-down gets the same failure back at once: the line
    /// says it is still the same, so the press doesn't look dead. A different failure is its own
    /// sentence, and so is a key saved or removed since.
    @Test func checkAgainInsideTheCoolDownSaysTheFailureIsStillThere() async throws {
        transport.fail(PlainJSONFixture.listingPath, with: URLError(.notConnectedToInternet))
        let model = await model()
        let sheet = try await opened(model)
        let plain = "Can't reach Plain: check the internet connection"
        #expect(try group(sheet).stateLine == plain)

        sheet.checkAgain(for: service.id)
        await model.settled()
        var group = try self.group(sheet)
        #expect(group.state == .failed)
        #expect(group.stateLine == plain + " (still the same: wait a minute, then check again)")
        #expect(group.canCheckAgain)

        // A different failure is not "still the same".
        clock.now += 31
        transport.answer(PlainJSONFixture.listingPath, status: 503)
        sheet.checkAgain(for: service.id)
        await model.settled()
        group = try self.group(sheet)
        #expect(group.stateLine == "Plain couldn't answer (error 503)")

        // The service is back.
        clock.now += 31
        PlainJSONFixture.serve(transport, verseCounts: true)
        sheet.checkAgain(for: service.id)
        await model.settled()
        #expect(try self.group(sheet).state == .ready(count: 3))
    }

    // MARK: - The key

    @Test func saveIsOnlyOnForAKeyTyped() async throws {
        let sheet = try await opened(await model(key: nil))
        #expect(try !group(sheet).canSaveKey)
        sheet.keyDrafts[service.id] = "  \n "
        #expect(try !group(sheet).canSaveKey)
        sheet.keyDrafts[service.id] = "made-up-key\n"
        #expect(try group(sheet).canSaveKey)
    }

    /// Saving keeps the key without its spaces and line breaks, clears the field, and makes the
    /// planner try the online translations again: the chosen one is used at once.
    @Test func savingTheKeyStoresItAndTriesTheOnlineTranslationsAgain() async throws {
        let id = "plain:\(OnlineFixtureBible.id)"
        let model = await model(key: nil, chosen: [id])
        await model.read("Быт 1:2")
        #expect(model.failedLoads.map(\.id) == [id])
        let sheet = try await opened(model)

        sheet.keyDrafts[service.id] = " made-up-key\n"
        sheet.saveKey(for: service.id)
        #expect(harness.keys.key(for: service) == "made-up-key")
        #expect(sheet.keyDrafts[service.id, default: ""].isEmpty, "the key leaves the field once kept")
        #expect(try group(sheet).key == .typed)
        #expect(try !group(sheet).canSaveKey)
        await model.settled()

        #expect(try group(sheet).state == .ready(count: 3))
        #expect(model.failedLoads.isEmpty)
        #expect(model.translations.map(\.id) == [id])
    }

    @Test func aRefusedSaveKeepsWhatWasTypedAndSaysWhy() async throws {
        let model = await model(key: nil)
        let sheet = try await opened(model)
        harness.keys.refusesChanges = true
        sheet.keyDrafts[service.id] = "made-up-key"
        sheet.saveKey(for: service.id)
        #expect(sheet.failure == "Can't save the key: the Keychain refused it")
        #expect(sheet.keyDrafts[service.id] == "made-up-key")
        #expect(try group(sheet).key == .none)
        #expect(try group(sheet).canSaveKey, "Save is on again")
        #expect(harness.keys.key(for: service) == nil)
    }

    /// Removing deletes the key, and the planner tries again: the chosen online translation can't
    /// be loaded without one, and the list falls back with the failed-load notice.
    @Test func removingTheKeyDeletesItAndTriesTheOnlineTranslationsAgain() async throws {
        let id = "plain:\(OnlineFixtureBible.id)"
        let model = await model(chosen: [id])
        await model.read("Быт 1:2")
        #expect(model.translations.map(\.id) == [id])
        let sheet = try await opened(model)
        #expect(try group(sheet).canRemoveKey)

        sheet.removeKey(for: service.id)
        #expect(harness.keys.key(for: service) == nil)
        await model.settled()
        let group = try group(sheet)
        #expect(group.key == .none)
        #expect(group.state == .noKey)
        #expect(group.languages.isEmpty)
        #expect(model.failedLoads.map(\.id) == [id])
        #expect(try !self.group(sheet).canRemoveKey)
    }

    @Test func aRefusedRemovalKeepsTheKeyAndSaysWhy() async throws {
        let sheet = try await opened(await model())
        harness.keys.refusesChanges = true
        sheet.removeKey(for: service.id)
        #expect(sheet.failure == "Can't remove the key: the Keychain refused it")
        #expect(try group(sheet).key == .typed)
        #expect(harness.keys.key(for: service) == "made-up-key")
    }

    // MARK: - The built-in key (SRC-13)

    /// No key typed, no built-in key: the field asks for the key, and `Remove` would only delete it.
    @Test func withNoKeyAtAllTheFieldAsksForTheKey() async throws {
        let group = try group(try await opened(await model(key: nil)))
        #expect(group.key == .none)
        #expect(group.keyPrompt == "Paste the key")
        #expect(group.keyNote == nil)
        #expect(group.removeHelp == "Delete the key from this Mac's Keychain")
    }

    /// Only the built-in key: the group says so and is used as with a key; the field asks for the
    /// user's own key, and there is nothing to remove.
    @Test func withTheBuiltInKeyOnlyTheGroupSaysSoAndIsUsable() async throws {
        harness.builtInKeys.setKey("built-in-made-up-key", for: service)
        let sheet = try await opened(await model(key: nil))
        let group = try group(sheet)
        #expect(group.key == .builtIn)
        #expect(group.keyNote == "Using the built-in key")
        #expect(group.keyPrompt == "Paste your own key")
        #expect(group.state == .ready(count: 3))
        #expect(group.stateLine == "3 translations available to this key")
        #expect(try rows(sheet).map(\.name) == ["Made-up Version", "Second Made-up", "Third Made-up"])
        #expect(!group.canRemoveKey)
        #expect(!group.canSaveKey, "nothing typed yet")
        sheet.keyDrafts[service.id] = "own-made-up-key"
        #expect(try self.group(sheet).canSaveKey)
    }

    /// A list in an online translation with the built-in key opens at the top, not at the group:
    /// nothing there needs doing.
    @Test func theBuiltInKeyDoesNotOpenTheSheetAtTheGroup() async throws {
        harness.builtInKeys.setKey("built-in-made-up-key", for: service)
        let sheet = try await opened(await model(key: nil, chosen: ["plain:\(OnlineFixtureBible.id)"]))
        #expect(sheet.opensAtOnline == nil)
    }

    /// The user's own key saved over the built-in one: it is the one used and the one `Remove`
    /// deletes, after which the built-in key is used again.
    @Test func theTypedKeyReplacesTheBuiltInOneAndRemovingItGoesBack() async throws {
        harness.builtInKeys.setKey("built-in-made-up-key", for: service)
        let model = await model(key: nil)
        let sheet = try await opened(model)

        sheet.keyDrafts[service.id] = "made-up-key"
        sheet.saveKey(for: service.id)
        #expect(harness.keys.key(for: service) == "made-up-key")
        await model.settled()
        var group = try group(sheet)
        #expect(group.key == .typed)
        #expect(group.keyNote == nil)
        #expect(group.canRemoveKey)
        #expect(group.removeHelp == "Delete the key from this Mac's Keychain and use the built-in key again")
        let authorized = transport.requests.last?.value(forHTTPHeaderField: "Authorization")
        #expect(authorized == "Bearer made-up-key", "the typed key is the one sent")

        sheet.removeKey(for: service.id)
        #expect(harness.keys.key(for: service) == nil)
        #expect(harness.builtInKeys.key(for: service) == "built-in-made-up-key", "the built-in key is never removed")
        await model.settled()
        group = try self.group(sheet)
        #expect(group.key == .builtIn)
        #expect(group.keyNote == "Using the built-in key")
        #expect(group.state == .ready(count: 3))
        #expect(!group.canRemoveKey)
    }

    // MARK: - What VoiceOver says

    /// Each end of the key's check is announced, and so is a failure that comes back unchanged
    /// (`Check Again` inside the cool-down): the counter grows, so the same words are said again.
    @Test func eachCheckAgainIsAnnouncedAlsoWhenTheFailureIsTheSame() async throws {
        transport.fail(PlainJSONFixture.listingPath, with: URLError(.notConnectedToInternet))
        let model = await model()
        let sheet = try await opened(model)
        let plain = "Can't reach Plain: check the internet connection"
        #expect(sheet.announcement == plain)
        var count = sheet.announcementCount

        sheet.checkAgain(for: service.id)
        await model.settled()
        let again = plain + " (still the same: wait a minute, then check again)"
        #expect(sheet.announcement == again)
        #expect(sheet.announcementCount == count + 1)
        count = sheet.announcementCount

        // The same line a second time: it is said again.
        sheet.checkAgain(for: service.id)
        await model.settled()
        #expect(sheet.announcement == again)
        #expect(sheet.announcementCount == count + 1)
    }

    /// The count is announced when the check ends; `Checking the key…` and the ask for a key aren't.
    @Test func theCountIsAnnouncedOnceWhenTheCheckEnds() async throws {
        let model = await model(key: nil)
        let sheet = try await opened(model)
        let before = sheet.announcementCount
        sheet.keyDrafts[service.id] = "made-up-key"
        sheet.saveKey(for: service.id)
        #expect(sheet.announcementCount == before, "nothing is said while it checks")
        await model.settled()
        #expect(sheet.announcement == "3 translations available to this key")
        #expect(sheet.announcementCount == before + 1)
    }

    /// A second refused `Save` says its sentence again, though `failure` is the same as before.
    @Test func aSecondRefusedSaveIsAnnouncedToo() async throws {
        let sheet = try await opened(await model(key: nil))
        harness.keys.refusesChanges = true
        sheet.keyDrafts[service.id] = "made-up-key"
        sheet.saveKey(for: service.id)
        let sentence = "Can't save the key: the Keychain refused it"
        #expect(sheet.announcement == sentence)
        let count = sheet.announcementCount

        sheet.saveKey(for: service.id)
        #expect(sheet.failure == sentence)
        #expect(sheet.announcement == sentence)
        #expect(sheet.announcementCount == count + 1)
    }

    // MARK: - The notice

    /// A chosen online translation's row has its notice, read from the loaded translation, as one
    /// paragraph; the other rows have none, and opening the sheet loads nothing more.
    @Test func aChosenTranslationsRowHasItsNoticeFromTheLoad() async throws {
        let id = "plain:\(OnlineFixtureBible.id)"
        var listing = OnlineFixtureBible.listing
        listing.attribution = "  © Made-up Society.\nInvented words\n\nonly.\n"
        list([listing, OnlineListing(id: "8", name: "Second Made-up", abbreviation: "SMU", language: "en",
                                     attribution: "© Listed only")])
        let model = await model(chosen: [id])
        await model.read("Быт 1:2")
        let indexRequests = requests(to: PlainJSONFixture.indexPath)

        let sheet = try await opened(model)
        let rows = try rows(sheet)
        #expect(rows.map(\.notice) == ["© Made-up Society. Invented words only.", nil],
                "a row not loaded has none, even when its listing gives one")
        #expect(requests(to: PlainJSONFixture.indexPath) == indexRequests, "the sheet loads nothing")
    }

    @Test func noRowOutsideTheOnlineGroupHasANotice() async throws {
        let sheet = try await opened(await model())
        #expect(sheet.sections.flatMap(\.rows).allSatisfy { $0.notice == nil })
    }

    // MARK: - Opening at the group

    /// With no key and a list in an online translation, the sheet opens at the `Online` group,
    /// where the failed-load notice sends the operator; otherwise at the top.
    @Test func itOpensAtTheGroupWhenAListNeedsAKey() async throws {
        let id = "plain:\(OnlineFixtureBible.id)"
        var model = await model(key: nil, chosen: [id])
        #expect(try await opened(model).opensAtOnline == service.id)
        model.closeTranslationsSheet()

        model = await self.model(key: nil, chosen: ["one"])
        #expect(try await opened(model).opensAtOnline == nil)
        model.closeTranslationsSheet()

        model = await self.model(chosen: [id])
        #expect(try await opened(model).opensAtOnline == nil)
    }

    /// The view scrolls to the group once; a rebuilt list (the import step, then `Cancel`) never
    /// scrolls it again.
    @Test func theScrollToTheGroupIsDoneOnce() async throws {
        let id = "plain:\(OnlineFixtureBible.id)"
        let sheet = try await opened(await model(key: nil, chosen: [id]))
        #expect(sheet.opensAtOnline == service.id)
        sheet.scrolledToOnline()
        #expect(sheet.opensAtOnline == nil)
    }

    // MARK: - Two services

    /// A second made-up service, `other`, beside `plain`: its own transport serving the made-up
    /// Bible, the key in the same store under its own ID. The catalog's libraries in this order.
    func addOtherService() -> (service: OnlineService, transport: FakeTransport) {
        let other = PlainJSONProvider(id: "other", name: "Other")
        let otherTransport = FakeTransport()
        PlainJSONFixture.serve(otherTransport, verseCounts: true)
        harness.online.append(OnlineLibrary(provider: other, keys: harness.appKeys, transport: otherTransport,
                                            now: { [clock] in clock.now }, sleep: { _ in }))
        return (other.service, otherTransport)
    }

    /// One group per service, in the catalog's order, each titled with its service's name, its
    /// own key row, state and rows: `plain` has a key and lists its translations, `other` asks for one.
    @Test func eachServiceHasAGroupOfItsOwnInTheCatalogsOrder() async throws {
        let other = addOtherService().service
        let sheet = try await opened(await model())
        let groups = sheet.onlineGroups
        #expect(groups.map(\.id) == ["plain", "other"])
        #expect(groups.map(\.title) == ["Online · Plain", "Online · Other"])
        #expect(groups.map(\.keyLabel) == ["Plain API key", "Other API key"])
        #expect(groups.map(\.key) == [.typed, .none])
        #expect(groups.map(\.state) == [.ready(count: 3), .noKey])
        #expect(groups[1].stateLine == "Add a Other API key to use its translations.")
        #expect(groups[0].languages.flatMap(\.rows).allSatisfy { $0.id.hasPrefix("plain:") })
        #expect(groups[1].languages.isEmpty)
        #expect(harness.keys.key(for: other) == nil)
    }

    /// Each service's key is its own: typing turns on that group's `Save` only, saving keeps it
    /// under that service, and removing one key leaves the other's group as it was.
    @Test func eachServicesKeyIsSavedAndRemovedOnItsOwn() async throws {
        let other = addOtherService().service
        let model = await model(key: nil)
        let sheet = try await opened(model)
        sheet.keyDrafts[other.id] = "other-key"
        #expect(sheet.onlineGroups.map(\.canSaveKey) == [false, true])

        sheet.saveKey(for: other.id)
        #expect(harness.keys.key(for: other) == "other-key")
        #expect(harness.keys.key(for: service) == nil)
        await model.settled()
        var groups = sheet.onlineGroups
        #expect(groups.map(\.state) == [.noKey, .ready(count: 3)])
        #expect(groups[1].languages.flatMap(\.rows).allSatisfy { $0.id.hasPrefix("other:") })

        sheet.keyDrafts[service.id] = "plain-key"
        sheet.saveKey(for: service.id)
        await model.settled()
        #expect(sheet.onlineGroups.map(\.state) == [.ready(count: 3), .ready(count: 3)])

        sheet.removeKey(for: service.id)
        await model.settled()
        groups = sheet.onlineGroups
        #expect(groups.map(\.state) == [.noKey, .ready(count: 3)])
        #expect(groups.map(\.canRemoveKey) == [false, true])
        #expect(harness.keys.key(for: other) == "other-key")
    }

    /// A service's failure is its group's: `other` offline offers `Check Again` there only, and
    /// `plain`'s group lists its translations.
    @Test func aServicesFailureIsItsGroupsOnly() async throws {
        let (other, otherTransport) = addOtherService()
        otherTransport.fail(PlainJSONFixture.listingPath, with: URLError(.notConnectedToInternet))
        harness.keys.setKey("other-key", for: other)
        let model = await model()
        let sheet = try await opened(model)
        var groups = sheet.onlineGroups
        #expect(groups.map(\.state) == [.ready(count: 3), .failed])
        #expect(groups[1].stateLine == "Can't reach Other: check the internet connection")
        #expect(groups.map(\.canCheckAgain) == [false, true])

        PlainJSONFixture.serve(otherTransport, verseCounts: true)
        clock.now += 31
        sheet.checkAgain(for: other.id)
        await model.settled()
        groups = sheet.onlineGroups
        #expect(groups.map(\.state) == [.ready(count: 3), .ready(count: 3)])
    }

    /// The sheet opens at the group of the service whose translation the list uses without a key.
    @Test func itOpensAtTheGroupOfTheServiceThatNeedsAKey() async throws {
        let other = addOtherService().service
        let model = await model(chosen: ["other:\(OnlineFixtureBible.id)"])
        #expect(harness.keys.key(for: other) == nil)
        #expect(try await opened(model).opensAtOnline == other.id)
    }

    // MARK: - The pickers

    /// The pickers' online section lists its translations as the sheet does: by language, then name.
    @Test func thePickersListTheOnlineTranslationsByLanguageThenName() async throws {
        list([
            OnlineListing(id: "1", name: "Alpha", abbreviation: "A", language: "ru", attribution: nil),
            OnlineListing(id: "2", name: "Beta", abbreviation: "B", language: "en", attribution: nil),
        ])
        let model = await model()
        #expect(model.translationGroups.map(\.title) == ["Bundled", "Imported", "Online"])
        #expect(model.translationGroups.last?.choices.map(\.name) == ["Beta", "Alpha"])
    }

    // MARK: - The app's store

    /// Only `live()` keeps the key in the Keychain (its type is checked; nothing is read from
    /// it); the testable live dependencies and the screenshot walk keep it in memory, and the
    /// walk's catalog lists its made-up service only.
    @Test func onlyTheAppKeepsTheKeyInTheKeychain() throws {
        let live = AppModel.Dependencies.live().keys
        #expect(live.typed is KeychainKeyStore)
        #expect(live.builtIn is BuiltInKeyStore)
        #expect(AppModel.Dependencies.live(home: harness.home, caches: harness.cacheFolder).keys.typed is MemoryKeyStore)
        let online = OnlinePictures()
        let walk = ScreenshotWalk.dependencies(theme: nil, online: online)
        // The walk's catalog is built in a temporary cache folder, made when asked for: removed again.
        defer { try? FileManager.default.removeItem(at: walk.cacheFolder) }
        #expect(walk.keys.typed as? MemoryKeyStore === online.keys)
        #expect(walk.keys.builtIn as? MemoryKeyStore === online.builtInKeys)
        #expect(walk.makeCatalog().onlineServices == [OnlinePictures.service])
    }
}

/// A clock a test moves by hand.
final class OnlineClock: @unchecked Sendable {
    private let lock = NSLock()
    private var time = Date(timeIntervalSince1970: 1_000_000)

    var now: Date {
        get { lock.withLock { time } }
        set { lock.withLock { time = newValue } }
    }
}
