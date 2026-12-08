@testable import BibleSlidesUI
import BibleSources
import Foundation
import SlidesCore
import Testing

/// The planner's shared loads: plans that overlap and need the same translation load it once.
struct PlannerLoadTests {
    /// Counts the loads, by ID; each takes a moment, so overlapping plans all ask while the first
    /// load is still running.
    final class CountingLoader: @unchecked Sendable {
        private let lock = NSLock()
        private var counts: [String: Int] = [:]

        func count(of id: String) -> Int { lock.withLock { counts[id] ?? 0 } }

        /// The IDs whose load fails, as an ID the catalog doesn't know.
        var failing: Set<String> = []

        func load(_ id: String) async throws -> any VerseSource {
            lock.withLock { counts[id, default: 0] += 1 }
            if failing.contains(id) { throw TranslationCatalogError.unknownID(id) }
            try await Task.sleep(for: .milliseconds(50))
            return try #require(testTranslations[id])
        }
    }

    @Test func overlappingPlansNeedingTheSameTranslationLoadItOnce() async {
        let loader = CountingLoader()
        let planner = Planner(loadTranslation: { try await loader.load($0) }, measurer: fakeMeasurer)
        let workspace = Workspace(job: Job(name: "Test", list: "Ин 3:16"), translationIDs: ["one"])
        let plans = await withTaskGroup(of: Planner.Plan.self) { group in
            for _ in 0..<8 {
                group.addTask { await planner.plan(workspace, theme: nil, themeFile: "Theme") }
            }
            return await group.reduce(into: []) { $0.append($1) }
        }
        #expect(plans.count == 8)
        #expect(plans.allSatisfy { $0.problem == nil && $0.translations.map(\.id) == ["one"] })
        #expect(loader.count(of: "one") == 1)
    }

    /// Language 1 is the default translation and can't be loaded: there is nothing to stand in
    /// for it, so nothing is planned and the load's sentence is the problem. It is tried once.
    @Test func aDefaultLanguage1ThatCantBeLoadedIsTheProblem() async {
        let loader = CountingLoader()
        loader.failing = [AppModel.defaultTranslationID]
        let planner = Planner(loadTranslation: { try await loader.load($0) }, measurer: fakeMeasurer)
        let workspace = Workspace(job: Job(name: "Test", list: "Ин 3:16"), translationIDs: [AppModel.defaultTranslationID, "one"])
        let plan = await planner.plan(workspace, theme: .success(PreviewFixtures.theme), themeFile: "Theme")
        #expect(plan.problem == "No translation \"\(AppModel.defaultTranslationID)\"")
        #expect(plan.output == nil)
        #expect(plan.translations.isEmpty)
        #expect(plan.failedLoads.map(\.id) == [AppModel.defaultTranslationID])
        #expect(loader.count(of: AppModel.defaultTranslationID) == 1)
        #expect(loader.count(of: "one") == 0, "nothing is planned, so language 2 isn't loaded")
    }
}
