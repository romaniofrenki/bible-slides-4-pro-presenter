import Foundation
import SlidesCore

/// One row of the Review pane: an entry of the list and what became of it, in words.
public struct ReviewRow: Identifiable, Equatable, Sendable {
    public let id: ListEntry.ID
    /// The entry as typed.
    public var text: String
    /// The reference as read, in language 1's book name (`Иоанна 3:16-17`); the typed text while
    /// it gives no slides.
    public var title: String
    /// The typed text, under the title, when its numbers aren't the title's (`Ин 3:16-16` read as
    /// `Иоанна 3:16`, or a list typed in language 2's numbering); nil when it was read as typed.
    /// A shortened book name is the same reference, so `Ин` under `Иоанна` isn't shown.
    public var typedText: String?
    /// `2 slides`, or why it gives none; nil while nothing is planned.
    public var result: String?
    public var status: Status
    /// Its group's color: its own, or else the palette's for its place in the list as it is now
    /// (a move shows the new one before the replan ends); nil while it gives no slides.
    public var color: RGBAColor?
    /// An ambiguous book's candidates, or an unknown book's suggestions, numbered from 1; empty for
    /// any other entry.
    public var candidates: [Candidate]
    /// The entry's own mode in words (`one verse per slide`), when it differs from the list's; nil
    /// otherwise.
    public var modeText: String?
    /// Its text is being edited in place.
    public var isEditing: Bool

    public enum Status: Equatable, Sendable {
        /// Nothing is planned (none yet, or nothing can be): no mark.
        case notPlanned
        /// Read as meant: it gives slides.
        case read
        /// It wasn't read or found: it needs fixing, removing or leaving out.
        case needsAttention

        /// What VoiceOver says for the row's mark; nil for the blank one.
        public var spokenLabel: String? {
            switch self {
            case .notPlanned: nil
            case .read: "Was read"
            case .needsAttention: "Needs attention"
            }
        }
    }

    /// A book an ambiguous name could be, as the row offers it: its digit chooses it.
    public struct Candidate: Equatable, Sendable {
        /// From 1: the digit that chooses it on the selected row.
        public var number: Int
        /// The book as the translation the list is typed in names it (by code where it lacks it).
        public var name: String
        /// The entry's text once it is chosen: the typed name replaced by `name`.
        public var text: String

        /// The SF Symbol of its digit (`1.square`), as the button shows it; nil from 10 on, which
        /// no digit chooses.
        public var keySymbol: String? { hasKey ? "\(number).square" : nil }
        /// VoiceOver's name for the button.
        public var label: String { "Read it as \(name)" }
        /// VoiceOver's hint: the key; nil without one.
        public var hint: String? { hasKey ? "Press \(number)" : nil }
        /// The button's tooltip: its name and its key.
        public var help: String { hasKey ? "\(label) (\(number))" : label }

        private var hasKey: Bool { (1...9).contains(number) }
    }

    public var needsAttention: Bool { status == .needsAttention }
    /// `2 slides`, at the trailing edge; nil unless it was read.
    public var slideCount: String? { status == .read ? result : nil }
    /// Why it needs attention, in one sentence under the title; nil unless it does.
    public var message: String? { status == .needsAttention ? result : nil }
}

/// Which part of the Review pane has the keys.
public enum ReviewFocus: Equatable, Sendable {
    /// The list: its plain keys act on the selected row (`handleListKey`).
    case list
    /// The field at the foot of the list.
    case addField
    /// The field of the row being edited in place.
    case editing
}

/// A plain key pressed while the list has the focus. The arrows aren't among them: the list moves
/// its selection itself, and scrolls to it. Nor is ⌫: it is the list's delete command (the
/// system's Edit ▸ Delete), which the pane hands over as `delete`.
public enum ListKey: Equatable, Sendable {
    /// Chooses the selected row's candidate of that number.
    case digit(Int)
    /// ⌫, the list's delete command: removes the selected entry.
    case delete
    /// ↩: edits the selected entry in place.
    case `return`
    /// Any other character: taken and ignored, so the list never selects a row by typing.
    case other

    /// The key that typed `character`; nil for one the list handles itself or that moves the
    /// focus (an arrow, Tab, Esc).
    public init?(_ character: Character) {
        switch character {
        case "\r", "\n", "\u{3}": self = .return
        default:
            if character.isASCII, let digit = character.wholeNumberValue {
                self = .digit(digit)
            } else if character.isLetter || character.isNumber || character.isPunctuation || character.isSymbol
                        || character == " " {
                self = .other
            } else {
                return nil
            }
        }
    }
}

extension AppModel {
    /// One row per entry, in list order.
    public var reviewRows: [ReviewRow] {
        var slides: [ListEntry.ID: Int] = [:]
        var groups: [ListEntry.ID: DeckGroup] = [:]
        for group in output?.deck.groups ?? [] {
            guard let entry = group.entryID else { continue }
            slides[entry, default: 0] += group.slides.count
            if groups[entry] == nil { groups[entry] = group }
        }
        let typedIn = typedInTranslation
        // The job's rule (OUT-6), over the list's order now: only a planned entry without a color
        // of its own takes the palette's next one. The planner builds with the standard palette.
        var paletteIndex = 0
        return workspace.job.entries.map { entry in
            let result = output?.results[entry.id]
            // An ambiguous book's candidates, or an unknown book's suggestions (IN-5, from the
            // names table the list is read with): the same numbered buttons.
            let books: (name: String, books: [Book]) = switch result {
            case .notRead(.bookAmbiguous(let name, let books)): (name, books)
            case .notRead(.bookNotFound(let name)): (name, BookNames.standard.suggestions(for: name))
            default: ("", [])
            }
            let suggested: Bool = if case .notRead(.bookNotFound) = result, !books.books.isEmpty { true } else { false }
            let words: String? = switch result {
            case nil: nil
            case .planned: Self.counted(slides[entry.id] ?? 0, "slide")
            case .notRead(let outcome):
                typedIn.map { outcome.sentence(bookNamesFrom: $0).capitalizedSentence + (suggested ? ". Did you mean:" : "") }
            case .failed(let error): (typedIn.map { error.sentence(chapterEndsFrom: $0) } ?? error.sentence).capitalizedSentence
            }
            let status: ReviewRow.Status = switch result {
            case nil: .notPlanned
            case .planned: .read
            case .notRead, .failed: .needsAttention
            }
            let group = groups[entry.id]
            var color: RGBAColor?
            if case .planned = result {
                color = entry.color ?? Palette.standard.color(at: paletteIndex)
                if entry.color == nil { paletteIndex += 1 }
            }
            let title = group?.name ?? entry.text
            let candidates: [ReviewRow.Candidate] = typedIn.map { typedIn in
                books.books.enumerated().map { index, book in
                    let bookName = typedIn.bookName(book) ?? book.code
                    return ReviewRow.Candidate(number: index + 1, name: bookName,
                                               text: Self.text(entry.text, withBook: books.name, as: bookName))
                }
            } ?? []
            return ReviewRow(id: entry.id, text: entry.text, title: title,
                             typedText: group != nil && Self.numbers(of: entry.text) != Self.numbers(of: title) ? entry.text : nil,
                             result: words, status: status, color: color, candidates: candidates,
                             modeText: entry.mode.flatMap { $0 == workspace.job.mode ? nil : $0.sentence },
                             isEditing: editingEntry == entry.id)
        }
    }

    /// The runs of digits in `text`, in order: what a reference's numbers are, whatever its book
    /// name and separators.
    private static func numbers(of text: String) -> [Substring] {
        text.split { !($0.isASCII && $0.isWholeNumber) }
    }

    /// `text` with the book name as typed (`name`, at its start) replaced by `book`.
    private static func text(_ text: String, withBook name: String, as book: String) -> String {
        guard let range = text.range(of: name) else { return "\(book) \(text)" }
        return text.replacingCharacters(in: range, with: book)
    }
}
