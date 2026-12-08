import Foundation
import SlidesCore

/// The reference builder (IN-10) for one field's text: the books, chapters and verses to show, the
/// line above them, the item the keys act on, and the text each click writes.
///
/// It has no rules of its own. What it shows comes from the core: the parser's partial reading of
/// the text and the names table's prefix search, over the translation the list is typed in (its
/// books, chapters and verses: `verseCounts(in:)` and the verses it has; a Psalm's title, verse 0,
/// is never offered). A click writes the translation's own book name, then the numbers, so the
/// entry reads the same way everywhere; it never writes a chapter or verse that translation lacks.
public struct Builder {
    /// The column the keys act on: the one the text has reached.
    public enum Column: Equatable, Sendable {
        case books, chapters, verses
    }

    /// A book or number the builder offers: what a click or Tab writes, and the keys' highlight.
    public enum Item: Hashable, Sendable {
        case book(Book)
        case chapter(Int)
        case verse(Int)
    }

    /// A row of the books column.
    public struct BookRow: Identifiable, Equatable, Sendable {
        public var book: Book
        /// The translation's name for it; its code where it lacks the book.
        public var name: String
        /// The translation has it; a book it lacks is shown dimmed and can't be chosen.
        public var isAvailable: Bool
        /// The text names this one book: its row has a check mark.
        public var isChosen: Bool
        /// The name could be this book or another (`1. Ин`): each of them is marked.
        public var isCandidate: Bool
        /// The keys' item.
        public var isHighlighted: Bool

        public var id: Book { book }
    }

    /// A chapter or verse of the grids.
    public struct NumberCell: Identifiable, Equatable, Sendable {
        public var number: Int
        /// The typed chapter, or a verse of the typed verse or range.
        public var isSelected: Bool
        /// The keys' item.
        public var isHighlighted: Bool
        /// VoiceOver's name: `Chapter 3`, `Verse 16`.
        public var label: String

        public var id: Int { number }
    }

    /// The line above the columns: the reference as it will be read, as far as it has got, in the
    /// translation's book name (`Иоанна 3:16-18`), and what is still missing or wrong.
    public struct Line: Equatable, Sendable {
        public var reference: String?
        public var prompt: String?
    }

    /// A click's result: the field's new text, and what the click left out, when it did.
    public struct Edit: Equatable, Sendable {
        public var text: String
        public var notice: String?
    }

    /// What the builder keeps besides the text: the highlight moved by the keys and the last
    /// click's notice. Both hold only while the field's text is the one they were made for.
    public struct Memory: Equatable, Sendable {
        public var text: String
        public var highlight: Item?
        public var notice: String?

        public init(text: String, highlight: Item? = nil, notice: String? = nil) {
            self.text = text
            self.highlight = highlight
            self.notice = notice
        }
    }

    public let text: String
    /// The core's reading of `text`, as far as it has got; a text that is only a number (`1`, the
    /// start of `1 Кор`) is read as the start of a name, not as a chapter without a book.
    public let reading: PartialReading
    public let column: Column
    /// The books shown: every one while no name is typed, or once numbers follow a name that is
    /// one book; otherwise the books the name could be, then those with a name beginning with it,
    /// best first. Empty when no book begins with the name.
    public let books: [BookRow]
    /// The chosen book's chapters; empty until the text names one book the translation has.
    public let chapters: [NumberCell]
    /// The typed chapter's verses; empty until a chapter the book has is typed.
    public let verses: [NumberCell]
    public let line: Line
    /// The item the keys act on, in `column`; nil when the column offers nothing.
    public let highlight: Item?

    private let source: any VerseSource
    /// The one book the text names, when the translation has it.
    private let chosen: Book?
    /// What the keys can move through, in order.
    private let items: [Item]

    /// `names`: the table the list is read with. `memory` counts only when it was made for `text`.
    public init(text: String, source: any VerseSource, names: BookNames = .standard, memory: Memory? = nil) {
        let memory = memory?.text == text ? memory : nil
        let parsed = ReferenceParser(names: names).partialReading(of: text)
        let numberedPrefix = Self.numberAlone(in: text, read: parsed)
        let reading = numberedPrefix.map { Self.nameStart($0, in: text) } ?? parsed
        self.text = text
        self.reading = reading
        self.source = source

        let single: Book? = if case .book(let book) = reading.books { book } else { nil }
        let candidates: [Book] = if case .ambiguous(let books) = reading.books { books } else { [] }
        let chosen = single.flatMap { Self.has($0, source) ? $0 : nil }
        self.chosen = chosen
        let chapterNumbers = chosen.map { Self.chapters(of: $0, in: source) } ?? []
        let chapter = reading.chapter.flatMap { chapterNumbers.contains($0) ? $0 : nil }
        let verseNumbers = chosen.flatMap { book in chapter.map { Self.verses(of: book, $0, in: source) } } ?? []

        let column: Column = chosen == nil ? .books : chapter == nil ? .chapters : .verses
        self.column = column

        let shown: [Book]
        if let numberedPrefix {
            // The core finds no book for digits alone: the translation's numbered books are shown.
            shown = Book.all.filter { source.bookName($0)?.hasPrefix(numberedPrefix + " ") == true }
        } else if reading.name.isEmpty || (single != nil && reading.numbersRange != nil) {
            shown = Book.all
        } else {
            var list = candidates
            for book in [single].compactMap({ $0 }) + names.books(withNamePrefix: reading.name) where !list.contains(book) {
                list.append(book)
            }
            shown = list
        }

        let items: [Item] = switch column {
        case .books: shown.filter { Self.has($0, source) }.map(Item.book)
        case .chapters: chapterNumbers.map(Item.chapter)
        case .verses: verseNumbers.map(Item.verse)
        }
        self.items = items
        let typedVerse = reading.verses.map { Item.verse($0.upperBound) }
        let highlight: Item? = if let kept = memory?.highlight, items.contains(kept) {
            kept
        } else if column == .verses, let typedVerse, items.contains(typedVerse) {
            typedVerse
        } else {
            items.first
        }
        self.highlight = highlight

        books = shown.map { book in
            BookRow(book: book, name: Self.name(of: book, in: source), isAvailable: Self.has(book, source),
                    isChosen: book == single, isCandidate: candidates.contains(book),
                    isHighlighted: highlight == .book(book))
        }
        chapters = chapterNumbers.map { number in
            NumberCell(number: number, isSelected: number == reading.chapter,
                       isHighlighted: highlight == .chapter(number), label: "Chapter \(number)")
        }
        verses = verseNumbers.map { number in
            NumberCell(number: number, isSelected: reading.verses?.contains(number) ?? false,
                       isHighlighted: highlight == .verse(number), label: "Verse \(number)")
        }
        line = Self.line(for: reading, single: single, chosen: chosen, chapterIsOffered: chapter != nil,
                         booksShown: !shown.isEmpty, notice: memory?.notice, source: source)
    }

    // MARK: - Writing

    /// The text once `item` is chosen; nil when it isn't offered (a book the translation lacks, a
    /// number not in its grid). A book replaces the name and keeps the numbers it has; a chapter
    /// keeps the verses it has; a verse is the verse, and with a single verse typed, a second one
    /// makes the range from the lower to the higher.
    public func choosing(_ item: Item) -> Edit? {
        switch item {
        case .book(let book):
            guard Self.has(book, source) else { return nil }
            return keeping(reading.chapter, reading.verses, of: book)
        case .chapter(let chapter):
            guard let chosen, chapters.contains(where: { $0.number == chapter }) else { return nil }
            return keeping(chapter, reading.verses, of: chosen)
        case .verse(let verse):
            guard let typed = reading.verses, typed.count == 1, typed.lowerBound != verse else {
                return choosingVerses(from: verse, to: verse)
            }
            return choosingVerses(from: typed.lowerBound, to: verse)
        }
    }

    /// The text with the range between two verses of the typed chapter, whichever comes first
    /// (a drag across the grid); nil unless both are offered.
    public func choosingVerses(from first: Int, to last: Int) -> Edit? {
        guard let chosen, let chapter = reading.chapter,
              verses.contains(where: { $0.number == first }), verses.contains(where: { $0.number == last }) else { return nil }
        return Edit(text: written(chosen, chapter, min(first, last)...max(first, last)), notice: nil)
    }

    /// The highlight moved `step` items along its column, kept within it; nil when the column
    /// offers nothing.
    /// Tab: the text with the highlighted item written in; nil without one, and when the text
    /// already says it (the chosen book, the typed chapter, a typed verse or a verse of the range):
    /// Tab then leaves a typed range as it is.
    public func acceptingHighlight() -> Edit? {
        guard let highlight else { return nil }
        let said = switch highlight {
        case .book(let book): books.contains { $0.book == book && $0.isChosen }
        case .chapter(let chapter): chapters.contains { $0.number == chapter && $0.isSelected }
        case .verse(let verse): verses.contains { $0.number == verse && $0.isSelected }
        }
        return said ? nil : choosing(highlight)
    }

    public func movingHighlight(by step: Int) -> Item? {
        guard let highlight, let index = items.firstIndex(of: highlight) else { return items.first }
        return items[min(max(index + step, 0), items.count - 1)]
    }

    /// The text the next entry starts from once this one is added: the same book's name and a
    /// space, so the builder stays on the book; nil when the text names no one book it has.
    public var nextEntryText: String? {
        chosen.map { Self.name(of: $0, in: source) + " " }
    }

    /// `book` with as much of `chapter` and `verses` as it has; the notice says what was left out.
    private func keeping(_ chapter: Int?, _ verses: ClosedRange<Int>?, of book: Book) -> Edit {
        let name = Self.name(of: book, in: source)
        guard let chapter else { return Edit(text: written(book, nil, nil), notice: nil) }
        guard Self.chapters(of: book, in: source).contains(chapter) else {
            return Edit(text: written(book, nil, nil), notice: "No chapter \(chapter) in \(name), so the numbers are left out")
        }
        let offered = Self.verses(of: book, chapter, in: source)
        if let verses, let missing = [verses.lowerBound, verses.upperBound].first(where: { !offered.contains($0) }) {
            return Edit(text: written(book, chapter, nil),
                        notice: "No verse \(missing) in \(name) \(chapter), so only the chapter is kept")
        }
        return Edit(text: written(book, chapter, verses), notice: nil)
    }

    /// The text with the name and the numbers replaced: the translation's name, a space and
    /// `CH:V-V`, or the name and a space, ready for the chapter. What stands before the name and
    /// after the numbers stays.
    private func written(_ book: Book, _ chapter: Int?, _ verses: ClosedRange<Int>?) -> String {
        let characters = Array(text)
        let before = String(characters[..<reading.nameRange.lowerBound])
        let end = reading.numbersRange?.upperBound ?? reading.nameRange.upperBound
        // Without numbers, the spaces after the name are the one written after it.
        let after = reading.numbersRange == nil ? String(characters[end...].drop { $0.isWhitespace }) : String(characters[end...])
        let name = Self.name(of: book, in: source)
        guard let chapter else { return before + name + " " + after }
        return before + name + " " + Self.numbers(chapter, verses) + after
    }

    /// `3`, `3:16`, `3:16-18`.
    private static func numbers(_ chapter: Int, _ verses: ClosedRange<Int>?) -> String {
        guard let verses else { return "\(chapter)" }
        return verses.count > 1 ? "\(chapter):\(verses.lowerBound)-\(verses.upperBound)" : "\(chapter):\(verses.lowerBound)"
    }

    // MARK: - A number alone

    /// The digits of a text that is only a number (spaces around it), which the parser reads as a
    /// chapter without a book; nil for any other text.
    private static func numberAlone(in text: String, read reading: PartialReading) -> String? {
        let digits = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard reading.name.isEmpty, reading.numbersRange != nil, !digits.isEmpty,
              digits.allSatisfy({ $0.isASCII && $0.isWholeNumber }) else { return nil }
        return digits
    }

    /// `digits` read as a name being typed: no book yet, no numbers.
    private static func nameStart(_ digits: String, in text: String) -> PartialReading {
        let characters = Array(text)
        let start = characters.firstIndex { !$0.isWhitespace } ?? 0
        return PartialReading(name: digits, nameRange: start..<(start + digits.count), books: .notFound, chapter: nil,
                              verses: nil, numbersRange: nil, stage: .name, problem: nil)
    }

    // MARK: - The line

    private static func line(for reading: PartialReading, single: Book?, chosen: Book?, chapterIsOffered: Bool,
                             booksShown: Bool, notice: String?, source: any VerseSource) -> Line {
        guard let single else {
            let prompt: String = if case .ambiguous(let candidates) = reading.books {
                ParsedEntry.Outcome.bookAmbiguous(name: reading.name, candidates: candidates)
                    .sentence(bookNamesFrom: source).capitalizedSentence
            } else if reading.name.isEmpty || booksShown {
                "Choose a book"
            } else {
                "No book begins with \"\(reading.name)\""
            }
            return Line(reference: nil, prompt: notice ?? prompt)
        }
        let name = Self.name(of: single, in: source)
        let typed = reading.chapter.map { "\(name) \(numbers($0, reading.verses))" } ?? name
        guard chosen != nil else {
            let missing = PassageError.bookMissing(single, translation: source.translation.id)
            return Line(reference: name, prompt: notice ?? missing.sentence.capitalizedSentence)
        }
        guard let chapter = reading.chapter else { return Line(reference: name, prompt: notice ?? "Choose a chapter") }
        guard chapterIsOffered else {
            let missing = PassageError.noSuchChapter(book: name, chapter: chapter)
            return Line(reference: typed, prompt: notice ?? missing.sentence.capitalizedSentence)
        }
        if let problem = reading.problem {
            return Line(reference: typed, prompt: notice ?? problem.sentence(bookNamesFrom: source).capitalizedSentence)
        }
        guard reading.stage == .complete, let verses = reading.verses else {
            let prompt = reading.verses == nil ? "Choose a verse" : "Choose the range's last verse"
            return Line(reference: typed, prompt: notice ?? prompt)
        }
        do {
            let passage = try PassageBuilder.passage(for: .verses(single, chapter, verses.lowerBound, verses.upperBound),
                                                     typedIn: source, from: [source])
            return Line(reference: passage.referenceText(translation: 0), prompt: notice)
        } catch {
            return Line(reference: typed, prompt: notice ?? error.sentence(chapterEndsFrom: source).capitalizedSentence)
        }
    }

    // MARK: - The translation

    private static func name(of book: Book, in source: any VerseSource) -> String {
        source.bookName(book) ?? book.code
    }

    private static func has(_ book: Book, _ source: any VerseSource) -> Bool {
        source.bookName(book) != nil && !source.verseCounts(in: book).isEmpty
    }

    private static func chapters(of book: Book, in source: any VerseSource) -> [Int] {
        source.verseCounts(in: book).enumerated().compactMap { $0.element > 0 ? $0.offset + 1 : nil }
    }

    /// The verses the chapter has, from 1: a Psalm's title, verse 0, is no number to choose.
    private static func verses(of book: Book, _ chapter: Int, in source: any VerseSource) -> [Int] {
        let counts = source.verseCounts(in: book)
        guard (1...counts.count).contains(chapter), counts[chapter - 1] > 0 else { return [] }
        return (1...counts[chapter - 1]).filter { source.text(at: VerseLocation(book: book, chapter: chapter, verse: $0)) != nil }
    }
}

/// A key the reference fields hand to the model while they have the caret; every other key types.
public enum EntryKey: Equatable, Sendable {
    /// ↑ and ↓: the builder's highlight.
    case up, down
    /// Tab: the highlighted item written into the text.
    case tab
    /// ↩: the text read.
    case `return`
    /// Esc: the text given up.
    case escape
}

/// The builder in the model: open while an entry is fixed in place, or while the add field has
/// the caret or text. Clicks and keys write into the field being worked on; ↩ and Esc go through
/// the Review list's actions.
extension AppModel {
    /// The builder over the field being worked on, in the translation the list is typed in; nil
    /// while it is closed, behind a sheet (Export, theme), and before a plan has loaded the translation.
    public var builder: Builder? {
        guard screen == .workspace, !isShowingSheet, let source = typedInTranslation, let text = builderText else { return nil }
        return Builder(text: text, source: source, memory: builderMemory)
    }

    /// The text of the field the builder works on: the edited entry's, else the add field's
    /// while it has text, or the caret until Esc closed the builder.
    private var builderText: String? {
        if editingEntry != nil { return editText }
        if !addText.isEmpty || (reviewFocus == .addField && !builderClosed) { return addText }
        return nil
    }

    /// A click on a book or number: the field's text becomes what the builder writes.
    public func builderChoose(_ item: Builder.Item) {
        if let edit = builder?.choosing(item) { write(edit) }
    }

    /// A drag across the verse grid: the range from its ends.
    public func builderDragVerses(from first: Int, to last: Int) {
        if let edit = builder?.choosingVerses(from: first, to: last) { write(edit) }
    }

    /// A key pressed in a reference field. ↑ ↓ move the builder's highlight and Tab writes it,
    /// when it has one; ↩ reads the text (fixing the entry, or adding it and keeping the builder on
    /// the same book); Esc gives the entry its old text back, or empties the add field, and closes
    /// the builder. Returns whether the key was taken; a key not taken does what it does in a field.
    public func handleEntryKey(_ key: EntryKey) -> Bool {
        switch key {
        case .up, .down:
            guard let builder, let next = builder.movingHighlight(by: key == .down ? 1 : -1) else { return false }
            let notice = builderMemory?.text == builder.text ? builderMemory?.notice : nil
            builderMemory = Builder.Memory(text: builder.text, highlight: next, notice: notice)
        case .tab:
            guard let edit = builder?.acceptingHighlight() else { return false }
            write(edit)
        case .return:
            if editingEntry != nil { commitEditing() } else { addFromBuilder() }
        case .escape:
            if editingEntry != nil { cancelEditing() } else { cancelAdd() }
        }
        return true
    }

    private func write(_ edit: Builder.Edit) {
        if editingEntry != nil { editText = edit.text } else { addText = edit.text }
        builderMemory = Builder.Memory(text: edit.text, notice: edit.notice)
    }

    /// ↩ in the add field: the Review list adds its text, and the field starts the next entry on
    /// the same book.
    private func addFromBuilder() {
        let count = workspace.job.entries.count
        commitAdd()
        guard workspace.job.entries.count > count, let source = typedInTranslation,
              let added = workspace.job.entries.first(where: { $0.id == selection })?.text else { return }
        addText = Builder(text: added, source: source).nextEntryText ?? ""
    }
}
