import BibleSources
import Foundation
import SlidesCore
import TestSupport
import Testing
import TranslationTools

/// The vetted eBible `eng-kjv2006` USFM files (gitignored, never committed). E05-T01: these tests
/// run only where that folder exists, and are skipped elsewhere.
let kjvFolder = LocalFiles.url(env: "EBIBLE_KJV_USFM", default: "local/quarantine/ebible-kjv/usfm")

@Suite(.enabled(if: kjvFolder != nil, "E05-T01: the eBible eng-kjv2006 USFM folder is not on this machine"))
struct KJVSourceTests {
    let folder = kjvFolder!

    @Test func readerKeepsEveryWordTheSourceKeeps() throws {
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "usfm" }
        let books = try USFMReader.books(inFolder: folder)
        #expect(files.count == 66)
        #expect(books.map(\.code) == Book.all.map(\.code))

        var total = 0
        for file in files {
            let source = try kjvSourceWords(String(contentsOf: file, encoding: .utf8))
            let book = try #require(books.first { $0.code == source.code })
            let read = book.chapters.joined().compactMap { $0 }.flatMap(words)
            #expect(read == source.words, "\(file.lastPathComponent): the reader's words differ from the file's")
            total += source.words.count
        }
        let verses = books.flatMap(\.chapters).map { $0.dropFirst().compactMap { $0 }.count }.reduce(0, +)
        // The research note's counts (docs/research/2026-12-07-synodal-data.md), found by another method.
        #expect(verses == 31102)
        #expect(total == 793_249)
        print("E05-T01 source: \(files.count) files, \(verses) verses, \(total) words compared")
    }

    @Test func cleaningRemovesOnlyTheParagraphMark() throws {
        var verses = 0, marks = 0
        for usfm in try USFMReader.books(inFolder: folder) {
            let book = try #require(Book(code: usfm.code))
            for (chapterIndex, texts) in usfm.chapters.enumerated() {
                for (verse, raw) in texts.enumerated() {
                    guard let raw else { continue }
                    let location = VerseLocation(book: book, chapter: chapterIndex + 1, verse: verse)
                    let text = try TextCleaner.ebibleKJV.clean(raw, at: location)
                    // Apart from `¶` and whitespace, the same characters in the same order.
                    let kept = { (text: String) in text.filter { $0 != "¶" && !$0.isWhitespace } }
                    #expect(kept(text) == kept(raw), "\(location)")
                    #expect(!text.contains("¶") && !text.contains("  "), "\(location)")
                    #expect(text == text.trimmingCharacters(in: .whitespaces), "\(location)")
                    verses += 1
                    marks += raw.filter { $0 == "¶" }.count
                }
            }
        }
        #expect(marks == 2970)
        print("E05-T01 source: \(verses) verses cleaned (titles included), \(marks) paragraph marks removed")
    }

    @Test func buildsTheWholeKJVWithItsRecipe() throws {
        let recipe = try TranslationRecipe(decoding: Data(contentsOf: kjvRecipeFile))

        let data = try TranslationBuilder.build(recipe: recipe, usfmFolder: folder)

        let chapters = data.books.flatMap(\.chapters)
        #expect(data.info == recipe.info)
        #expect(data.books.map(\.code) == Book.all.map(\.code))
        #expect(chapters.count == 1189)
        #expect(chapters.map { $0.dropFirst().compactMap { $0 }.count }.reduce(0, +) == 31102)
        #expect(chapters.compactMap(\.first).compactMap { $0 }.count == 116)
        #expect(chapters.allSatisfy { !$0.dropFirst().contains(nil) }, "no gaps in this source")
    }

    /// The book's code and the words of its verse text in order, found without the reader: the
    /// header lines and headings dropped, the notes and the dictionary numbers cut out, the
    /// character styles removed without a space (the source writes `therein` as two tagged words,
    /// `\w there|…\w*\w in|…\w*`, and `that` once as `\w tha|…\w*t`), then the numbers of `\c` and `\v`
    /// and every other marker replaced by a space.
    private func kjvSourceWords(_ text: String) throws -> (code: String, words: [String]) {
        let lines = text.split(separator: "\n").map { $0.drop { $0 == "\u{FEFF}" } }
        let code = try #require(lines.first?.split(separator: " ").dropFirst().first)
        let dropped = #/^\\(id|h|toc\d|mt\d|s\d)\b/#
        let note = #/\\f .*?\\f\*/#
        let attributes = #/\|[^\\]*/#
        let style = #/\\\+?(w|add|nd|wj|tl)(\*|\s)/#
        let numbered = #/\\[cv]\s+\d+/#
        let marker = #/\\\+?[a-z0-9]*\*?/#
        let body = lines.filter { $0.firstMatch(of: dropped) == nil }.map {
            $0.replacing(note, with: "").replacing(attributes, with: "").replacing(style, with: "")
                .replacing(numbered, with: " ").replacing(marker, with: " ")
        }
        return (String(code), body.flatMap { words(String($0)) })
    }
}

/// The vetted versification tables (gitignored). E05-T01: the KJV's numbering against the
/// `eng` table runs only where they exist.
private let nidaFolder = LocalFiles.url(env: "NIDA_VERSIFICATION", default: "local/quarantine/nida-versification")

@Suite(.enabled(if: nidaFolder != nil, "E05-T01: the nida versification tables are not on this machine"))
struct KJVNumberingTests {
    /// Every verse of the bundled KJV mapped through its corrections (a listed verse → all its
    /// targets, none for `null`; any other verse → itself) gives exactly the `eng` table's verses
    /// (`maxVerses`, all 66 books; titles, verse 0, are not in the table), each once.
    @Test func everyVerseMapsOntoTheEngTableOnce() throws {
        let table = try JSONDecoder().decode(
            EngTable.self,
            from: Data(contentsOf: nidaFolder!.appendingPathComponent("versification-mappings/standard-mappings/eng.json"))
        )
        let kjv = try BundledTranslations.load("kjv")
        #expect(kjv.translation.numbering.scheme == "eng")
        var corrections: [Location: [Location]] = [:]
        for correction in kjv.translation.numbering.corrections {
            let targets = try correction.to.map(locations) ?? []
            for source in try locations(correction.from) { corrections[source] = targets }
        }

        var mapped: [Location] = []
        for book in kjv.books {
            for (index, verses) in book.chapters.enumerated() {
                for verse in verses.indices.dropFirst() where verses[verse] != nil {
                    let location = Location(book: book.code, chapter: index + 1, verse: verse)
                    mapped += corrections[location] ?? [location]
                }
            }
        }
        var expected: Set<Location> = []
        for book in Book.all {
            let counts = try #require(table.maxVerses[book.code], "\(book.code)").map { Int($0)! }
            for (index, count) in counts.enumerated() {
                expected.formUnion((1...count).map { Location(book: book.code, chapter: index + 1, verse: $0) })
            }
        }

        let twice = Dictionary(grouping: mapped, by: { $0 }).filter { $0.value.count > 1 }.keys.map(\.description)
        #expect(twice.sorted() == [], "produced twice")
        #expect(Set(mapped).subtracting(expected).map(\.description).sorted() == [], "not in the eng table")
        #expect(expected.subtracting(mapped).map(\.description).sorted() == [], "eng verses with no KJV verse")
    }

    /// Counts alone would also accept `REV 12:17` → `REV 12:17-18`. The text says where the
    /// table's 12:18 is: the KJV's 13:1 begins with it (typed from the USFM file).
    @Test func revelation13_1HoldsTheTables12_18() throws {
        let kjv = try BundledTranslations.load("kjv")
        let rev = try #require(Book(code: "REV"))
        #expect(kjv.text(at: VerseLocation(book: rev, chapter: 13, verse: 1))?.hasPrefix("And I stood upon the sand of the sea") == true)
        #expect(kjv.text(at: VerseLocation(book: rev, chapter: 12, verse: 17))?.hasSuffix("the testimony of Jesus Christ.") == true)
        #expect(kjv.translation.numbering.corrections.contains(.init(from: "REV 13:1", to: "REV 12:18,REV 13:1")))
    }

    private struct EngTable: Decodable {
        var maxVerses: [String: [String]]
    }

    private struct Location: Hashable, CustomStringConvertible {
        var book: String, chapter: Int, verse: Int
        var description: String { "\(book) \(chapter):\(verse)" }
    }

    /// The corrections' notation: a comma list of `BOOK C:V` or `BOOK C:V-V` (within one chapter).
    private func locations(_ text: String) throws -> [Location] {
        try text.split(separator: ",").flatMap { part in
            let match = try #require(part.wholeMatch(of: #/([1-3A-Z]{3}) (\d+):(\d+)(?:-(\d+))?/#), "\(text)")
            let chapter = Int(match.2)!, first = Int(match.3)!
            let last = match.4.map { Int($0)! } ?? first
            #expect(first <= last, "\(text)")
            return (first...last).map { Location(book: String(match.1), chapter: chapter, verse: $0) }
        }
    }
}
