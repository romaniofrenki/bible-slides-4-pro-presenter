import Foundation
import SlidesCore

/// One row of the Review pane: an entry of the list and what became of it, in words.
public struct ReviewRow: Identifiable, Equatable, Sendable {
    public let id: ListEntry.ID
    /// The entry as typed.
    public var text: String
    /// `2 slides`, or why it gives none; nil while nothing is planned.
    public var result: String?
    public var status: Status

    public enum Status: Equatable, Sendable {
        /// Nothing is planned (none yet, or nothing can be): no mark.
        case notPlanned
        /// Read as meant: it gives slides.
        case read
        /// It wasn't read or found: it needs fixing, removing or leaving out.
        case needsAttention
    }

    public var needsAttention: Bool { status == .needsAttention }
}

/// Why nothing can be planned, across the top of a pane.
public struct ProblemNotice: Equatable, Sendable {
    public var sentence: String
    /// `Looked for ~/…`: the theme file looked for, when the theme file is the problem.
    public var detail: String?
    /// `Choose Theme File…` is offered: another theme file would help.
    public var offersThemeChoice: Bool

    public init(sentence: String, detail: String?, offersThemeChoice: Bool) {
        self.sentence = sentence
        self.detail = detail
        self.offersThemeChoice = offersThemeChoice
    }
}

/// One group of the Preview pane.
public struct PreviewGroup: Identifiable, Equatable, Sendable {
    /// Its place in the deck: two groups may come from the same text, never from the same place.
    public let id: Int
    public var name: String
    public var color: RGBAColor?
    /// `2 slides`.
    public var slideCount: String
    /// Each slide's label, in order.
    public var labels: [String]
    /// The entry it was built from.
    public var entryID: ListEntry.ID?
}

/// What the screens show that needs a rule. The views read these and nothing else computes.
extension AppModel {
    /// `Read the List` is on on Paste once there is text to read and the theme has been read. In
    /// the workspace the pasted text is still there, but reading it again would drop the edits.
    public var canReadList: Bool {
        screen == .paste && !isReadingTheme && !pasteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// `Open List…` (⌘O) is on on Paste: like a dropped file, the chosen file goes to `dropFile`.
    public var canOpenList: Bool { screen == .paste }

    /// The one line Paste shows while the theme is read (macOS may be asking whether the app may
    /// read the Documents folder); nil once it is read.
    public var themeReadingText: String? {
        isReadingTheme ? "Reading the theme file \"\(themeFile.lastPathComponent)\"…" : nil
    }

    /// Why nothing can be planned, as the bar across a pane shows it; nil when nothing stops it.
    public var problemNotice: ProblemNotice? {
        guard let problem else { return nil }
        return ProblemNotice(sentence: problem, detail: themeProblem.map { "Looked for \($0.shownPath)" },
                             offersThemeChoice: themeProblem != nil)
    }

    /// The View menu's item for the inspector.
    public var inspectorMenuTitle: String {
        inspectorIsOpen ? "Hide Inspector" : "Show Inspector"
    }

    public var reviewRows: [ReviewRow] {
        var slides: [ListEntry.ID: Int] = [:]
        for group in output?.deck.groups ?? [] {
            if let entry = group.entryID { slides[entry, default: 0] += group.slides.count }
        }
        return workspace.job.entries.map { entry in
            let result = output?.results[entry.id]
            let words: String? = switch result {
            case nil: nil
            case .planned: Self.counted(slides[entry.id] ?? 0, "slide")
            case .notRead(let outcome): typedInTranslation.map { outcome.sentence(bookNamesFrom: $0).capitalizedSentence }
            case .failed(let error): error.sentence.capitalizedSentence
            }
            let status: ReviewRow.Status = switch result {
            case nil: .notPlanned
            case .planned: .read
            case .notRead, .failed: .needsAttention
            }
            return ReviewRow(id: entry.id, text: entry.text, result: words, status: status)
        }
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

    public var previewGroups: [PreviewGroup] {
        (output?.deck.groups ?? []).enumerated().map { index, group in
            PreviewGroup(id: index, name: group.name, color: group.color,
                         slideCount: Self.counted(group.slides.count, "slide"),
                         labels: group.slides.map(\.label), entryID: group.entryID)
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

    /// `1 slide`, `2 slides`.
    static func counted(_ count: Int, _ noun: String) -> String {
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
