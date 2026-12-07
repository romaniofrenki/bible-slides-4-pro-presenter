/// Reads the pasted list of references (IN-1, IN-2) into entries, one per reference, in order.
///
/// The list is split into lines (any line break) and each line into entries on `;`; empty ones are
/// skipped and every other one gives a `ParsedEntry`. Invisible format characters (a BOM, zero-width
/// spaces, direction marks, soft hyphens) are dropped first. An entry's numbers start at the first
/// digit that comes after a letter; the text before them is the book name, which `BookNames` looks
/// up as typed (only dashes and spaces are evened out first), with and without a leading list
/// marker (`1.`, `2)`, `(3)`). This version reads `CH:V` and `CH:V-V`.
/// It never asks whether a chapter or verse exists: that is the passage builder's question.
public struct ReferenceParser: Sendable {
    private let names: BookNames

    public init(names: BookNames = .standard) {
        self.names = names
    }

    public func parse(_ list: String) -> [ParsedEntry] {
        var entries: [ParsedEntry] = []
        let visible = String(String.UnicodeScalarView(list.unicodeScalars.filter { !Self.invisible.contains($0) }))
        let lines = visible.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        for (index, line) in lines.enumerated() {
            // The book of the entry before, on this line only.
            var lineBook: BookLookup?
            for piece in line.split(separator: ";", omittingEmptySubsequences: false) {
                let raw = Self.trimmed(piece)
                guard !raw.isEmpty else { continue }
                entries.append(read(raw, line: index + 1, lineBook: &lineBook))
            }
        }
        return entries
    }

    // MARK: - One entry

    /// The book name as typed and what it matched.
    private typealias BookLookup = (name: String, match: BookNames.Match)

    private func read(_ raw: String, line: Int, lineBook: inout BookLookup?) -> ParsedEntry {
        func entry(_ outcome: ParsedEntry.Outcome, inheritedName: String? = nil) -> ParsedEntry {
            ParsedEntry(raw: raw, line: line, outcome: outcome, standaloneText: inheritedName.map { "\($0) \(raw)" })
        }
        let typed = Array(raw)
        let text = typed.map(Self.evenedOut)
        guard let numbersStart = Self.numbersStart(in: text) else {
            return entry(.notAReference(.noNumbers, at: text.count))
        }

        let book: BookLookup
        var inheritedName: String?
        let name = Self.trimmed(text[..<numbersStart])
        if name.isEmpty {
            guard let previous = lineBook else { return entry(.notAReference(.noBook, at: 0)) }
            book = previous
            inheritedName = previous.name
        } else {
            book = (Self.trimmed(typed[..<numbersStart]), lookUp(name))
            lineBook = book
        }

        switch book.match {
        case .notFound:
            return entry(.bookNotFound(name: book.name), inheritedName: inheritedName)
        case .ambiguous(let candidates):
            return entry(.bookAmbiguous(name: book.name, candidates: candidates), inheritedName: inheritedName)
        case .book(let found):
            var numbers = NumberReader(text: text, position: numbersStart)
            do {
                let (chapter, from, to) = try numbers.read()
                return entry(.reference(.verses(found, chapter, from, to)), inheritedName: inheritedName)
            } catch {
                return entry(.notAReference(error.problem, at: error.at), inheritedName: inheritedName)
            }
        }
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

    private static func trimmed<C: BidirectionalCollection<Character>>(_ characters: C) -> String {
        String(characters.drop(while: \.isWhitespace).reversed().drop(while: \.isWhitespace).reversed())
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

    /// Problems in order of importance: numbers that are no form (a stray separator, a zero, a
    /// number too long), then a backwards range, then text after the numbers, then a form IN-3 will
    /// read. So junk after a chapter (`3.16`, `3 16`) is trailing text, never a later form.
    mutating func read() throws(Stop) -> (chapter: Int, from: Int, to: Int) {
        let formStart = position
        var supported = true
        let chapter = try number()
        var from = (value: 0, at: 0)
        var to = from
        if separator("-") {
            _ = try number()  // a chapter range: `3-4`
            supported = false
        } else if separator(":") {
            from = try number()
            to = from
            if separator("-") {
                to = try number()
                if separator(":") {
                    _ = try number()  // across chapters: `3:16-4:2`
                    supported = false
                }
            }
            while separator(",") {  // a verse list: `3:16,18`
                _ = try number()
                if separator("-") { _ = try number() }
                supported = false
            }
        } else {
            supported = false  // a whole chapter: `3`
        }

        let trailing = try rest()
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
