/// Reads the pasted list of references (IN-1, IN-2) into entries, one per reference, in order.
///
/// The list is split into lines (any line break) and each line into entries on `;`; empty ones are
/// skipped and every other one gives a `ParsedEntry`. Invisible format characters (a BOM, zero-width
/// spaces, direction marks, soft hyphens) are dropped first. An entry's numbers start at the first
/// digit that comes after a letter; the text before them is the book name, which `BookNames` looks
/// up as typed (only dashes and spaces are evened out first), with and without a leading list
/// marker (`1.`, `2)`, `(3)`). This version reads `CH:V` and `CH:V-V`.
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

    /// The entries of the list: split into lines on any line break and each line on `;`, trimmed,
    /// empty ones skipped. `start` is where the entry starts in `characters`; `line` is 1-based.
    private static func entries(in characters: [Character]) -> [(raw: String, line: Int, start: Int)] {
        var entries: [(raw: String, line: Int, start: Int)] = []
        var line = 1
        var pieceStart = 0
        for index in 0...characters.count {
            let isEnd = index == characters.count
            guard isEnd || characters[index] == ";" || characters[index].isNewline else { continue }
            let piece = trimmedRange(of: characters, in: pieceStart..<index)
            if !piece.isEmpty { entries.append((String(characters[piece]), line, piece.lowerBound)) }
            if !isEnd, characters[index].isNewline { line += 1 }
            pieceStart = index + 1
        }
        return entries
    }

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
        var numbers = NumberReader(text: text, position: numbersStart)
        let read = Result { () throws(NumberReader.Stop) in try numbers.read() }
        reading.numbers = numbers
        reading.numbersRange = Self.trimmedRange(of: text, in: numbersStart..<numbers.position)

        if nameRange.isEmpty {
            guard let previous = lineBook else {
                reading.outcome = .notAReference(.noBook, at: 0)
                return reading
            }
            (reading.inheritedName, reading.match) = previous
        } else {
            lineBook = (reading.name, reading.match)
        }
        let name = reading.inheritedName ?? reading.name
        switch (reading.match, read) {
        case (.notFound, _):
            reading.outcome = .bookNotFound(name: name)
        case (.ambiguous(let candidates), _):
            reading.outcome = .bookAmbiguous(name: name, candidates: candidates)
        case (.book(let book), .success(let (chapter, from, to))):
            reading.outcome = .reference(.verses(book, chapter, from, to))
        case (.book, .failure(let stop)):
            reading.outcome = .notAReference(stop.problem, at: stop.at)
        }
        return reading
    }

    /// A name that starts with a list marker pasted from a numbered list (`1. Ин`) is looked up
    /// with and without it; every book either reading gives is a candidate. `1 Ин` has no marker.
    private func lookUp(_ name: String) -> BookNames.Match {
        let whole = names.match(name)
        guard let marker = name.prefixMatch(of: Self.listMarker) else { return whole }
        let books = Set(whole.books + names.match(String(name[marker.range.upperBound...])).books)
        switch books.count {
        case 0: return .notFound
        case 1: return .book(books.first!)
        default: return .ambiguous(books.sorted())
        }
    }

    /// `1.`, `12)`, `(3)` and the spaces after it.
    nonisolated(unsafe) private static let listMarker = #/^(?:[0-9]+[.)]|\([0-9]+\))\s*/#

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
        let laterForm = reading.numbers?.laterForm ?? false

        let stage: PartialReading.Stage = switch (reading.match, reading.outcome) {
        case (_, .reference) where entries.count == 1: .complete
        case (.book, _): reading.numbers?.chapter == nil ? .chapter : .verse
        default: .name
        }
        // What only stops before the next number to type (`Ин 3`, `Ин 3:`, `Ин 3:16-`), and a name
        // that is no single book, the stage says.
        var problem: ParsedEntry.Outcome? = switch reading.outcome {
        case .notAReference(.malformedNumbers, let at) where at == entry.raw.count && !laterForm: nil
        case .notAReference(.unsupportedForm, _) where !laterForm: nil
        case .notAReference(let why, let at) where [.malformedNumbers, .unsupportedForm, .trailingText].contains(why):
            .notAReference(why, at: place(at))
        default: nil
        }
        if problem == nil, entries.count > 1 {
            problem = .notAReference(.trailingText, at: place(entry.raw.count))
        }
        return PartialReading(
            name: reading.name, nameRange: place(reading.nameRange), books: reading.match,
            chapter: reading.numbers?.chapter, verses: reading.numbers?.verses,
            numbersRange: reading.numbersRange.map(place), stage: stage, problem: problem)
    }
}

// MARK: - The numbers

/// Reads `CH[:V[-[CH:]V]][,V[-V]…]` or `CH[-CH]`, the forms of IN-2 and IN-3, with spaces allowed
/// around the separators, and returns the two forms this version reads: `CH:V` and `CH:V-V`.
private struct NumberReader {
    struct Stop: Error {
        var problem: ParsedEntry.Problem
        var at: Int
    }

    let text: [Character]
    var position: Int

    /// What `read` got to, also when it threw: the chapter, and the verse or the range within it
    /// (never a backwards one).
    private(set) var chapter: Int?
    private(set) var verses: ClosedRange<Int>?
    /// The numbers went on into a form IN-3 will read: a chapter range, a range across chapters or
    /// a verse list. A whole chapter is not counted: it is a reference waiting for its verse.
    private(set) var laterForm = false

    /// Problems in order of importance: numbers that are no form (a stray separator, a zero, a
    /// number too long), then a backwards range, then text after the numbers, then a form IN-3 will
    /// read. So junk after a chapter (`3.16`, `3 16`) is trailing text, never a later form.
    mutating func read() throws(Stop) -> (chapter: Int, from: Int, to: Int) {
        let formStart = position
        let chapter = try number()
        self.chapter = chapter.value
        var from = (value: 0, at: 0)
        var to = from
        if separator("-") {
            laterForm = true  // a chapter range: `3-4`
            _ = try number()
        } else if separator(":") {
            from = try number()
            to = from
            verses = from.value...from.value
            if separator("-") {
                to = try number()
                if to.value >= from.value { verses = from.value...to.value }
                if separator(":") {
                    laterForm = true  // across chapters: `3:16-4:2`; `to` was a chapter
                    verses = from.value...from.value
                    _ = try number()
                }
            }
            while separator(",") {  // a verse list: `3:16,18`
                laterForm = true
                _ = try number()
                if separator("-") { _ = try number() }
            }
        }

        let trailing = try rest()
        let supported = !laterForm && verses != nil  // not a later form, and not a whole chapter
        if supported, to.value < from.value { throw Stop(problem: .malformedNumbers, at: to.at) }
        if let trailing { throw Stop(problem: .trailingText, at: trailing) }
        if !supported { throw Stop(problem: .unsupportedForm, at: formStart) }
        return (chapter.value, from.value, to.value)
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
