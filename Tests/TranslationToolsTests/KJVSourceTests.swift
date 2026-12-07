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

/// The vetted versification tables (gitignored). E05-T01: the KJV's verse counts against the
/// `eng` table run only where they exist.
private let nidaFolder = LocalFiles.url(env: "NIDA_VERSIFICATION", default: "local/quarantine/nida-versification")

@Suite(
    .enabled(if: kjvFolder != nil, "E05-T01: the eBible eng-kjv2006 USFM folder is not on this machine"),
    .enabled(if: nidaFolder != nil, "E05-T01: the nida versification tables are not on this machine")
)
struct KJVNumberingTests {
    /// Every chapter of the 66 books: the KJV's verses, with the recipe's corrections applied
    /// (a `from` verse is replaced by its `to` verses), are exactly the `eng` table's 1…maxVerses.
    @Test func verseCountsEqualTheEngTableAfterCorrections() throws {
        let table = try JSONDecoder().decode(
            EngTable.self,
            from: Data(contentsOf: nidaFolder!.appendingPathComponent("versification-mappings/standard-mappings/eng.json"))
        )
        let recipe = try TranslationRecipe(decoding: Data(contentsOf: kjvRecipeFile))
        #expect(recipe.info.numbering.scheme == "eng")

        // book → chapter → its verse numbers.
        var verses: [String: [Int: Set<Int>]] = [:]
        for book in try USFMReader.books(inFolder: kjvFolder!) {
            for (index, texts) in book.chapters.enumerated() {
                verses[book.code, default: [:]][index + 1] = Set(texts.indices.dropFirst().filter { texts[$0] != nil })
            }
        }
        for correction in recipe.info.numbering.corrections {
            for (book, chapter, verse) in try locations(correction.from) {
                verses[book]?[chapter]?.remove(verse)
            }
            for (book, chapter, verse) in try correction.to.map(locations) ?? [] {
                verses[book, default: [:]][chapter, default: []].insert(verse)
            }
        }

        var differences: [String] = []
        for book in Book.all {
            let counts = try #require(table.maxVerses[book.code], "\(book.code)").map { Int($0)! }
            let chapters = verses[book.code] ?? [:]
            if chapters.count != counts.count { differences.append("\(book.code): \(chapters.count) chapters, table \(counts.count)") }
            for (index, count) in counts.enumerated() where chapters[index + 1] != Set(1...count) {
                let have = chapters[index + 1] ?? []
                differences.append("\(book.code) \(index + 1): \(have.count) verses up to \(have.max() ?? 0), table \(count)")
            }
        }
        #expect(differences == [])
    }

    private struct EngTable: Decodable {
        var maxVerses: [String: [String]]
    }

    /// `3JN 1:14` or `REV 12:17-18`: the tables' notation within one chapter.
    private func locations(_ text: String) throws -> [(String, Int, Int)] {
        let match = try #require(text.wholeMatch(of: #/([1-3A-Z]{3}) (\d+):(\d+)(?:-(\d+))?/#), "\(text)")
        let chapter = Int(match.2)!, first = Int(match.3)!
        let last = match.4.map { Int($0)! } ?? first
        return (first...last).map { (String(match.1), chapter, $0) }
    }
}
