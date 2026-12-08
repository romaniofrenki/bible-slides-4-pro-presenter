/// Reads the pasted list of references (IN-1, IN-2) into entries, one per reference, in order.
///
/// The list is split into lines (any line break) and each line into entries on `;`, and on a comma
/// before another book's name (`Ин 3:16, Рим 8:28`, IN-5): not inside brackets or quotes, and not
/// before a verse's note (`Ин 3:16, 18a`). A bullet at an entry's start (`•`, `*`, `- `) and quotes
/// or brackets around a whole entry are dropped; empty entries are skipped and every other one
/// gives a `ParsedEntry`. Invisible format characters (a BOM, zero-width spaces, direction marks,
/// soft hyphens) are dropped first. An entry's numbers start at the first
/// digit that comes after a letter; the text before them is the book name, which `BookNames` looks
/// up as typed (only dashes and spaces are evened out first), with and without a leading list
/// marker (`1.`, `2)`, `(3)`). The numbers are items separated by commas, each one span of the
/// `Reference`: a number before any `:` is a chapter, after one a verse of the chapter the item
/// before it ended in, and every bare number of a one-chapter book is a verse.
/// It never asks whether a chapter or verse exists: that is the passage builder's question.
/// `partialReading(of:)` reads one entry's text as far as it has got, by the same steps.
public struct ReferenceParser: Sendable {
    private let names: BookNames

    public init(names: BookNames = .standard) {
        self.names = names
    }

    public func parse(_ list: String) -> [ParsedEntry] {
        var lineBook: BookLookup?  // the book of the entry before, on this line only
        var line = 0
        return Self.entries(in: Self.visible(list).characters).map { piece in
            if piece.line != line { (lineBook, line) = (nil, piece.line) }
            let reading = read(piece.raw, lineBook: &lineBook)
            return ParsedEntry(raw: piece.raw, line: piece.line, outcome: reading.outcome,
                               standaloneText: reading.inheritedName.map { "\($0) \(piece.raw)" })
        }
    }

    // MARK: - The list

    /// The list without invisible format characters, and for each of its characters (and its
    /// end) the offset in `list` it comes from.
    private static func visible(_ list: String) -> (characters: [Character], origin: [Int]) {
        var kept = String.UnicodeScalarView()
        var owners: [Int] = []  // for each kept scalar, the offset of its character in `list`
        var count = 0
        for character in list {
            for scalar in character.unicodeScalars where !invisible.contains(scalar) {
                kept.append(scalar)
                owners.append(count)
            }
            count += 1
        }
        let characters = Array(String(kept))
        var origin: [Int] = []
        var scalar = 0
        for character in characters {
            origin.append(owners[scalar])
            scalar += character.unicodeScalars.count
        }
        origin.append(count)
        return (characters, origin)
    }

    /// The entries of the list: split into lines on any line break, each line on `;`, and on a
    /// comma that `entryFollows` (`Ин 3:16, Рим 8:28`, but `Ин 3:16, 18` and `Ин 3:16 (утро, вечер)`).
    /// Each is trimmed; in a list of several entries a comma left at an entry's end is dropped
    /// (`Ин 3:16,\nРим 8:28,`), while one entry alone keeps it. Then a bullet at its start and quotes
    /// or brackets around it are dropped; empty ones are skipped. `start` is where the entry starts
    /// in `characters`; `line` is 1-based.
    private static func entries(in characters: [Character]) -> [(raw: String, line: Int, start: Int)] {
        var pieces: [(range: Range<Int>, line: Int)] = []
        var line = 1
        var pieceStart = 0
        var depth = 0  // brackets open on this line, since the last `;`
        var inQuote = false  // a straight quote open on this line, since the last `;`
        for index in 0...characters.count {
            let isEnd = index == characters.count
            let character: Character = isEnd ? "\n" : characters[index]
            switch character {
            case "(", "[", "«": depth += 1
            case ")", "]", "»": depth = max(0, depth - 1)
            case "\"": inQuote.toggle()
            default: break
            }
            let isComma = character == "," && depth == 0 && !inQuote && entryFollows(index, in: characters)
            guard character == ";" || character.isNewline || isComma else { continue }
            let piece = trimmedRange(of: characters, in: pieceStart..<index)
            if !piece.isEmpty { pieces.append((piece, line)) }
            if character.isNewline { line += 1 }
            if !isComma { (depth, inQuote) = (0, false) }
            pieceStart = index + 1
        }
        return pieces.compactMap { piece in
            var range = piece.range
            if pieces.count > 1, characters[range.upperBound - 1] == "," {
                range = trimmedRange(of: characters, in: range.lowerBound..<(range.upperBound - 1))
            }
            range = entryRange(of: characters, in: range)
            return range.isEmpty ? nil : (String(characters[range]), piece.line, range.lowerBound)
        }
    }

    /// Whether the comma at `comma` ends an entry: the text after it, up to the next `,`, `;` or
    /// line end, holds a letter, and when it starts with a digit it is a numbered book's name and
    /// its numbers (`1 Кор 13:4`: a digit after a letter), not a verse's note (`18a`, `18 x`).
    private static func entryFollows(_ comma: Int, in characters: [Character]) -> Bool {
        var text: [Character] = []
        for character in characters[(comma + 1)...] {
            if character == "," || character == ";" || character.isNewline { break }
            text.append(character)
        }
        guard text.contains(where: \.isLetter) else { return false }
        guard let first = text.first(where: { !$0.isWhitespace }), first.isASCIIDigit else { return true }
        var seenLetter = false
        for character in text {
            if character.isLetter { seenLetter = true } else if seenLetter, character.isASCIIDigit { return true }
        }
        return false
    }

    /// `range` trimmed, without a bullet at its start (`•`, `*`, or a dash and a space) and then
    /// without quotes or brackets around all of it, as often as they come. A pair counts only when
    /// neither of its marks is inside: `(Ин 3:16) (x)` keeps its brackets.
    private static func entryRange(of characters: [Character], in range: Range<Int>) -> Range<Int> {
        var range = trimmedRange(of: characters, in: range)
        if let first = range.first {
            let isDashBullet = dashes.contains(characters[first]) && range.count > 1 && characters[first + 1].isWhitespace
            if characters[first] == "•" || characters[first] == "*" || isDashBullet {
                range = trimmedRange(of: characters, in: (first + 1)..<range.upperBound)
            }
        }
        while range.count >= 2, let closers = enclosing[characters[range.lowerBound]],
              closers.contains(characters[range.upperBound - 1]) {
            let inside = (range.lowerBound + 1)..<(range.upperBound - 1)
            let marks = closers.union([characters[range.lowerBound]])
            guard !characters[inside].contains(where: marks.contains) else { break }
            range = trimmedRange(of: characters, in: inside)
        }
        return range
    }

    /// The quotes and brackets that can enclose an entry, each with the marks that close it.
    private static let enclosing: [Character: Set<Character>] = [
        "\"": ["\""], "'": ["'"], "«": ["»"], "“": ["”"], "„": ["“", "”"], "‘": ["’"],
        "(": [")"], "[": ["]"], "{": ["}"],
    ]

    // MARK: - One entry

    /// The book name as typed and what it matched.
    private typealias BookLookup = (name: String, match: BookNames.Match)

    /// One entry read as far as it goes: the outcome `parse` gives, and what the reading got to on
    /// the way. Offsets are in the entry, in characters.
    private struct EntryReading {
        var outcome: ParsedEntry.Outcome
        /// The text before the numbers, trimmed, as typed: empty when there is none.
        var name: String
        var nameRange: Range<Int>
        /// The name's books, or the inherited ones.
        var match: BookNames.Match
        /// The name taken from the entry before, when the entry has none.
        var inheritedName: String?
        /// The numbers as far as they were read, and where they are; nil when the entry has none.
        var numbers: NumberReader?
        var numbersRange: Range<Int>?
    }

    /// Reads one entry. The name is looked up, and the numbers read, whatever the other gives;
    /// the outcome is the first that applies, in the order of the outcomes.
    private func read(_ raw: String, lineBook: inout BookLookup?) -> EntryReading {
        let typed = Array(raw)
        let text = typed.map(Self.evenedOut)
        let numbersStart = Self.numbersStart(in: text)
        let nameRange = Self.trimmedRange(of: text, in: 0..<(numbersStart ?? text.count))
        var reading = EntryReading(outcome: .notAReference(.noNumbers, at: text.count), name: String(typed[nameRange]),
                                   nameRange: nameRange, match: lookUp(String(text[nameRange])))
        guard let numbersStart else { return reading }
        let previous = lineBook
        if nameRange.isEmpty {
            if let previous { (reading.inheritedName, reading.match) = previous }
        } else {
            lineBook = (reading.name, reading.match)
        }
        let oneChapter = if case .book(let book) = reading.match { book.hasOneChapter } else { false }
        var numbers = NumberReader(text: text, position: numbersStart, oneChapter: oneChapter)
        let read = Result { () throws(NumberReader.Stop) in try numbers.read() }
        reading.numbers = numbers
        reading.numbersRange = Self.trimmedRange(of: text, in: numbersStart..<numbers.position)

        if nameRange.isEmpty, previous == nil {
            reading.outcome = .notAReference(.noBook, at: 0)
            return reading
        }
        let name = reading.inheritedName ?? reading.name
        switch (reading.match, read) {
        case (.notFound, _):
            reading.outcome = .bookNotFound(name: name)
        case (.ambiguous(let candidates), _):
            reading.outcome = .bookAmbiguous(name: name, candidates: candidates)
        case (.book(let book), .success(let spans)):
            reading.outcome = .reference(Reference(book: book, spans: spans))
        case (.book, .failure(let stop)):
            reading.outcome = .notAReference(stop.problem, at: stop.at)
        }
        return reading
    }

    /// A name that starts with a list marker pasted from a numbered list (`1. Ин`) is looked up
    /// with and without it; every book either reading gives is a candidate. `1 Ин` has no marker.
    private func lookUp(_ name: String) -> BookNames.Match {
        let readings = BookNames.readings(of: name)
        guard readings.count > 1 else { return names.match(name) }
        let books = Set(readings.flatMap { names.match($0).books })
        switch books.count {
        case 0: return .notFound
        case 1: return .book(books.first!)
        default: return .ambiguous(books.sorted())
        }
    }

    /// The first digit after a letter. An entry with no letter at all, or one that starts with
    /// `CH:` and has no digit after a letter (`4:1 (чтение)`), is numbers first: 0. A name with no
    /// digit after it (`Ин`, `1 Кор`): nil.
    private static func numbersStart(in text: [Character]) -> Int? {
        var seenLetter = false
        for (index, character) in text.enumerated() {
            if character.isLetter { seenLetter = true }
            else if seenLetter, character.isASCIIDigit { return index }
        }
        return !seenLetter || String(text).prefixMatch(of: chapterFirst) != nil ? 0 : nil
    }

    /// `4:` or `4 :` at the start of an entry.
    nonisolated(unsafe) private static let chapterFirst = #/^[0-9]+ *:/#

    /// A BOM, zero-width space and (non-)joiner, direction marks, word joiner, soft hyphen.
    private static let invisible: Set<Unicode.Scalar> = [
        "\u{FEFF}", "\u{200B}", "\u{200C}", "\u{200D}", "\u{200E}", "\u{200F}", "\u{2060}", "\u{00AD}",
    ]

    /// Every dash becomes `-` and every space (tab, no-break space) a plain space, one character
    /// for one, so offsets in the evened-out text are offsets in the raw entry.
    private static func evenedOut(_ character: Character) -> Character {
        if dashes.contains(character) { return "-" }
        if character.isWhitespace { return " " }
        return character
    }

    /// Hyphen-minus, hyphen, non-breaking hyphen, figure dash, en dash, em dash, horizontal bar,
    /// minus sign, small em dash, small and fullwidth hyphen-minus.
    private static let dashes: Set<Character> = [
        "-", "\u{2010}", "\u{2011}", "\u{2012}", "\u{2013}", "\u{2014}", "\u{2015}",
        "\u{2212}", "\u{FE58}", "\u{FE63}", "\u{FF0D}",
    ]

    /// `range` of `characters` without the spaces at either end.
    private static func trimmedRange(of characters: [Character], in range: Range<Int>) -> Range<Int> {
        var (lower, upper) = (range.lowerBound, range.upperBound)
        while lower < upper, characters[lower].isWhitespace { lower += 1 }
        while upper > lower, characters[upper - 1].isWhitespace { upper -= 1 }
        return lower..<upper
    }
}

// MARK: - Partial reading

extension ReferenceParser {
    /// The reading of one entry's text as far as it has got, by the steps `parse` takes. `parse`
    /// of the same text gives one entry, a `.reference`, exactly when the stage is `.complete`, and
    /// then with the same book, chapter and verses.
    public func partialReading(of text: String) -> PartialReading {
        let (characters, origin) = Self.visible(text)
        let entries = Self.entries(in: characters)
        guard let entry = entries.first else {
            return PartialReading(name: "", nameRange: 0..<0, books: .notFound, chapter: nil, verses: nil,
                                  numbersRange: nil, stage: .name, problem: nil)
        }
        // Offsets in the entry, moved into `text`.
        func place(_ offset: Int) -> Int { origin[entry.start + offset] }
        func place(_ range: Range<Int>) -> Range<Int> {
            range.isEmpty ? place(range.lowerBound)..<place(range.lowerBound)
                          : place(range.lowerBound)..<(place(range.upperBound - 1) + 1)
        }
        var noLineBook: BookLookup?
        let reading = read(entry.raw, lineBook: &noLineBook)

        let stage: PartialReading.Stage = switch (reading.match, reading.outcome) {
        case (_, .reference) where entries.count == 1: .complete
        case (.book, _): reading.numbers?.chapter == nil ? .chapter : .verse
        default: .name
        }
        // What only stops before the next number to type (`Ин 3:`, `Ин 3:16-`, `Ин 3:16,`), and a
        // name that is no single book, the stage says.
        var problem: ParsedEntry.Outcome? = switch reading.outcome {
        case .notAReference(.malformedNumbers, let at) where at == entry.raw.count: nil
        case .notAReference(let why, let at) where [.malformedNumbers, .trailingText].contains(why):
            .notAReference(why, at: place(at))
        default: nil
        }
        if problem == nil, entries.count > 1 {
            problem = .notAReference(.trailingText, at: place(entry.raw.count))
        }
        // The last item runs to where the reading of the numbers stopped.
        let lastItem = reading.numbers?.lastItem.map { item in
            var item = item
            let end = max(item.range.lowerBound, reading.numbersRange?.upperBound ?? 0)
            item.range = place(item.range.lowerBound..<end)
            return item
        }
        return PartialReading(
            name: reading.name, nameRange: place(reading.nameRange), books: reading.match,
            chapter: reading.numbers?.chapter, verses: reading.numbers?.verses,
            numbersRange: reading.numbersRange.map(place), stage: stage, problem: problem,
            itemsBefore: reading.numbers?.itemsBefore ?? [], lastItem: lastItem)
    }
}

// MARK: - The numbers

/// Reads the numbers: items separated by commas, each `P` or `P-P`, where a point `P` is `N` or
/// `N:N`, with spaces allowed around the separators. Each item is one span:
/// - a bare number before any `:` is a chapter (`22`, `22-23`), and in a one-chapter book a verse
///   of chapter 1 (`Иуд 3`);
/// - after a `:`, a bare number is a verse of the chapter the item before it ended in (`3:16,18`,
///   `5:5-6:2,4`), and so is a bare end after a verse (`3:16-18`).
/// A range whose start names no verse and whose end does (`3-4:2`) is no form.
private struct NumberReader {
    struct Stop: Error {
        var problem: ParsedEntry.Problem
        var at: Int
    }

    let text: [Character]
    var position: Int
    /// The book has one chapter: a bare number is never a chapter.
    let oneChapter: Bool

    /// What `read` got to in the first item, also when it threw: the chapter it starts in, and its
    /// verse or range within that chapter (never a backwards one; only the start of a range across
    /// chapters).
    private(set) var chapter: Int?
    private(set) var verses: ClosedRange<Int>?
    /// What `read` got to in the items, also when it threw: the spans of those before the last,
    /// and the last one as far as it was read. Its range runs from where it starts to where the
    /// reading stopped.
    private(set) var itemsBefore: [Reference.Span] = []
    private(set) var lastItem: PartialReading.Item?

    /// Whether the first point has been read.
    private var begun = false

    /// Problems in order of importance: numbers that are no form (a stray separator, a zero, a
    /// number too long, a number missing), then a range that runs backwards, then text after the
    /// numbers. So junk after a chapter (`3.16`, `3 16`) is trailing text.
    mutating func read() throws(Stop) -> [Reference.Span] {
        var spans: [Reference.Span] = []
        var current: Int?  // the chapter the item before ended in, once a `:` has been read
        var backwards: Int?
        repeat {
            itemsBefore = spans
            lastItem = PartialReading.Item(range: position..<position, chapterBefore: current, start: nil, end: nil,
                                           waiting: nil)
            let start = try point(versesOf: current)
            lastItem?.start = start.point
            var end = start
            if separator("-") {
                lastItem?.waiting = .end
                end = try point(versesOf: start.point.verse == nil ? nil : start.point.chapter,
                                colonAllowed: start.point.verse != nil)
                if (end.point.chapter, end.point.verse ?? 0) < (start.point.chapter, start.point.verse ?? 0) {
                    if backwards == nil { backwards = end.at }
                } else {
                    lastItem?.end = end.point
                }
            }
            if spans.isEmpty, let from = start.point.verse, let to = end.point.verse,
               end.point.chapter == start.point.chapter, to >= from {
                verses = from...to
            }
            if end.point.verse != nil { current = end.point.chapter }
            spans.append(Reference.Span(start: start.point, end: end.point))
        } while separator(",")

        let trailing = try rest()
        if let backwards { throw Stop(problem: .malformedNumbers, at: backwards) }
        if let trailing { throw Stop(problem: .trailingText, at: trailing) }
        return spans
    }

    /// Reads `N` or `N:V`; `at` is where `N` is. A bare `N` is a verse of `chapter` when one is
    /// given, else of chapter 1 in a one-chapter book, else a whole chapter. The first point read
    /// sets `chapter` and `verses` as far as it gets.
    private mutating func point(versesOf chapter: Int?, colonAllowed: Bool = true)
        throws(Stop) -> (point: Reference.Point, at: Int) {
        let isFirst = !begun
        begun = true
        let first = try number()
        let colon = skippingSpaces(from: position)
        let point: Reference.Point
        if separator(":") {
            guard colonAllowed else { throw Stop(problem: .malformedNumbers, at: colon) }
            if isFirst { self.chapter = first.value }
            lastItem?.waiting = .verse(chapter: first.value)
            point = Reference.Point(chapter: first.value, verse: try number().value)
        } else if let chapter = chapter ?? (oneChapter ? 1 : nil) {
            point = Reference.Point(chapter: chapter, verse: first.value)
        } else {
            point = Reference.Point(chapter: first.value, verse: nil)
        }
        if isFirst { (self.chapter, verses) = (point.chapter, point.verse.map { $0...$0 }) }
        lastItem?.waiting = nil
        return (point, first.at)
    }

    /// A positive number that fits an `Int`.
    private mutating func number() throws(Stop) -> (value: Int, at: Int) {
        let start = position
        while position < text.count, text[position].isASCIIDigit { position += 1 }
        guard position > start, let value = Int(String(text[start..<position])), value > 0 else {
            throw Stop(problem: .malformedNumbers, at: start)
        }
        return (value, start)
    }

    /// Takes `separator` and the spaces around it, or nothing.
    private mutating func separator(_ separator: Character) -> Bool {
        let next = skippingSpaces(from: position)
        guard next < text.count, text[next] == separator else { return false }
        position = skippingSpaces(from: next + 1)
        return true
    }

    /// Where the text after the numbers starts, or nil when there is none. A separator there means
    /// the numbers are no form at all.
    private func rest() throws(Stop) -> Int? {
        let next = skippingSpaces(from: position)
        guard next < text.count else { return nil }
        if [":", "-", ","].contains(text[next]) { throw Stop(problem: .malformedNumbers, at: next) }
        return next
    }

    private func skippingSpaces(from index: Int) -> Int {
        var index = index
        while index < text.count, text[index] == " " { index += 1 }
        return index
    }
}

private extension BookNames.Match {
    var books: [Book] {
        switch self {
        case .book(let book): [book]
        case .ambiguous(let candidates): candidates
        case .notFound: []
        }
    }
}

private extension Character {
    var isASCIIDigit: Bool { isASCII && isWholeNumber }
}
