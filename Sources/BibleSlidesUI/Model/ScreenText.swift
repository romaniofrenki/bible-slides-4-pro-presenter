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

    /// Why nothing can be planned, as the bar across a pane shows it; else the chosen translations
    /// the plan went ahead without, with the catalog's reasons under them; else the notice that a
    /// remembered translation wasn't found; nil when there is none.
    public var problemNotice: ProblemNotice? {
        guard let problem else {
            let failures = shownLoadFailures
            if !failures.isEmpty {
                return ProblemNotice(sentence: loadNotice(failures), detail: failures.map(\.sentence).joined(separator: "; "),
                                     offersThemeChoice: false)
            }
            return fallbackNotice.map { ProblemNotice(sentence: $0, detail: nil, offersThemeChoice: false) }
        }
        return ProblemNotice(sentence: problem, detail: themeProblem.map { "Looked for \($0.shownPath)" },
                             offersThemeChoice: themeProblem != nil, offersMapping: problemIsTheMapping)
    }

    /// The chosen translations the newest plan went without, in language order; none while
    /// nothing can be planned.
    private var shownLoadFailures: [Planner.FailedLoad] {
        problem == nil ? failedLoads.filter { workspace.translationIDs.contains($0.id) } : []
    }

    /// `Can't load the translation "Made-up Notes": ` and what the plan did instead: `using
    /// "Синодальный перевод" instead` when language 1's is replaced and two languages are still
    /// planned; `showing language 1 only` when language 2's is left out; `showing "Синодальный
    /// перевод" only` when language 1's is replaced and one language is left (language 2 was the
    /// default already, or failed too). Named as the listing names them, else by their IDs.
    private func loadNotice(_ failures: [Planner.FailedLoad]) -> String {
        let names = Self.quotedList(failures.map { translationName($0.id) })
        let outcome = if !languageWasLeftOut { "using \"\(Self.defaultTranslationName)\" instead" }
            else if failures.contains(where: { $0.id == language1ID }) { "showing \"\(Self.defaultTranslationName)\" only" }
            else { "showing language 1 only" }
        return "Can't load the translation\(failures.count == 1 ? "" : "s") \(names): \(outcome)"
    }

    /// The newest plan holds fewer languages than were chosen: a translation that couldn't be
    /// loaded was left out, or language 1's stand-in is language 2 already.
    var languageWasLeftOut: Bool {
        problem == nil && !translations.isEmpty && translations.count < workspace.translationIDs.count
    }

    /// The Export sheet's first things to look at, one per chosen translation that couldn't be
    /// loaded: `Language 2 "Made-up Notes"`, `Can't be loaded: the file holds language 1 only`;
    /// for language 1, the one the file uses in its place (`…: the file holds "Синодальный
    /// перевод" only` when that leaves one language). None while nothing can be planned.
    var translationLoadItems: [ExportSheet.Item] {
        let failures = shownLoadFailures
        return failures.map { failed in
            let name = translationName(failed.id)
            let isLanguage1 = failed.id == language1ID
            let fallback = Self.defaultTranslationName
            let outcome = if !isLanguage1 { "the file holds language 1 only" }
                else if languageWasLeftOut && failures.count == 1 { "the file holds \"\(fallback)\" only" }
                else { "the file uses \"\(fallback)\" in place of \"\(name)\"" }
            return ExportSheet.Item(text: "Language \(isLanguage1 ? 1 : 2) \"\(name)\"", sentence: "Can't be loaded: " + outcome,
                                    place: .translations)
        }
    }

    /// A translation's name as the listing names it, else its ID.
    func translationName(_ id: String) -> String {
        listedTranslations?.first { $0.id == id }?.name ?? id
    }

    /// The View menu's item for the inspector.
    public var inspectorMenuTitle: String {
        inspectorIsOpen ? "Hide Inspector" : "Show Inspector"
    }

    /// The Review heading's count at its trailing edge (`5 references`, `1 reference`); nil for an
    /// empty list.
    public var reviewCountText: String? {
        let count = workspace.job.entries.count
        return count == 0 ? nil : Self.counted(count, "reference")
    }

    /// The Review pane's one sentence when the list has no entries.
    public var reviewEmptyText: String? {
        workspace.job.entries.isEmpty ? "The list is empty. Add a reference below." : nil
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

    /// The status bar's parts, in order: the theme's name, the preset in use for the list's number
    /// of languages, and the counts (`4 groups, 9 slides`), left out while there are no slides.
    public var statusParts: [String] { statusLines[0] }

    /// The status bar's lines to try, widest first, for a bar too narrow for all its parts:
    /// `statusParts`, then without the preset, then without the theme; the counts stay to the last.
    public var statusLines: [[String]] {
        let preset = workspace.translationIDs.count > 1 ? presetsInUse.two : presetsInUse.one
        let groups = preview.groups
        guard !groups.isEmpty else { return [[themeName, preset.preset.name], [themeName]] }
        let counts = Self.counted(groups.count, "group") + ", " + Self.counted(groups.reduce(0) { $0 + $1.slides.count }, "slide")
        return [[themeName, preset.preset.name, counts], [themeName, counts], [counts]]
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
