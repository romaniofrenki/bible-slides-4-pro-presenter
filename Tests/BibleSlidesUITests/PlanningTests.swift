import BibleSlidesUI
import BibleSources
import Foundation
import SlidesCore
import Testing

/// Planning off the main actor: the newest change wins, and what can't be planned is said in words.
@MainActor
struct PlanningTests {
    let harness: Harness

    init() throws {
        harness = try Harness()
    }

    /// Review focus 1. The first plan blocks in the measurer on chapter 4's verses; the second, of
    /// the fixed entry, doesn't. The first is let go only once the second is shown, so it finishes
    /// last, and must not replace it.
    @Test(.timeLimit(.minutes(1)))
    func aSlowOlderPlanNeverReplacesANewerOne() async {
        let gate = GateMeasurer(blockingOn: "И 4:")
        let model = await harness.model(measurer: gate)
        model.pasteText = "Ин 4:1"
        model.readList()
        #expect(model.isPlanning)
        let id = model.entries[0].id
        model.fix(id, text: "Ин 3:16")
        await waitUntil { !model.isPlanning }
        #expect(model.groups.map(\.name) == ["Иоанна 3:16"])

        gate.open()
        await model.settled()
        #expect(model.groups.map(\.name) == ["Иоанна 3:16"])
        #expect(model.entries.map(\.text) == ["Ин 3:16"])
        #expect(!model.isPlanning)
    }

    @Test(.timeLimit(.minutes(1)))
    func settledWaitsForEveryPlanStillRunning() async {
        let gate = GateMeasurer(blockingOn: "И 4:")
        let model = await harness.model(measurer: gate)
        await model.read("Ин 3:16")
        model.fix(model.entries[0].id, text: "Ин 4:1")
        #expect(model.isPlanning)
        gate.open()
        await model.settled()
        #expect(!model.isPlanning)
        #expect(model.groups.map(\.name) == ["Иоанна 4:1"])
    }

    @Test func aBuildErrorBecomesTheProblemAndClearsOnTheFix() async {
        let model = await harness.model()
        await model.read("Ин 3:16")
        model.setTranslations([], typedIn: nil)
        await model.settled()
        #expect(model.problem != nil)
        #expect(model.output == nil)
        // The list stays editable while nothing can be planned.
        model.add("Ин 4:1", after: nil)
        #expect(model.entries.count == 2)

        model.setTranslations(["one"], typedIn: nil)
        await model.settled()
        #expect(model.problem == nil)
        #expect(model.groups.map(\.name) == ["Иоанна 3:16", "Иоанна 4:1"])
    }

    /// A translation that can't be loaded doesn't stop the plan: language 1's is replaced by the
    /// default for the plan, and the bar names it.
    @Test func aTranslationThatCantBeLoadedIsNamedAndThePlanGoesAhead() async {
        let model = await harness.model()
        await model.read("Ин 3:16")
        model.setTranslations(["broken"], typedIn: nil)
        await model.settled()
        #expect(model.problem == nil)
        #expect(model.output != nil)
        #expect(model.translations.map(\.id) == [BundledTranslations.ids[0]])
        #expect(model.problemNotice?.sentence.hasPrefix("Can't load the translation \"broken\"") == true)
    }

    /// A translation is loaded when it is first chosen, once, and kept for every later plan: once
    /// loaded, its file can go and it still plans; `broken`, tried once, stays broken after its
    /// file is mended.
    @Test func translationsAreLoadedOnceAndKept() async throws {
        let model = await harness.model()
        await model.read("Ин 3:16")
        model.setMode(.onePerVerse)
        model.setTranslations(["one", "two"], typedIn: nil)
        model.setTranslations(["one"], typedIn: nil)
        model.setTranslations(["broken"], typedIn: nil)
        await model.settled()
        #expect(model.problemNotice?.sentence.contains("\"broken\"") == true)

        try harness.store.removeImported("two")
        var mended = testTranslations["one"]!
        mended.info.id = "broken"
        try harness.importTranslation(mended)
        model.setTranslations(["two", "broken"], typedIn: nil)
        await model.settled()
        #expect(model.problemNotice?.sentence.contains("\"broken\"") == true, "`broken` isn't tried again")
        model.setTranslations(["one", "two"], typedIn: nil)
        await model.settled()
        #expect(model.problem == nil, "`two` is kept though its file is gone")
        #expect(model.translations.map(\.id) == ["one", "two"])
    }
}

