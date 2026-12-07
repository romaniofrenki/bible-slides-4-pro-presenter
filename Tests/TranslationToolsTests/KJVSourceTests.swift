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
