import Foundation
import SlidesCore

/// One book as its USFM file holds it: `chapters[c - 1][v]` is chapter c, verse v, with the same
/// indexing as `TranslationData.BookData` (index 0 is the text before verse 1, or nil; a nil after
/// it is a gap). The text is raw: not cleaned, only its markup removed and its lines joined by
/// one space; spaces inside a line stay as the source has them.
public struct USFMBook: Equatable, Sendable {
    public var code: String
    public var chapters: [[String?]]
    /// The header's first `\toc2` (USFM's short name), trimmed; nil when there is none or it is blank.
    public var shortName: String?
    /// The header's first `\h` (the running header), trimmed; nil when there is none or it is blank.
    public var header: String?

    public init(code: String, chapters: [[String?]], shortName: String? = nil, header: String? = nil) {
        self.code = code
        self.chapters = chapters
        self.shortName = shortName
        self.header = header
    }

    /// The book's name: its `\toc2`, else its `\h`, else its code.
    public var name: String { shortName ?? header ?? code }
}

/// Why a USFM file can't be read: each names the file, and the line or chapter where it can.
public enum USFMError: ExplainedError, Equatable, Sendable {
    /// A marker the reader doesn't know, or a known one where it can't stand (`\h` after `\c 1`).
    case unknownMarker(String, file: String, line: Int)
    /// A chapter or verse number that isn't a positive integer, with its marker (`\v 1-2`).
    case invalidNumber(String, file: String, line: Int)
    /// A chapter number above 200 or a verse number above 300, with its marker (`\v 301`): no
    /// real book has one, and a hostile file can't make the reader build a huge chapter.
    case numberOutOfRange(String, file: String, line: Int)
    /// No `\id CODE` as the file's first marker.
    case missingBookID(file: String)
    case verseOutsideChapter(file: String, line: Int)
    case duplicateVerse(file: String, chapter: Int, verse: Int)
    /// A second file with the same book.
    case duplicateBook(String, file: String)
    /// A `\c` whose number isn't the one after the chapter before (a skipped or repeated chapter,
    /// or a book that doesn't start at 1).
    case chapterOutOfOrder(file: String, chapter: Int, line: Int)
    /// A chapter with no `\v` in it.
    case chapterWithoutVerses(file: String, chapter: Int)
    /// A note (`\f`) that doesn't end on the line it starts on.
    case unclosedNote(file: String, line: Int)
    /// A character style's closing marker (`\add*`) where that style isn't the innermost open one.
    case styleNotOpen(String, file: String, line: Int)
    /// A character style (`\add`, on `line`) still open at the next verse, paragraph, heading or
    /// chapter, at the file's end, or at the end of the note it was opened in.
    case unclosedStyle(String, file: String, line: Int)

    public var sentence: String {
        func at(_ file: String, _ line: Int) -> String { "\"\(file)\", line \(line): " }
        return switch self {
        case .unknownMarker(let marker, let file, let line): at(file, line) + "the marker \(marker) isn't one the app reads here"
        case .invalidNumber(let marker, let file, let line): at(file, line) + "\(marker) isn't a chapter or verse number the app reads"
        case .numberOutOfRange(let marker, let file, let line):
            at(file, line) + "\(marker) is above the numbers the app takes (\(NumberCaps.chapter) chapters, \(NumberCaps.verse) verses)"
        case .missingBookID(let file): "\"\(file)\" doesn't start with \\id and its book's code"
        case .verseOutsideChapter(let file, let line): at(file, line) + "a verse before any chapter"
        case .duplicateVerse(let file, let chapter, let verse): "\"\(file)\": verse \(chapter):\(verse) is given twice"
        case .duplicateBook(let code, let file): "\"\(file)\": the book \(code) is in another file too"
        case .chapterOutOfOrder(let file, let chapter, let line): at(file, line) + "chapter \(chapter) doesn't follow the chapter before"
        case .chapterWithoutVerses(let file, let chapter): "\"\(file)\": chapter \(chapter) has no verses"
        case .unclosedNote(let file, let line): at(file, line) + "a note (\\f) doesn't end on its line"
        case .styleNotOpen(let marker, let file, let line): at(file, line) + "\(marker) closes a style that isn't open"
        case .unclosedStyle(let marker, let file, let line): at(file, line) + "\(marker) isn't closed"
        }
    }

    public func sentence(themeFile: String) -> String { sentence }
}

/// Reads the USFM files of eBible.org's Synodal and KJV: exactly the markers those files use,
/// and an error for any other, so nothing unknown slips into the text or out of it.
public enum USFMReader {
    /// What a marker does. `\id` (the first marker), `\c` and `\v` are the reader's own.
    enum Marker {
        /// Before the first `\c` only: the book's titles, skipped, but for the names `\toc2` and `\h`.
        case header
        /// After `\c`: its text, and the lines after it, join the current verse with a space;
        /// before the chapter's first `\v` they are the chapter's title (verse 0). A blank line
        /// (`\b`) has no text.
        case paragraph
        /// A heading inside the text: it gives nothing, nor do the lines after it, up to the next
        /// paragraph, verse or chapter. The verse before it goes on after it.
        case heading
        /// A character style, opening or closing: its text stays as the source spaces it, with
        /// nothing added at the marker; an opening marker's attributes (`|strong="H1"`) are dropped.
        case character
        /// A footnote, which gives nothing: `\f` starts it and `\f*` ends it on the same line.
        case noteStart, noteEnd
        /// The parts of a footnote, only inside one.
        case noteText
    }

    /// Every marker the source files use, besides `\id`, `\c` and `\v`. Nested character
    /// styles (`\+w` inside `\nd`) are listed as the files write them.
    static let markers: [String: Marker] = [
        #"\h"#: .header, #"\toc1"#: .header, #"\toc2"#: .header, #"\toc3"#: .header,
        #"\mt1"#: .header, #"\mt2"#: .header,
        #"\p"#: .paragraph, #"\m"#: .paragraph, #"\q1"#: .paragraph, #"\d"#: .paragraph, #"\b"#: .paragraph,
        // Psalm 119's letters (with `\tl`) and the notes after Paul's letters.
        #"\s1"#: .heading,
        // A word with its dictionary number; added words; the divine name; words of Jesus; a
        // transliterated word. All are typography in print; the slides show their words plain.
        #"\w"#: .character, #"\w*"#: .character, #"\+w"#: .character, #"\+w*"#: .character,
        #"\add"#: .character, #"\add*"#: .character, #"\+add"#: .character, #"\+add*"#: .character,
        #"\nd"#: .character, #"\nd*"#: .character, #"\+nd"#: .character, #"\+nd*"#: .character,
        #"\wj"#: .character, #"\wj*"#: .character,
        #"\tl"#: .character, #"\tl*"#: .character,
        #"\f"#: .noteStart, #"\f*"#: .noteEnd, #"\fr"#: .noteText, #"\ft"#: .noteText,
    ]

    /// One book from one file's text. `file` only names the file in errors.
    public static func book(from text: String, file: String) throws(USFMError) -> USFMBook {
        var book = BookBuilder(file: file)
        var body = text[...]
        if body.first == "\u{FEFF}" { body = body.dropFirst() }
        // Any line end: `\r\n` is one Character, so splitting on "\n" alone would miss it.
        for (index, line) in body.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).enumerated() {
            try book.read(pieces(of: line), line: index + 1)
        }
        return try book.finish()
    }

    /// Every `*.usfm` file in the folder that holds one of the 66 books, in canon order. Files of
    /// other books (front matter, by their `\id`) are skipped.
    public static func books(inFolder folder: URL) throws -> [USFMBook] {
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "usfm" }
        return try books(from: files.map { url in (file: url.lastPathComponent, text: try String(contentsOf: url, encoding: .utf8)) })
    }

    /// The books of files' texts, read in memory, as `books(inFolder:)` reads a folder: the files in
    /// the order of their names, the 66 books in canon order, other books skipped, a book in two
    /// files an error naming the later one. `file` only names the file in errors.
    public static func books(from files: [(file: String, text: String)]) throws(USFMError) -> [USFMBook] {
        var books: [Book: USFMBook] = [:]
        for (name, text) in files.sorted(by: { $0.file < $1.file }) {
            let book = try Self.book(from: text, file: name)
            guard let key = Book(code: book.code) else { continue }
            guard books[key] == nil else { throw .duplicateBook(book.code, file: name) }
            books[key] = book
        }
        return books.sorted { $0.key < $1.key }.map(\.value)
    }

    /// A line cut at its markers: the text before the first marker (marker nil), then each marker
    /// with the text up to the next one.
    private static func pieces(of line: Substring) -> [(marker: String?, text: Substring)] {
        var result: [(marker: String?, text: Substring)] = []
        var rest = line
        if let first = rest.firstIndex(of: "\\") {
            if first > rest.startIndex { result.append((nil, rest[..<first])) }
            rest = rest[first...]
        } else {
            return [(nil, rest)]
        }
        while !rest.isEmpty {
            // rest starts with a backslash: the marker is it, an optional `+`, ASCII letters and
            // digits, and an optional closing `*`.
            var end = rest.index(after: rest.startIndex)
            if end < rest.endIndex, rest[end] == "+" { end = rest.index(after: end) }
            while end < rest.endIndex, rest[end].isASCII, rest[end].isLetter || rest[end].isNumber {
                end = rest.index(after: end)
            }
            if end < rest.endIndex, rest[end] == "*" { end = rest.index(after: end) }
            let next = rest[end...].firstIndex(of: "\\") ?? rest.endIndex
            result.append((String(rest[..<end]), rest[end..<next]))
            rest = rest[next...]
        }
        return result
    }
}

/// The reader's state while it walks one file's markers in order.
private struct BookBuilder {
    let file: String
    var code: String?
    /// The header's first non-blank `\toc2` and `\h`.
    var shortName: String?
    var header: String?
    var inHeader = true
    /// chapter → verse → its stretches of text, one per line or paragraph; verse 0 collects
    /// what comes before verse 1. Character styles add to the stretch they stand in.
    var text: [Int: [Int: [String]]] = [:]
    var chapter = 0
    var verse = 0
    var inHeading = false
    var inNote = false
    /// The character styles open now, innermost last, each with the line it opened on.
    var styles: [(marker: String, line: Int)] = []
    /// How many styles were open when the current note started: the note closes only its own.
    var stylesAtNote = 0
    /// No text of the current line is kept yet: the next text starts a new stretch.
    var atLineStart = true

    init(file: String) { self.file = file }

    mutating func read(_ pieces: [(marker: String?, text: Substring)], line: Int) throws(USFMError) {
        atLineStart = true
        for piece in pieces {
            try take(piece, line: line)
        }
        if inNote { throw .unclosedNote(file: file, line: line) }
    }

    private mutating func take(_ piece: (marker: String?, text: Substring), line: Int) throws(USFMError) {
        guard let marker = piece.marker else {
            if code == nil, !piece.text.allSatisfy(\.isWhitespace) { throw .missingBookID(file: file) }
            keep(piece.text, newStretch: true)
            return
        }
        guard code != nil else {
            guard marker == #"\id"#, let id = piece.text.split(whereSeparator: \.isWhitespace).first else {
                throw .missingBookID(file: file)
            }
            code = String(id)
            return
        }
        switch (marker, USFMReader.markers[marker]) {
        case (#"\c"#, _) where !inNote:
            try stylesAreClosed()
            let next = try number(marker, piece.text, line: line, cap: NumberCaps.chapter)
            guard next == chapter + 1 else { throw .chapterOutOfOrder(file: file, chapter: next, line: line) }
            chapter = next
            verse = 0
            inHeader = false
            inHeading = false
            if text[chapter] == nil { text[chapter] = [:] }
        case (#"\v"#, _) where inHeader:
            throw .verseOutsideChapter(file: file, line: line)
        case (#"\v"#, _) where !inNote:
            try stylesAreClosed()
            let words = piece.text.drop(while: \.isWhitespace)
            let numberEnd = words.firstIndex(where: \.isWhitespace) ?? words.endIndex
            verse = try number(marker, words[..<numberEnd], line: line, cap: NumberCaps.verse)
            guard text[chapter]?[verse] == nil else {
                throw .duplicateVerse(file: file, chapter: chapter, verse: verse)
            }
            inHeading = false
            text[chapter, default: [:]][verse] = []
            keep(words[numberEnd...], newStretch: true)
        case (_, .header?) where inHeader:
            let value = piece.text.trimmingCharacters(in: .whitespaces)
            guard !value.isEmpty else { break }
            if marker == #"\toc2"#, shortName == nil { shortName = value }
            if marker == #"\h"#, header == nil { header = value }
        case (_, let kind?) where !inHeader:
            try take(kind, marker, piece.text, line: line)
        default:
            throw .unknownMarker(marker, file: file, line: line)
        }
    }

    /// A listed marker after the header.
    private mutating func take(_ kind: USFMReader.Marker, _ marker: String, _ text: Substring, line: Int) throws(USFMError) {
        switch kind {
        case .paragraph where !inNote:
            try stylesAreClosed()
            inHeading = false
            keep(text, newStretch: true)
        case .heading where !inNote:
            try stylesAreClosed()
            inHeading = true
        case .character where marker.hasSuffix("*"):
            guard styles.last?.marker == String(marker.dropLast()), !inNote || styles.count > stylesAtNote else {
                throw .styleNotOpen(marker, file: file, line: line)
            }
            styles.removeLast()
            keep(text, newStretch: false)
        case .character:
            styles.append((marker, line))
            // One space after an opening marker belongs to the marker; attributes end at the next marker.
            let content = text.first?.isWhitespace == true ? text.dropFirst() : text
            keep(content.prefix { $0 != "|" }, newStretch: false)
        case .noteStart where !inNote:
            inNote = true
            stylesAtNote = styles.count
        case .noteEnd where inNote:
            try stylesAreClosed(downTo: stylesAtNote)
            inNote = false
            keep(text, newStretch: false)
        case .noteText where inNote:
            break
        default:
            throw .unknownMarker(marker, file: file, line: line)
        }
    }

    /// A verse, paragraph, heading or chapter (or a note's end, for the styles opened in the
    /// note) closes no style: one still open is an error naming where it opened.
    private func stylesAreClosed(downTo depth: Int = 0) throws(USFMError) {
        if styles.count > depth, let open = styles.last {
            throw .unclosedStyle(open.marker, file: file, line: open.line)
        }
    }

    /// Adds verse text to the current verse, unless it belongs to the header, a heading or a note.
    private mutating func keep(_ piece: Substring, newStretch: Bool) {
        guard !inHeader, !inHeading, !inNote else { return }
        var stretches = text[chapter, default: [:]][verse, default: []]
        if newStretch || atLineStart || stretches.isEmpty {
            stretches.append(String(piece))
        } else {
            stretches[stretches.count - 1] += piece
        }
        text[chapter, default: [:]][verse] = stretches
        atLineStart = false
    }

    func finish() throws(USFMError) -> USFMBook {
        guard let code else { throw .missingBookID(file: file) }
        try stylesAreClosed()
        // Chapters run 1, 2, 3… without a gap: `\c` checks each number against the one before.
        let chapters = try (0..<chapter).map { index throws(USFMError) -> [String?] in
            let verses = text[index + 1] ?? [:]
            let last = verses.keys.max() ?? 0
            guard last > 0 else { throw .chapterWithoutVerses(file: file, chapter: index + 1) }
            // A verse marker with no text is a gap, like a missing marker.
            return (0...last).map { verses[$0].map(joined).flatMap { $0.isEmpty ? nil : $0 } }
        }
        return USFMBook(code: code, chapters: chapters, shortName: shortName, header: header)
    }

    /// A positive integer up to `cap`, or an error naming the marker and what follows it.
    private func number(_ marker: String, _ text: Substring, line: Int, cap: Int) throws(USFMError) -> Int {
        let digits = text.trimmingCharacters(in: .whitespaces)
        guard digits.allSatisfy({ $0.isASCII && $0.isNumber }), let value = Int(digits), value > 0 else {
            throw .invalidNumber(digits.isEmpty ? marker : "\(marker) \(digits)", file: file, line: line)
        }
        guard value <= cap else { throw .numberOutOfRange("\(marker) \(digits)", file: file, line: line) }
        return value
    }

    /// The stretches, each trimmed, the empty ones dropped, joined by one space.
    private func joined(_ pieces: [String]) -> String {
        pieces.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}
