import Foundation
import SlidesCore

/// One book as its USFM file holds it: `chapters[c - 1][v]` is chapter c, verse v, with the same
/// indexing as `TranslationData.BookData` (index 0 is the text before verse 1, or nil; a nil after
/// it is a gap). The text is raw: not cleaned, only its lines joined by one space.
public struct USFMBook: Equatable, Sendable {
    public var code: String
    public var chapters: [[String?]]

    public init(code: String, chapters: [[String?]]) {
        self.code = code
        self.chapters = chapters
    }
}

public enum USFMError: Error, Equatable {
    /// A marker the reader doesn't know, or a known one where it can't stand (`\h` after `\c 1`).
    case unknownMarker(String, file: String, line: Int)
    /// A chapter or verse number that isn't a positive integer, with its marker (`\v 1-2`).
    case invalidNumber(String, file: String, line: Int)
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
}

/// Reads the USFM files of eBible.org's Synodal: exactly the markers those files use, and an
/// error for any other, so nothing unknown slips into the text or out of it.
public enum USFMReader {
    /// Before the first `\c`. Only `\id` is read (the book's code); the rest are titles.
    static let headerMarkers: Set = [#"\id"#, #"\h"#, #"\toc1"#, #"\toc2"#, #"\toc3"#, #"\mt1"#]
    /// After `\c`: each one's text, and the lines after it, join the current verse; before the
    /// chapter's first `\v` they are the chapter's title (verse 0).
    static let paragraphMarkers: Set = [#"\p"#, #"\m"#, #"\q1"#, #"\d"#]

    /// One book from one file's text. `file` only names the file in errors.
    public static func book(from text: String, file: String) throws(USFMError) -> USFMBook {
        var book = BookBuilder(file: file)
        var body = text[...]
        if body.first == "\u{FEFF}" { body = body.dropFirst() }
        // Any line end: `\r\n` is one Character, so splitting on "\n" alone would miss it.
        for (index, line) in body.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).enumerated() {
            for piece in pieces(of: line) {
                try book.take(piece, line: index + 1)
            }
        }
        return try book.finish()
    }

    /// Every `*.usfm` file in the folder that holds one of the 66 books, in canon order. Files of
    /// other books (front matter, by their `\id`) are skipped.
    public static func books(inFolder folder: URL) throws -> [USFMBook] {
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "usfm" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        var books: [Book: USFMBook] = [:]
        for url in files {
            let name = url.lastPathComponent
            let book = try Self.book(from: String(contentsOf: url, encoding: .utf8), file: name)
            guard let key = Book(code: book.code) else { continue }
            guard books[key] == nil else { throw USFMError.duplicateBook(book.code, file: name) }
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
    var inHeader = true
    /// chapter → verse → its pieces of text; verse 0 collects what comes before verse 1.
    var text: [Int: [Int: [Substring]]] = [:]
    var chapter = 0
    var verse = 0

    init(file: String) { self.file = file }

    mutating func take(_ piece: (marker: String?, text: Substring), line: Int) throws(USFMError) {
        guard let marker = piece.marker else {
            if code == nil, !piece.text.allSatisfy(\.isWhitespace) { throw .missingBookID(file: file) }
            if !inHeader { text[chapter, default: [:]][verse, default: []].append(piece.text) }
            return
        }
        guard code != nil else {
            guard marker == #"\id"#, let id = piece.text.split(whereSeparator: \.isWhitespace).first else {
                throw .missingBookID(file: file)
            }
            code = String(id)
            return
        }
        switch marker {
        case #"\c"#:
            let next = try number(marker, piece.text, line: line)
            guard next == chapter + 1 else { throw .chapterOutOfOrder(file: file, chapter: next, line: line) }
            chapter = next
            verse = 0
            inHeader = false
            if text[chapter] == nil { text[chapter] = [:] }
        case #"\v"# where inHeader:
            throw .verseOutsideChapter(file: file, line: line)
        case #"\v"#:
            let words = piece.text.drop(while: \.isWhitespace)
            let numberEnd = words.firstIndex(where: \.isWhitespace) ?? words.endIndex
            verse = try number(marker, words[..<numberEnd], line: line)
            guard text[chapter]?[verse] == nil else {
                throw .duplicateVerse(file: file, chapter: chapter, verse: verse)
            }
            text[chapter, default: [:]][verse] = [words[numberEnd...]]
        case _ where inHeader && marker != #"\id"# && USFMReader.headerMarkers.contains(marker):
            break
        case _ where !inHeader && USFMReader.paragraphMarkers.contains(marker):
            text[chapter, default: [:]][verse, default: []].append(piece.text)
        default:
            throw .unknownMarker(marker, file: file, line: line)
        }
    }

    func finish() throws(USFMError) -> USFMBook {
        guard let code else { throw .missingBookID(file: file) }
        // Chapters run 1, 2, 3… without a gap: `\c` checks each number against the one before.
        let chapters = try (0..<chapter).map { index throws(USFMError) -> [String?] in
            let verses = text[index + 1] ?? [:]
            let last = verses.keys.max() ?? 0
            guard last > 0 else { throw .chapterWithoutVerses(file: file, chapter: index + 1) }
            // A verse marker with no text is a gap, like a missing marker.
            return (0...last).map { verses[$0].map(joined).flatMap { $0.isEmpty ? nil : $0 } }
        }
        return USFMBook(code: code, chapters: chapters)
    }

    /// A positive integer, or an error naming the marker and what follows it.
    private func number(_ marker: String, _ text: Substring, line: Int) throws(USFMError) -> Int {
        let digits = text.trimmingCharacters(in: .whitespaces)
        guard digits.allSatisfy({ $0.isASCII && $0.isNumber }), let value = Int(digits), value > 0 else {
            throw .invalidNumber(digits.isEmpty ? marker : "\(marker) \(digits)", file: file, line: line)
        }
        return value
    }

    /// The pieces, each trimmed, the empty ones dropped, joined by one space.
    private func joined(_ pieces: [Substring]) -> String {
        pieces.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}
