import BibleSlidesUI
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

    @Test func aTranslationThatCantBeLoadedIsTheProblem() async {
        let model = await harness.model()
        model.setTranslations(["broken"], typedIn: nil)
        await model.settled()
        #expect(model.problem != nil)
        #expect(model.output == nil)
    }

    /// A translation is loaded when it is first chosen, once (`broken` is tried once), and kept for
    /// every later plan; one never chosen (`other`) is never loaded: the pickers' names don't need it.
    @Test func translationsAreLoadedOnceAndKept() async {
        let loads = Tally()
        var dependencies = harness.dependencies()
        let load = dependencies.loadTranslation
        dependencies.loadTranslation = { id in
            loads.add(id)
            return try load(id)
        }
        let model = AppModel(dependencies)
        await model.settled()
        await model.read("Ин 3:16")
        model.setMode(.onePerVerse)
        model.setTranslations(["one", "two"], typedIn: nil)
        model.setTranslations(["one"], typedIn: nil)
        model.setTranslations(["broken"], typedIn: nil)
        await model.settled()
        model.setTranslations(["two", "broken"], typedIn: nil)
        await model.settled()
        #expect(loads.counts == ["one": 1, "two": 1, "broken": 1])
    }
}

/// How often each ID was seen.
final class Tally: @unchecked Sendable {
    private let lock = NSLock()
    private var seen: [String: Int] = [:]
    var counts: [String: Int] { lock.withLock { seen } }
    func add(_ id: String) { lock.withLock { seen[id, default: 0] += 1 } }
}

