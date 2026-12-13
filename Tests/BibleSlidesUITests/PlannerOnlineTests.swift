@testable import BibleSlidesUI
import BibleSources
import Foundation
import SlidesCore
import Testing

// Made-up texts only: verse v of chapter c is `<tag> c:v`, never Bible text.

/// Verses 1...last, `"<tag> c:v"` each, after the title (or nil).
private func chapter(_ tag: String, _ number: Int, last: Int, title: String? = nil) -> [String?] {
    [title] + (1...last).map { "\(tag) \(number):\($0)" }
}

/// A made-up translation with John 1–4 and Psalms 1–3, numbered by `scheme`: in `eng` Psalm 3
/// has a title (verse 0), in `rsc` its title is verse 1, so their Psalm 3 verses are one apart.
private func madeUp(_ id: String, scheme: String, tag: String) -> TranslationData {
    let psalm3 = scheme == "eng" ? chapter(tag, 3, last: 8, title: "\(tag) title") : chapter(tag, 3, last: 9)
    return TranslationData(
        info: TranslationInfo(id: id, name: id, shortName: id, language: "ru",
                              numbering: Numbering(scheme: scheme, corrections: [])),
        books: [
            .init(code: "PSA", name: "Пс", chapters: [chapter(tag, 1, last: 6), chapter(tag, 2, last: 12), psalm3]),
            .init(code: "JHN", name: "Ин", chapters: (1...4).map { chapter(tag, $0, last: 20) }),
        ])
}

/// A failure the network may cause: it may pass by itself.
private struct Unreachable: ExplainedError, TransientError {
    func sentence(themeFile: String) -> String { "can't reach the made-up service" }
}

/// A failure that stays.
private struct Refused: ExplainedError {
    func sentence(themeFile: String) -> String { "the made-up service refuses this translation" }
}

/// What the fetching stand-ins share with the test: which fetches fail, and every fetch asked.
private final class FetchControl: @unchecked Sendable {
    private let lock = NSLock()
    private var failures: [String: any Error] = [:]
    private var asked: [(id: String, locations: Set<VerseLocation>)] = []

    func fail(_ id: String, with error: (any Error)?) {
        lock.withLock { failures[id] = error }
    }

    func fetch(_ id: String, _ locations: Set<VerseLocation>) throws {
        let failure = lock.withLock {
            asked.append((id, locations))
            return failures[id]
        }
        if let failure { throw failure }
    }

    /// Each fetch of `id`'s verses, in order.
    func fetches(of id: String) -> [Set<VerseLocation>] {
        lock.withLock { asked.filter { $0.id == id }.map(\.locations) }
    }
}

/// An online translation's stand-in: `whole`'s books and counts, no text until fetched; a fetch
/// gives the whole translation, or the failure the control holds for it.
private struct Fetching: FetchingVerseSource {
    let whole: TranslationData
    let control: FetchControl

    var translation: TranslationInfo { whole.info }
    func bookName(_ book: Book) -> String? { whole.bookName(book) }
    func verseCounts(in book: Book) -> [Int] { whole.verseCounts(in: book) }
    func text(at location: VerseLocation) -> String? { nil }

    func withText(of locations: Set<VerseLocation>) async throws -> any VerseSource {
        try control.fetch(whole.info.id, locations)
        return whole
    }
}

/// Loads the default translation from the bundle, `eng-online` and `rsc-online` as fetching
/// stand-ins, `local` as a whole translation, and fails for the IDs given a failure; counts the
/// loads by ID.
private final class Loader: @unchecked Sendable {
    let control = FetchControl()
    private let lock = NSLock()
    private var counts: [String: Int] = [:]
    private var failures: [String: any Error] = [:]

    func count(of id: String) -> Int { lock.withLock { counts[id] ?? 0 } }

    func failLoad(_ id: String, with error: (any Error)?) {
        lock.withLock { failures[id] = error }
    }

    func load(_ id: String) throws -> any VerseSource {
        let failure = lock.withLock {
            counts[id, default: 0] += 1
            return failures[id]
        }
        if let failure { throw failure }
        switch id {
        case AppModel.defaultTranslationID: return try BundledTranslations.load(id)
        case "eng-online": return Fetching(whole: madeUp(id, scheme: "eng", tag: "E"), control: control)
        case "rsc-online": return Fetching(whole: madeUp(id, scheme: "rsc", tag: "R"), control: control)
        case "local": return madeUp(id, scheme: "rsc", tag: "L")
        // Loaded under one ID, but names itself by another.
        case "alias-online": return Fetching(whole: madeUp("renamed-online", scheme: "rsc", tag: "A"), control: control)
        default: throw TranslationCatalogError.unknownID(id)
        }
    }

    func planner() -> Planner {
        Planner(loadTranslation: { try self.load($0) }, measurer: fakeMeasurer)
    }
}

private func workspace(_ list: String, _ ids: [String], typedIn: String? = nil) -> Workspace {
    Workspace(job: Job(name: "Test", list: list), translationIDs: ids, typedInID: typedIn)
}

private func plan(_ planner: Planner, _ workspace: Workspace) async -> Planner.Plan {
    await planner.plan(workspace, theme: .success(PreviewFixtures.theme), themeFile: "Theme")
}

private func psalm(_ chapter: Int, _ verse: Int) -> VerseLocation {
    VerseLocation(book: Book(code: "PSA")!, chapter: chapter, verse: verse)
}

/// The planner over online translations (E11-T02): the text is fetched per plan, and a failed
/// fetch is treated as a failed load, for this plan only.
struct PlannerOnlineTests {
    @Test func anOnlineTranslationIsFetchedBeforeItIsBuilt() async throws {
        let loader = Loader()
        let plan = await plan(loader.planner(), workspace("Ин 3:16", ["rsc-online"]))
        #expect(plan.problem == nil)
        #expect(plan.failedLoads.isEmpty)
        let slides = try #require(plan.output?.deck.groups.first?.slides)
        #expect(slides.flatMap { $0.boxes.values.flatMap { $0.text.segments.map(\.text) } }.joined().contains("R 3:16"))
        #expect(loader.control.fetches(of: "rsc-online").count == 1)
        // The plan's typed-in source stays the loaded one: the builder reads its whole index.
        #expect(plan.typedIn is Fetching)
    }

    /// Language 1's fetch fails: the default stands in, as for a failed load, with the fetch's sentence.
    @Test func language1WhoseFetchFailsIsReplacedByTheDefault() async throws {
        let loader = Loader()
        loader.control.fail("rsc-online", with: Unreachable())
        let plan = await plan(loader.planner(), workspace("Ин 3:16", ["rsc-online", "local"]))
        #expect(plan.problem == nil)
        #expect(plan.failedLoads == [.init(id: "rsc-online", sentence: "Can't reach the made-up service")])
        #expect(plan.translations.map(\.id) == [AppModel.defaultTranslationID, "local"])
        #expect(plan.output != nil)
    }

    /// Language 2's fetch fails: it is left out, and one language is planned.
    @Test func language2WhoseFetchFailsIsLeftOut() async throws {
        let loader = Loader()
        loader.control.fail("rsc-online", with: Refused())
        let plan = await plan(loader.planner(), workspace("Ин 3:16", ["local", "rsc-online"]))
        #expect(plan.problem == nil)
        #expect(plan.failedLoads == [.init(id: "rsc-online", sentence: "The made-up service refuses this translation")])
        #expect(plan.translations.map(\.id) == ["local"])
        #expect(plan.output?.deck.groups.first?.slides.isEmpty == false)
    }

    /// Language 1, typed in `eng`, fails: the default (`rsc`) stands in and the list is typed in
    /// it now, so language 2's verses are fetched again under the new mapping.
    @Test func theTypedInTranslationFollowsTheFallbackAndLanguage2IsFetchedAgain() async throws {
        let loader = Loader()
        loader.control.fail("eng-online", with: Unreachable())
        let plan = await plan(loader.planner(), workspace("Пс 3:1", ["eng-online", "rsc-online"]))
        #expect(plan.failedLoads.map(\.id) == ["eng-online"])
        #expect(plan.translations.map(\.id) == [AppModel.defaultTranslationID, "rsc-online"])
        #expect(plan.typedIn?.translation.id == AppModel.defaultTranslationID)
        let fetches = loader.control.fetches(of: "rsc-online")
        #expect(fetches.count == 2)
        #expect(fetches.first?.contains(psalm(3, 2)) == true, "eng's 3:1 is rsc's 3:2")
        #expect(fetches.last?.contains(psalm(3, 1)) == true, "typed in rsc now")
        #expect(fetches.last?.contains(psalm(3, 2)) == false)
    }

    /// Both fail: language 2 is left out and language 1 replaced, the sentences in language order.
    @Test func bothFetchesFailingLeaveTheDefaultAlone() async throws {
        let loader = Loader()
        loader.control.fail("eng-online", with: Unreachable())
        loader.control.fail("rsc-online", with: Refused())
        let plan = await plan(loader.planner(), workspace("Ин 3:16", ["eng-online", "rsc-online"]))
        #expect(plan.failedLoads.map(\.id) == ["eng-online", "rsc-online"])
        #expect(plan.translations.map(\.id) == [AppModel.defaultTranslationID])
        #expect(plan.problem == nil)
    }

    /// A failed fetch isn't remembered: the next plan fetches again, over the index loaded once.
    @Test func aFailedFetchIsTriedAgainByTheNextPlan() async throws {
        let loader = Loader()
        let planner = loader.planner()
        loader.control.fail("rsc-online", with: Refused())
        let first = await plan(planner, workspace("Ин 3:16", ["local", "rsc-online"]))
        #expect(first.failedLoads.map(\.id) == ["rsc-online"])
        loader.control.fail("rsc-online", with: nil)
        let second = await plan(planner, workspace("Ин 3:16", ["local", "rsc-online"]))
        #expect(second.failedLoads.isEmpty)
        #expect(second.translations.map(\.id) == ["local", "rsc-online"])
        #expect(loader.count(of: "rsc-online") == 1)
    }

    /// A fetch error naming an ID the planner didn't load (a source that names itself otherwise)
    /// can't be dropped, so the plan ends with the fetch's sentence instead of fetching forever.
    @Test(.timeLimit(.minutes(1))) func aFetchErrorNamingNoLoadedTranslationEndsThePlan() async {
        let loader = Loader()
        loader.control.fail("renamed-online", with: Refused())
        let plan = await plan(loader.planner(), workspace("Ин 3:16", ["alias-online"]))
        #expect(plan.problem == "The made-up service refuses this translation")
        #expect(plan.output == nil)
        #expect(loader.control.fetches(of: "renamed-online").count == 1)
    }

    /// While the theme is read nothing is built, so nothing is fetched.
    @Test func nothingIsFetchedWithoutATheme() async {
        let loader = Loader()
        let plan = await loader.planner().plan(workspace("Ин 3:16", ["rsc-online"]), theme: nil, themeFile: "Theme")
        #expect(plan.translations.map(\.id) == ["rsc-online"])
        #expect(loader.control.fetches(of: "rsc-online").isEmpty)
    }

    // MARK: - Loads that fail

    /// A load failing with a failure that may pass isn't remembered: the next plan loads again.
    @Test func aTransientLoadFailureIsTriedAgain() async {
        let loader = Loader()
        let planner = loader.planner()
        loader.failLoad("rsc-online", with: Unreachable())
        let first = await plan(planner, workspace("Ин 3:16", ["local", "rsc-online"]))
        #expect(first.failedLoads.map(\.id) == ["rsc-online"])
        loader.failLoad("rsc-online", with: nil)
        let second = await plan(planner, workspace("Ин 3:16", ["local", "rsc-online"]))
        #expect(second.failedLoads.isEmpty)
        #expect(loader.count(of: "rsc-online") == 2)
    }

    /// Any other failed load is remembered, as before: the next plan doesn't load it again.
    @Test func aLastingLoadFailureIsRemembered() async {
        let loader = Loader()
        let planner = loader.planner()
        loader.failLoad("rsc-online", with: Refused())
        _ = await plan(planner, workspace("Ин 3:16", ["local", "rsc-online"]))
        loader.failLoad("rsc-online", with: nil)
        let second = await plan(planner, workspace("Ин 3:16", ["local", "rsc-online"]))
        #expect(second.failedLoads.map(\.id) == ["rsc-online"])
        #expect(loader.count(of: "rsc-online") == 1)
    }

    /// `forgetFailures(where:)` drops the remembered failures it picks, and says which.
    @Test func forgettingFailuresByARuleLoadsThemAgain() async {
        let loader = Loader()
        let planner = loader.planner()
        loader.failLoad("rsc-online", with: Refused())
        _ = await plan(planner, workspace("Ин 3:16", ["local", "rsc-online"]))
        loader.failLoad("rsc-online", with: nil)
        #expect(planner.forgetFailures { $0.hasSuffix("-online") } == ["rsc-online"])
        let next = await plan(planner, workspace("Ин 3:16", ["local", "rsc-online"]))
        #expect(next.failedLoads.isEmpty)
    }
}
