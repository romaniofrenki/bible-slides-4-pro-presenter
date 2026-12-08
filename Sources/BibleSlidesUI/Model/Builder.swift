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
///
/// The numbers' clicks act on their last item, the one being typed (`3:16,18`: the `18`); the items
/// before it stay as typed. A click that can't keep the typed items does nothing.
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
        /// A chapter the text names; a verse of the text in the chapter shown.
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
    /// best first. When no book begins with the name, every one again, none picked (the line says
    /// why), so the operator can still choose.
    public let books: [BookRow]
    /// The chosen book's chapters; empty until the text names one book the translation has.
    public let chapters: [NumberCell]
    /// The verses of the chapter shown: the last item's (the one a range runs into); empty until a
    /// chapter the book has is typed.
    public let verses: [NumberCell]
    public let line: Line
    /// The item the keys act on, in `column`; nil when the column offers nothing.
    public let highlight: Item?

    private let source: any VerseSource
    /// The one book the text names, when the translation has it.
    private let chosen: Book?
    /// The chapter whose verses are shown, when the book has it.
    private let shownChapter: Int?
    /// What the keys can move through, in order.
    private let items: [Item]
    /// The highlight is one the keys moved (kept in the memory), not the one the text implies.
    private let highlightFromKeys: Bool

    /// `names`: the table the list is read with. `memory` counts only when it was made for `text`.
    public init(text: String, source: any VerseSource, names: BookNames = .standard, memory: Memory? = nil) {
        let memory = memory?.text == text ? memory : nil
        let parsed = ReferenceParser(names: names).partialReading(of: text)
        let reading = Self.numberAlone(in: text, read: parsed).map { Self.nameStart($0, in: text) } ?? parsed
        self.text = text
        self.reading = reading
        self.source = source

        let single: Book? = if case .book(let book) = reading.books { book } else { nil }
        let candidates: [Book] = if case .ambiguous(let books) = reading.books { books } else { [] }
        let chosen = single.flatMap { Self.has($0, source) ? $0 : nil }
        self.chosen = chosen
        let chapterNumbers = chosen.map { Self.chapters(of: $0, in: source) } ?? []
        let item = reading.lastItem
        let shownChapter = item.flatMap(Self.shownChapter).flatMap { chapterNumbers.contains($0) ? $0 : nil }
        self.shownChapter = shownChapter
        let verseNumbers = chosen.flatMap { book in shownChapter.map { Self.verses(of: book, $0, in: source) } } ?? []

        let column: Column = if chosen == nil {
            .books
        } else if shownChapter == nil || item.map(Self.waitsForChapter) == true {
            .chapters
        } else {
            .verses
        }
        self.column = column

        let shown: [Book]
        if reading.name.isEmpty || (single != nil && reading.numbersRange != nil) {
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
        // The last item's verse in the chapter shown: its end, else its start.
        let typedVerse = [item?.end, item?.start].compactMap { $0 }
            .first { $0.chapter == shownChapter && $0.verse != nil }?.verse.map(Item.verse)
        let highlight: Item? = if let kept = memory?.highlight, items.contains(kept) {
            kept
        } else if column == .verses, let typedVerse, items.contains(typedVerse) {
            typedVerse
        } else {
            items.first
        }
        self.highlight = highlight
        highlightFromKeys = memory?.highlight != nil && memory?.highlight == highlight

        let spans = Self.shownSpans(of: reading)
        books = (shown.isEmpty ? Book.all : shown).map { book in
            BookRow(book: book, name: Self.name(of: book, in: source), isAvailable: Self.has(book, source),
                    isChosen: book == single, isCandidate: candidates.contains(book),
                    isHighlighted: highlight == .book(book))
        }
        var namedChapters = Set(shownChapter.map { [$0] } ?? [])
        for span in spans { namedChapters.formUnion(span.start.chapter...max(span.start.chapter, span.end.chapter)) }
        chapters = chapterNumbers.map { number in
            NumberCell(number: number, isSelected: namedChapters.contains(number),
                       isHighlighted: highlight == .chapter(number), label: "Chapter \(number)")
        }
        var lit = Set<Int>()
        if let shownChapter {
            for span in spans {
                if let covered = Self.verses(of: span, in: shownChapter, last: verseNumbers.last ?? 0) { lit.formUnion(covered) }
            }
        }
        verses = verseNumbers.map { number in
            NumberCell(number: number, isSelected: lit.contains(number),
                       isHighlighted: highlight == .verse(number), label: "Verse \(number)")
        }
        line = Self.line(for: reading, spans: spans, single: single, chosen: chosen, shownChapter: shownChapter,
                         booksShown: !shown.isEmpty, notice: memory?.notice, source: source)
    }

    // MARK: - Writing

    /// The text once `item` is chosen; nil when it isn't offered (a book the translation lacks, a
    /// number not in its grid), or when it can't keep the items typed.
    /// - A book replaces the name and keeps the numbers as typed when it has every chapter and
    ///   verse they name; one item in one chapter keeps what the book has, with a notice.
    /// - A chapter moves the last item there with its verses; on a range waiting for its end, or
    ///   one across chapters, it is the end's chapter, never before the start.
    /// - A verse is the verse; with a single verse, or a range waiting for its end, a second one
    ///   makes the range (from the lower to the higher within a chapter; across into the chapter
    ///   shown); on a range or a whole chapter it is one verse.
    public func choosing(_ item: Item) -> Edit? {
        switch item {
        case .book(let book):
            guard Self.has(book, source) else { return nil }
            return renaming(to: book)
        case .chapter(let chapter):
            guard let chosen, chapters.contains(where: { $0.number == chapter }) else { return nil }
            return choosingChapter(chapter, of: chosen)
        case .verse(let verse):
            guard let shownChapter, let typed = reading.lastItem, verses.contains(where: { $0.number == verse }) else {
                return nil
            }
            return choosingVerse(verse, in: shownChapter, item: typed)
        }
    }

    /// The text with the last item the range between two verses of the chapter shown, whichever
    /// comes first (a drag across the grid); nil unless both are offered.
    public func choosingVerses(from first: Int, to last: Int) -> Edit? {
        guard let shownChapter, let item = reading.lastItem, !Self.waitsForChapter(item),
              verses.contains(where: { $0.number == first }), verses.contains(where: { $0.number == last }) else { return nil }
        return lastItem(Self.span(shownChapter, min(first, last), max(first, last)), after: item.chapterBefore)
    }

    /// The highlight moved `step` items along its column, kept within it; nil when the column
    /// offers nothing.
    /// Tab: the text with the highlighted item written in; nil without one, and when the text
    /// already says it (the chosen book, a chapter it names, a verse of it in the chapter shown,
    /// unless the last item is a whole chapter): Tab then leaves a typed range or list as it is.
    public func acceptingHighlight() -> Edit? {
        guard let highlight else { return nil }
        // A whole chapter (not a run of them) is narrowed only to a verse the keys moved onto.
        let narrowsWholeChapter = highlightFromKeys && reading.lastItem.map {
            $0.start != nil && $0.start?.verse == nil && ($0.end == nil || $0.end == $0.start)
        } == true
        let said = switch highlight {
        case .book(let book): books.contains { $0.book == book && $0.isChosen }
        case .chapter(let chapter): chapters.contains { $0.number == chapter && $0.isSelected }
        case .verse(let verse):
            verses.contains { $0.number == verse && $0.isSelected } && !narrowsWholeChapter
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

    /// A book click: the numbers as typed when `book` has all they name; else, for one item in one
    /// chapter, what the book has of it with a notice; else nothing. Between a one-chapter book and
    /// another the numbers are rewritten to mean the same (`3` of Jude, `1:3` of John); a whole
    /// chapter has no such form in a one-chapter book, so there the click does nothing.
    private func renaming(to book: Book) -> Edit? {
        let typedBook: Book? = if case .book(let typed) = reading.books { typed } else { nil }
        guard let numbers = reading.numbersRange else { return Edit(text: written(book, nil), notice: nil) }
        let points = reading.itemsBefore.flatMap { [$0.start, $0.end] }
            + [reading.lastItem?.start, reading.lastItem?.end].compactMap { $0 }
            + [reading.lastItem?.waiting].compactMap { waiting in
                if case .verse(let chapter) = waiting { Reference.Point(chapter: chapter, verse: nil) } else { nil }
            }
        if points.allSatisfy({ Self.has($0, in: book, source) }) {
            guard let typedBook, typedBook.hasOneChapter != book.hasOneChapter else {
                return Edit(text: written(book, String(Array(text)[numbers]), keepingAfter: numbers.upperBound), notice: nil)
            }
            // `3` is a verse in a book of one chapter and a chapter in the others: write the chapter.
            let spans = Self.shownSpans(of: reading)
            guard !book.hasOneChapter || spans.allSatisfy({ $0.start.verse != nil }) else { return nil }
            return Edit(text: written(book, Self.numbersText(spans), keepingAfter: numbers.upperBound), notice: nil)
        }
        guard reading.itemsBefore.isEmpty, Set(points.map(\.chapter)).count <= 1 else { return nil }
        return keeping(reading.chapter, reading.verses, of: book)
    }

    private func choosingChapter(_ chapter: Int, of book: Book) -> Edit? {
        guard let item = reading.lastItem else {
            return Edit(text: written(book, book.hasOneChapter ? "\(chapter):" : "\(chapter)"), notice: nil)
        }
        let before = item.chapterBefore
        guard let start = item.start else {
            // Nothing of the item yet (`3:16,`), or its chapter waiting for a verse (`3:`).
            let waitsForVerse = item.waiting != nil || before != nil || book.hasOneChapter
            return lastItem(waitsForVerse ? "\(chapter):" : "\(chapter)")
        }
        let startText = Self.itemText(Reference.Span(start: start, end: start), after: before)
        if item.waiting != nil {
            // A range waiting for its end (`3:16-`, `3:16-4:`, `22-`): the end's chapter.
            if chapter == start.chapter { return lastItem(startText + "-") }
            guard chapter > start.chapter else { return nil }
            return lastItem(startText + "-" + (start.verse == nil ? "\(chapter)" : "\(chapter):"))
        }
        if let end = item.end, end.chapter != start.chapter {
            // A range across chapters or a run of chapters: its end moves, keeping its verse.
            guard chapter > start.chapter else { return nil }
            let moved = Reference.Point(chapter: chapter, verse: end.verse)
            guard Self.has(moved, in: book, source) else { return nil }
            return lastItem(Reference.Span(start: start, end: moved), after: before)
        }
        // A whole chapter, a verse or a range within one chapter moves with its verses.
        guard let from = start.verse else { return lastItem("\(chapter)") }
        let to = item.end?.verse ?? from
        let offered = Self.verses(of: book, chapter, in: source)
        if offered.contains(from), offered.contains(to) { return lastItem(Self.span(chapter, from, to), after: before) }
        guard reading.itemsBefore.isEmpty, before == nil else { return nil }
        return keeping(chapter, from...to, of: book)
    }

    private func choosingVerse(_ verse: Int, in chapter: Int, item: PartialReading.Item) -> Edit? {
        let before = item.chapterBefore
        guard let start = item.start else { return lastItem(Self.span(chapter, verse, verse), after: before) }
        if Self.waitsForChapter(item) { return nil }
        let isSingle = item.end == nil || item.end == start
        if let from = start.verse, item.waiting != nil || isSingle {
            // A second verse: the range within the chapter, or across into the chapter shown.
            if chapter == start.chapter { return lastItem(Self.span(chapter, min(from, verse), max(from, verse)), after: before) }
            guard chapter > start.chapter else { return nil }
            return lastItem(Reference.Span(start: start, end: Reference.Point(chapter: chapter, verse: verse)), after: before)
        }
        return lastItem(Self.span(chapter, verse, verse), after: before)
    }

    /// The text with the last item replaced by `span`, written after the chapter before it.
    private func lastItem(_ span: Reference.Span, after chapter: Int?) -> Edit {
        lastItem(Self.itemText(span, after: chapter))
    }

    /// The text with the chosen book's name and `item` in place of the last item; the items
    /// before it stay as typed.
    private func lastItem(_ item: String) -> Edit {
        let characters = Array(text)
        guard let chosen, let numbers = reading.numbersRange, let range = reading.lastItem?.range else {
            return Edit(text: text, notice: nil)
        }
        let earlier = String(characters[numbers.lowerBound..<range.lowerBound])
        return Edit(text: written(chosen, earlier + item, keepingAfter: range.upperBound), notice: nil)
    }

    /// `book` with as much of `chapter` and `verses` as it has; the notice says what was left out.
    private func keeping(_ chapter: Int?, _ verses: ClosedRange<Int>?, of book: Book) -> Edit {
        let name = Self.name(of: book, in: source)
        guard let chapter else { return Edit(text: written(book, nil), notice: nil) }
        guard Self.chapters(of: book, in: source).contains(chapter) else {
            return Edit(text: written(book, nil), notice: "No chapter \(chapter) in \(name), so the numbers are left out")
        }
        let offered = Self.verses(of: book, chapter, in: source)
        if let verses, let missing = [verses.lowerBound, verses.upperBound].first(where: { !offered.contains($0) }) {
            return Edit(text: written(book, book.hasOneChapter ? nil : "\(chapter)"), notice: "No verse \(missing) in \(name) \(chapter), so only the chapter is kept")
        }
        return Edit(text: written(book, Self.itemText(Self.span(chapter, verses), after: nil)), notice: nil)
    }

    /// The text with the name and the numbers replaced: the translation's name, a space and
    /// `numbers`, or the name and a space, ready for the chapter. What stands before the name and
    /// after the numbers (from `keepingAfter`, by default their end) stays.
    private func written(_ book: Book, _ numbers: String?, keepingAfter: Int? = nil) -> String {
        let characters = Array(text)
        let before = String(characters[..<reading.nameRange.lowerBound])
        let end = keepingAfter ?? reading.numbersRange?.upperBound ?? reading.nameRange.upperBound
        // Without numbers, the spaces after the name are the one written after it.
        let after = reading.numbersRange == nil ? String(characters[end...].drop { $0.isWhitespace }) : String(characters[end...])
        return before + Self.name(of: book, in: source) + " " + (numbers ?? "") + after
    }

    // MARK: - The numbers' items

    /// The chapter whose verses an item shows: the one it waits for a verse of, else its end's,
    /// else its start's, else the chapter before it.
    private static func shownChapter(of item: PartialReading.Item) -> Int? {
        if case .verse(let chapter) = item.waiting { return chapter }
        return item.end?.chapter ?? item.start?.chapter ?? item.chapterBefore
    }

    /// The item waits for a chapter: a run of chapters waiting for its end (`22-`).
    private static func waitsForChapter(_ item: PartialReading.Item) -> Bool {
        item.waiting == .end && item.start?.verse == nil
    }

    /// The spans of the text as far as they are read: the items before the last, and the last one,
    /// or what of it is read (its start, or the chapter it waits for a verse of when it starts so).
    private static func shownSpans(of reading: PartialReading) -> [Reference.Span] {
        guard let item = reading.lastItem else { return reading.itemsBefore }
        let start: Reference.Point? = if let start = item.start {
            start
        } else if case .verse(let chapter) = item.waiting {
            Reference.Point(chapter: chapter, verse: nil)
        } else {
            nil
        }
        return reading.itemsBefore + [item.span ?? start.map { Reference.Span(start: $0, end: $0) }].compactMap { $0 }
    }

    /// The verses of `chapter` that `span` covers, in a chapter whose last verse is `last`.
    private static func verses(of span: Reference.Span, in chapter: Int, last: Int) -> ClosedRange<Int>? {
        guard span.start.chapter <= chapter, chapter <= span.end.chapter else { return nil }
        let from = span.start.chapter == chapter ? span.start.verse ?? 1 : 1
        let to = span.end.chapter == chapter ? span.end.verse ?? last : last
        return from <= to ? from...to : nil
    }

    private static func span(_ chapter: Int, _ from: Int, _ to: Int) -> Reference.Span {
        Reference.Span(start: Reference.Point(chapter: chapter, verse: from), end: Reference.Point(chapter: chapter, verse: to))
    }

    private static func span(_ chapter: Int, _ verses: ClosedRange<Int>?) -> Reference.Span {
        guard let verses else { return Reference.Span(start: Reference.Point(chapter: chapter, verse: nil),
                                                      end: Reference.Point(chapter: chapter, verse: nil)) }
        return span(chapter, verses.lowerBound, verses.upperBound)
    }

    /// The spans as the parser reads them back: `3:16,18,20-22`, `5:3,5:5-6:2,6:4`, `22-23`.
    private static func numbersText(_ spans: [Reference.Span]) -> String {
        var before: Int?
        return spans.map { span in
            defer { if span.end.verse != nil { before = span.end.chapter } }
            return itemText(span, after: before)
        }.joined(separator: ",")
    }

    /// One item: a verse of the chapter before it is written alone (`18`), else with its chapter
    /// (`4:1`); a range names its end's chapter only when it is another (`3:16-18`, `3:16-4:2`).
    private static func itemText(_ span: Reference.Span, after chapter: Int?) -> String {
        let (start, end) = (span.start, span.end)
        guard let from = start.verse else {
            return end.chapter == start.chapter ? "\(start.chapter)" : "\(start.chapter)-\(end.chapter)"
        }
        let first = chapter == start.chapter ? "\(from)" : "\(start.chapter):\(from)"
        guard end != start, let to = end.verse else { return first }
        return first + "-" + (end.chapter == start.chapter ? "\(to)" : "\(end.chapter):\(to)")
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

    /// `digits` read as a name being typed: no book yet, no numbers. The names table's prefix
    /// search gives the numbered books for it.
    private static func nameStart(_ digits: String, in text: String) -> PartialReading {
        let characters = Array(text)
        let start = characters.firstIndex { !$0.isWhitespace } ?? 0
        return PartialReading(name: digits, nameRange: start..<(start + digits.count), books: .notFound, chapter: nil,
                              verses: nil, numbersRange: nil, stage: .name, problem: nil)
    }

    // MARK: - The line

    private static func line(for reading: PartialReading, spans: [Reference.Span], single: Book?, chosen: Book?,
                             shownChapter: Int?, booksShown: Bool, notice: String?, source: any VerseSource) -> Line {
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
        let typed = spans.isEmpty ? name : "\(name) \(numbersText(spans))"
        guard chosen != nil else {
            let missing = PassageError.bookMissing(book: name, translation: source.translation.name)
            return Line(reference: name, prompt: notice ?? missing.sentence.capitalizedSentence)
        }
        guard let item = reading.lastItem, let chapter = Self.shownChapter(of: item) else {
            return Line(reference: typed, prompt: notice ?? "Choose a chapter")
        }
        guard shownChapter != nil else {
            let missing = PassageError.noSuchChapter(book: name, chapter: chapter)
            return Line(reference: typed, prompt: notice ?? missing.sentence.capitalizedSentence)
        }
        if let problem = reading.problem {
            return Line(reference: typed, prompt: notice ?? problem.sentence(bookNamesFrom: source).capitalizedSentence)
        }
        guard reading.stage == .complete, let last = item.span else {
            let prompt = if waitsForChapter(item) {
                "Choose the range's last chapter"
            } else if item.start?.verse != nil, item.waiting != nil {
                "Choose the range's last verse"
            } else {
                "Choose a verse"
            }
            // A range already in the next chapter (`3:16-4:`) is shown as typed, not as the narrower `3:16`.
            if item.start?.verse != nil, case .verse(let end) = item.waiting, end != item.start?.chapter {
                return Line(reference: "\(typed)-\(end):", prompt: notice ?? prompt)
            }
            return Line(reference: typed, prompt: notice ?? prompt)
        }
        do {
            let reference = Reference(book: single, spans: reading.itemsBefore + [last])
            let passage = try PassageBuilder.passage(for: reference, typedIn: source, from: [source])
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

    /// The book has the point's chapter, and its verse when it names one.
    private static func has(_ point: Reference.Point, in book: Book, _ source: any VerseSource) -> Bool {
        guard chapters(of: book, in: source).contains(point.chapter) else { return false }
        return point.verse.map { verses(of: book, point.chapter, in: source).contains($0) } ?? true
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
