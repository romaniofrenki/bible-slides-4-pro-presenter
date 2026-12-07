import Foundation
import SlidesCore

/// The work of one plan, done off the main actor: the workspace's translations, loaded once each
/// and kept for later plans, and its job built over them and the theme. Safe to call from several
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
        /// Every translation that can be chosen and loaded, in the order they are known.
        var choices: [TranslationInfo] = []
    }

    private let known: [String]
    private let loadTranslation: @Sendable (String) throws -> any VerseSource
    private let measurer: any Measurer
    /// Guards `loaded`; held while a translation loads, so each loads once.
    private let lock = NSLock()
    /// Each translation tried, or why it couldn't be loaded: it isn't tried again.
    private var loaded: [String: Result<any VerseSource, any Error>] = [:]

    /// `known`: the translations that can be chosen; each is loaded once, for its name.
    init(known: [String], loadTranslation: @escaping @Sendable (String) throws -> any VerseSource,
         measurer: any Measurer) {
        self.known = known
        self.loadTranslation = loadTranslation
        self.measurer = measurer
    }

    /// `theme`: nil while it is read, which plans nothing but loads the translations.
    /// `themeFile`: the theme file's name, for the sentences about the theme.
    func plan(_ workspace: Workspace, theme: Result<Theme, ThemeProblem>?, themeFile: String) -> Plan {
        let choices = known.compactMap { try? source($0).translation }
        let sources: [any VerseSource]
        do {
            sources = try workspace.translationIDs.map(source)
        } catch {
            return Plan(problem: Explanation.sentence(of: error, themeFile: themeFile).capitalizedSentence,
                        choices: choices)
        }
        let translations = sources.map(\.translation)
        let typedIn = workspace.typedInID.flatMap { workspace.translationIDs.firstIndex(of: $0) }.map { sources[$0] }
        var plan = Plan(translations: translations, typedIn: typedIn ?? sources.first, choices: choices)
        switch theme {
        case nil:
            break
        case .failure(let problem):
            plan.problem = problem.sentence
        case .success(let theme):
            let resources = Job.Resources(sources: sources, typedIn: typedIn, theme: theme, measurer: measurer)
            do {
                plan.output = try workspace.job.build(with: resources)
            } catch {
                plan.problem = Explanation.sentence(of: error, themeFile: themeFile).capitalizedSentence
            }
        }
        return plan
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
