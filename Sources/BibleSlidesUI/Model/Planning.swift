import Foundation
import SlidesCore

/// The work of one plan, done off the main actor: the workspace's translations, loaded when first
/// chosen and kept for later plans, and its job built over them and the theme. Safe to call from several
/// plans at once; it never throws: what stops the build is the plan's `problem`.
final class Planner: @unchecked Sendable {
    /// What one plan gives.
    struct Plan: Sendable {
        /// The job's output; nil when nothing could be planned.
        var output: Job.Output?
        /// Why nothing could be planned, in one sentence.
        var problem: String?
        /// The workspace's translations, those that could be loaded, in language order.
        var translations: [TranslationInfo] = []
        /// The translation the list is typed in: its book names name an ambiguous book's candidates.
        var typedIn: (any VerseSource)?
        /// Each box of the deck's preset and its slot, so the preview can name a marked box.
        var slots: [Box.ID: Slot] = [:]
        /// The build failed on the mapping: the preset in use doesn't fit the theme (a layout or
        /// box it can't find, or no box for a language).
        var failedOnMapping = false
        /// Each chosen translation that couldn't be loaded and why, in one sentence, in language
        /// order; empty when all could. The plan went ahead without them (`plan`); the catalog
        /// lists them as unavailable from then on.
        var failedLoads: [FailedLoad] = []
        /// Each box's language with two translations (`Job.Resources.boxLanguages`), so an
        /// issue's sentence names it; empty with one.
        var boxLanguages: [Box.ID: Slot.Language] = [:]
        /// What the deck was built with, for `idleDecisions` after it is shown; nil when nothing
        /// was built.
        var resources: Job.Resources?
    }

    /// A chosen translation that couldn't be loaded, and the catalog's sentence.
    struct FailedLoad: Equatable, Sendable {
        var id: String
        var sentence: String
    }

    private let loadTranslation: @Sendable (String) async throws -> any VerseSource
    private let measurer: any Measurer
    /// Guards `loads` and `failed`.
    private let lock = NSLock()
    /// Each translation's load, started by the first plan that needs it and awaited by every
    /// later one, so each loads once; one that failed isn't tried again. A loaded one stays in
    /// memory (the KJV is 4.6 MB) on purpose: choosing it again replans at once.
    private var loads: [String: Task<any VerseSource, any Error>] = [:]
    /// The IDs whose load in `loads` failed.
    private var failed: Set<String> = []
    /// Guards `idle`.
    private let idleLock = NSLock()
    /// Each entry's idle decisions, with what they were worked out from: an entry whose key is the
    /// same costs nothing next time. Only the entries of the newest call are kept.
    private var idle: [ListEntry.ID: (key: IdleKey, units: Set<VerseUnitID>)] = [:]

    /// `loadTranslation`: the catalog's load; called off the main actor, once per ID.
    init(loadTranslation: @escaping @Sendable (String) async throws -> any VerseSource, measurer: any Measurer) {
        self.loadTranslation = loadTranslation
        self.measurer = measurer
    }

    /// A chosen translation that can't be loaded doesn't stop the plan: language 2's is left out,
    /// and language 1's is replaced by the default translation, for this plan only (`failedLoads`
    /// says which). Language 1 with no stand-in that loads (the default is language 1, or can't be
    /// loaded either) stops it: the last load's sentence is the problem, and nothing is planned. The workspace isn't changed. `theme`: nil while it is read, which plans
    /// nothing but loads the translations.
    /// `themeFile`: the theme file's name, for the sentences about the theme. `presets`: the
    /// presets in use for one language and for two.
    func plan(_ workspace: Workspace, theme: Result<Theme, ThemeProblem>?, themeFile: String,
              presets: (one: SlotPreset, two: SlotPreset) = (.basicThemeSingle, .basicThemeDouble)) async -> Plan {
        // The IDs planned, beside their sources: language 1's may be the default instead.
        var ids: [String] = []
        var sources: [any VerseSource] = []
        var failedLoads: [FailedLoad] = []
        for (index, chosen) in workspace.translationIDs.enumerated() {
            let candidates = index > 0 ? [chosen]
                : chosen == AppModel.defaultTranslationID ? [chosen] : [chosen, AppModel.defaultTranslationID]
            for id in candidates where !ids.contains(id) {
                do {
                    sources.append(try await source(id))
                    ids.append(id)
                    break
                } catch {
                    let sentence = Explanation.sentence(of: error, themeFile: themeFile).capitalizedSentence
                    if id == chosen { failedLoads.append(FailedLoad(id: id, sentence: sentence)) }
                    if index == 0 && id == candidates.last { return Plan(problem: sentence, failedLoads: failedLoads) }
                }
            }
        }
        let translations = sources.map(\.translation)
        let typedIn = workspace.typedInID.flatMap { ids.firstIndex(of: $0) }.map { sources[$0] }
        var plan = Plan(translations: translations, typedIn: typedIn ?? sources.first, failedLoads: failedLoads)
        switch theme {
        case nil:
            break
        case .failure(let problem):
            plan.problem = problem.sentence
        case .success(let theme):
            let resources = Job.Resources(sources: sources, typedIn: typedIn, theme: theme,
                                          presetForOneLanguage: presets.one, presetForTwoLanguages: presets.two,
                                          measurer: measurer)
            plan.slots = resources.boxSlots
            plan.boxLanguages = resources.boxLanguages
            do {
                plan.output = try workspace.job.build(with: resources)
                plan.resources = resources
            } catch {
                plan.problem = Explanation.sentence(of: error, themeFile: themeFile).capitalizedSentence
                plan.failedOnMapping = switch error {
                case is SlotPresetError, SlidePlannerError.noBox: true
                default: false
                }
            }
        }
        return plan
    }

    /// Drops what is remembered of the translation `id`, so the next plan that needs it loads it
    /// again: for a translation whose file was removed, imported again or numbered differently.
    func forget(_ id: String) {
        lock.withLock {
            loads[id] = nil
            failed.remove(id)
        }
    }

    /// Drops the failed loads among `ids` and returns their IDs, so the next plan that needs one
    /// loads it again: for sources a listing shows as available again (an installed Bible whose
    /// file changed since it failed).
    func forgetFailures(among ids: Set<String>) -> Set<String> {
        lock.withLock {
            let dropped = failed.intersection(ids)
            for id in dropped { loads[id] = nil }
            failed.subtract(dropped)
            return dropped
        }
    }

    /// Per entry, the units whose decision by hand changes nothing (SPL-4): the entry planned
    /// again without it gives the same slides. Only decisions on units its passage has. Called
    /// after the deck is shown, off the main actor: one plan of one entry per decision, and none
    /// for an entry whose text, mode, decisions, the list's settings and the resources are as in
    /// the last call.
    func idleDecisions(of job: Job, output: Job.Output, resources: Job.Resources) -> [ListEntry.ID: Set<VerseUnitID>] {
        let known = idleLock.withLock { idle }
        var found: [ListEntry.ID: (key: IdleKey, units: Set<VerseUnitID>)] = [:]
        for entry in job.entries where !entry.overrides.isEmpty {
            guard case .planned(let passage) = output.results[entry.id],
                  let group = output.deck.groups.first(where: { $0.entryID == entry.id }) else { continue }
            let key = IdleKey(entry: entry, job: job, resources: resources)
            if let cached = known[entry.id], cached.key == key {
                found[entry.id] = cached
                continue
            }
            let planned = group.slides.map(\.unitIDs)
            var units: Set<VerseUnitID> = []
            for unit in entry.overrides.keys where passage.units.contains(where: { $0.id == unit }) {
                var alone = job
                alone.entries = [entry]
                alone.entries[0].overrides[unit] = nil
                // The same resources built this entry once already; a failure counts as a change.
                if let slides = try? alone.build(with: resources).deck.groups.first?.slides,
                   slides.map(\.unitIDs) == planned {
                    units.insert(unit)
                }
            }
            found[entry.id] = (key, units)
        }
        idleLock.withLock { idle = found }
        return found.mapValues(\.units).filter { !$0.value.isEmpty }
    }

    /// All an entry's plan depends on but its color: the same key, the same idle decisions.
    private struct IdleKey: Equatable {
        var text: String
        var mode: SplitMode?
        var overrides: [VerseUnitID: BreakDecision]
        /// The list's settings: the job without its entries.
        var settings: Job
        var translations: [String]
        var typedIn: String?
        var presets: [SlotPreset]
        var theme: Theme

        init(entry: ListEntry, job: Job, resources: Job.Resources) {
            text = entry.text
            mode = entry.mode
            overrides = entry.overrides
            settings = job
            settings.entries = []
            translations = resources.sources.map(\.translation.id)
            typedIn = resources.typedIn?.translation.id
            presets = [resources.presetForOneLanguage, resources.presetForTwoLanguages]
            theme = resources.theme
        }
    }

    private func source(_ id: String) async throws -> any VerseSource {
        let load = lock.withLock {
            if let started = loads[id] { return started }
            let loadTranslation = loadTranslation
            let started = Task { try await loadTranslation(id) }
            loads[id] = started
            return started
        }
        do {
            return try await load.value
        } catch {
            // Only while it is still the load kept: one forgotten meanwhile isn't marked.
            lock.withLock { if loads[id] == load { failed.insert(id) } }
            throw error
        }
    }
}
