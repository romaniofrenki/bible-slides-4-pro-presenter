import BibleSources
import Foundation
import SlidesCore

/// Why nothing can be planned, across the top of a pane.
public struct ProblemNotice: Equatable, Sendable {
    public var sentence: String
    /// `Looked for ~/…`: the theme file looked for, when the theme file is the problem.
    public var detail: String?
    /// `Choose Theme File…` is offered: another theme file would help.
    public var offersThemeChoice: Bool
    /// `Edit Mapping…` is to be offered: the plan failed on the preset in use, which doesn't fit the theme (TH-4). The
    /// action comes with the theme sheet (E07-T08); until then no view shows it.
    public var offersMapping: Bool

    public init(sentence: String, detail: String?, offersThemeChoice: Bool, offersMapping: Bool = false) {
        self.sentence = sentence
        self.detail = detail
        self.offersThemeChoice = offersThemeChoice
        self.offersMapping = offersMapping
    }
}

/// What the screens show that needs a rule. The views read these and nothing else computes.
extension AppModel {
    /// `Read the List` is on on Paste once there is text to read and the theme has been read, and
    /// not while the theme sheet is open. In the workspace the pasted text is still there, but
    /// reading it again would drop the edits.
    public var canReadList: Bool {
        screen == .paste && themeSheet == nil && !isReadingTheme && !pasteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// `Open List…` (⌘O) is on on Paste, while the theme sheet isn't open: like a dropped file,
    /// the chosen file goes to `dropFile`.
    public var canOpenList: Bool { screen == .paste && themeSheet == nil }

    /// The one line Paste shows while the theme is read (macOS may be asking whether the app may
    /// read the Documents folder); nil once it is read.
    public var themeReadingText: String? {
        isReadingTheme ? "Reading the theme file \"\(themeFile.lastPathComponent)\"…" : nil
    }

    /// Why nothing can be planned, as the bar across a pane shows it; else the chosen translation
    /// the plan went ahead without, with the catalog's reason under it; else the notice that a
    /// remembered translation wasn't found; nil when there is none.
    public var problemNotice: ProblemNotice? {
        guard let problem else {
            if let failedLoad, workspace.translationIDs.contains(failedLoad.id) {
                return ProblemNotice(sentence: loadNotice(failedLoad.id), detail: failedLoad.sentence, offersThemeChoice: false)
            }
            return fallbackNotice.map { ProblemNotice(sentence: $0, detail: nil, offersThemeChoice: false) }
        }
        return ProblemNotice(sentence: problem, detail: themeProblem.map { "Looked for \($0.shownPath)" },
                             offersThemeChoice: themeProblem != nil, offersMapping: problemIsTheMapping)
    }

    /// `Can't load the translation "Made-up Notes": showing language 1 only` for language 2;
    /// `…: using "Синодальный перевод" instead` for language 1. Named as the listing names it,
    /// else by its ID.
    private func loadNotice(_ id: String) -> String {
        let name = translationName(id)
        let fallback = BundledTranslations.names[Self.defaultTranslationID] ?? Self.defaultTranslationID
        let instead = id == language1ID ? "using \"\(fallback)\" instead" : "showing language 1 only"
        return "Can't load the translation \"\(name)\": \(instead)"
    }

    /// Language 2 was chosen and the newest plan went without it: the file holds language 1 only.
    var language2WasLeftOut: Bool {
        guard let failedLoad, let second = language2ID else { return false }
        return failedLoad.id == second && problem == nil
    }

    /// The Export sheet's first thing to look at when the chosen translation couldn't be loaded:
    /// `Language 2 "Made-up Notes"`, `Can't be loaded: the file holds language 1 only`; for
    /// language 1, the one the file uses in its place. Not while nothing can be planned.
    var translationLoadItem: ExportSheet.Item? {
        guard problem == nil, let failedLoad, workspace.translationIDs.contains(failedLoad.id) else { return nil }
        let name = translationName(failedLoad.id)
        let isLanguage1 = failedLoad.id == language1ID
        let fallback = BundledTranslations.names[Self.defaultTranslationID] ?? Self.defaultTranslationID
        let outcome = isLanguage1 ? "the file uses \"\(fallback)\" in place of \"\(name)\"" : "the file holds language 1 only"
        return ExportSheet.Item(text: "Language \(isLanguage1 ? 1 : 2) \"\(name)\"", sentence: "Can't be loaded: " + outcome,
                                place: .translations)
    }

    /// A translation's name as the listing names it, else its ID.
    func translationName(_ id: String) -> String {
        listedTranslations?.first { $0.id == id }?.name ?? id
    }

    /// The View menu's item for the inspector.
    public var inspectorMenuTitle: String {
        inspectorIsOpen ? "Hide Inspector" : "Show Inspector"
    }

    /// The Review pane's one sentence when the list has no entries.
    public var reviewEmptyText: String? {
        workspace.job.entries.isEmpty ? "The list is empty. Add a reference below." : nil
    }

    /// `2 need attention`; nil when none does.
    public var attentionText: String? {
        switch attentionCount {
        case 0: nil
        case 1: "1 needs attention"
        case let count: "\(count) need attention"
        }
    }

    /// The Preview pane's one sentence when it has no slides to show.
    public var previewEmptyText: String? {
        if let reading = themeReadingText { return reading }
        if themeProblem != nil { return "No slides until the theme file can be read." }
        if problem != nil { return "No slides until the problem above is solved." }
        guard let output else { return "Nothing planned yet." }
        if !output.deck.groups.isEmpty { return nil }
        return workspace.job.entries.isEmpty ? "No slides yet: the list is empty."
            : "None of the entries gives slides. Fix or remove the marked ones."
    }

    // MARK: - Words

    /// `1 slide`, `2 slides`. English plurals only: a language with other plural forms needs
    /// its own rule here.
    nonisolated static func counted(_ count: Int, _ noun: String) -> String {
        "\(count) \(count == 1 ? noun : noun + "s")"
    }
}

extension ThemeProblem {
    /// The file it looked for, with the home folder as `~`.
    public var shownPath: String {
        (file.path as NSString).abbreviatingWithTildeInPath
    }
}

extension String {
    /// A sentence as the screens show it: the core's and the format module's sentences start
    /// lowercase, to follow a label in the command-line tool's report.
    var capitalizedSentence: String {
        prefix(1).uppercased() + dropFirst()
    }
}
