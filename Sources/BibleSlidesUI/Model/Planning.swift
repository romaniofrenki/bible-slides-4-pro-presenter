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
        /// Each box's language with two translations (`Job.Resources.boxLanguages`), so an
        /// issue's sentence names it; empty with one.
        var boxLanguages: [Box.ID: Slot.Language] = [:]
        /// Per entry, the units whose decision by hand changes nothing (SPL-4): the entry's
        /// slides are the same without it. Only decisions on units its passage has.
        var idleDecisions: [ListEntry.ID: Set<VerseUnitID>] = [:]
    }

    private let loadTranslation: @Sendable (String) throws -> any VerseSource
    private let measurer: any Measurer
    /// Guards `loaded`; held while a translation loads, so each loads once.
    private let lock = NSLock()
    /// Each translation tried, or why it couldn't be loaded: it isn't tried again. A loaded one
    /// stays in memory (the KJV is 4.6 MB) on purpose: choosing it again replans at once.
    private var loaded: [String: Result<any VerseSource, any Error>] = [:]

    init(loadTranslation: @escaping @Sendable (String) throws -> any VerseSource, measurer: any Measurer) {
        self.loadTranslation = loadTranslation
        self.measurer = measurer
    }

    /// `theme`: nil while it is read, which plans nothing but loads the translations.
    /// `themeFile`: the theme file's name, for the sentences about the theme. `presets`: the
    /// presets in use for one language and for two.
    func plan(_ workspace: Workspace, theme: Result<Theme, ThemeProblem>?, themeFile: String,
              presets: (one: SlotPreset, two: SlotPreset) = (.basicThemeSingle, .basicThemeDouble)) -> Plan {
        let sources: [any VerseSource]
        do {
            sources = try workspace.translationIDs.map(source)
        } catch {
            return Plan(problem: Explanation.sentence(of: error, themeFile: themeFile).capitalizedSentence)
        }
        let translations = sources.map(\.translation)
        let typedIn = workspace.typedInID.flatMap { workspace.translationIDs.firstIndex(of: $0) }.map { sources[$0] }
        var plan = Plan(translations: translations, typedIn: typedIn ?? sources.first)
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
                let output = try workspace.job.build(with: resources)
                plan.output = output
                plan.idleDecisions = Self.idleDecisions(of: workspace.job, output: output, resources: resources)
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

    /// Each decision that changes nothing: the entry planned again without it gives the same
    /// slides. One plan of one entry per decision, only for the units that have one.
    private static func idleDecisions(of job: Job, output: Job.Output,
                                      resources: Job.Resources) -> [ListEntry.ID: Set<VerseUnitID>] {
        var idle: [ListEntry.ID: Set<VerseUnitID>] = [:]
        for entry in job.entries where !entry.overrides.isEmpty {
            guard case .planned(let passage) = output.results[entry.id],
                  let group = output.deck.groups.first(where: { $0.entryID == entry.id }) else { continue }
            let planned = group.slides.map(\.unitIDs)
            for unit in entry.overrides.keys where passage.units.contains(where: { $0.id == unit }) {
                var alone = job
                alone.entries = [entry]
                alone.entries[0].overrides[unit] = nil
                // The same resources built this entry once already; a failure counts as a change.
                if let slides = try? alone.build(with: resources).deck.groups.first?.slides,
                   slides.map(\.unitIDs) == planned {
                    idle[entry.id, default: []].insert(unit)
                }
            }
        }
        return idle
    }

    private func source(_ id: String) throws -> any VerseSource {
        try lock.withLock {
            if let result = loaded[id] { return try result.get() }
            let result = Result { try loadTranslation(id) }
            loaded[id] = result
            return try result.get()
        }
    }
}
