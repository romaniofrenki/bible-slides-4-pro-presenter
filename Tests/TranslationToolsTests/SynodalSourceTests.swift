import BibleSources
import Foundation
import SlidesCore
import TestSupport
import Testing
import TranslationTools

/// The vetted eBible `russyn` USFM files (gitignored, never committed). E03-T03: these tests run
/// only where that folder exists, and are skipped elsewhere.
private let synodalFolder = LocalFiles.url(env: "EBIBLE_RUSSYN_USFM", default: "local/quarantine/ebible-russyn/usfm")

@Suite(.enabled(if: synodalFolder != nil, "E03-T03: the eBible russyn USFM folder is not on this machine"))
struct SynodalSourceTests {
    let folder = synodalFolder!

    @Test func readerKeepsEveryWordOfEverySourceFile() throws {
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "usfm" }
        let books = try USFMReader.books(inFolder: folder)
        #expect(files.count == 66)
        #expect(books.map(\.code) == Book.all.map(\.code))

        var total = 0
        for file in files {
            let source = try sourceWords(String(contentsOf: file, encoding: .utf8))
            let book = try #require(books.first { $0.code == source.code })
            let read = book.chapters.joined().compactMap { $0 }.flatMap(words)
            #expect(read == source.words, "\(file.lastPathComponent): the reader's words differ from the file's")
            total += source.words.count
        }
        print("E03-T03 source: \(files.count) files, \(total) words compared")
    }

    @Test func cleaningChangesOnlyPunctuation() throws {
        let books = try USFMReader.books(inFolder: folder)
        var cleaned: [VerseLocation: String] = [:]
        var changedWords: Set<VerseLocation> = []
        for usfm in books {
            let book = try #require(Book(code: usfm.code))
            for (chapterIndex, verses) in usfm.chapters.enumerated() {
                for (verse, raw) in verses.enumerated() {
                    guard let raw else { continue }
                    let location = VerseLocation(book: book, chapter: chapterIndex + 1, verse: verse)
                    let text = try TextCleaner.ebibleSynodal.clean(raw, at: location)
                    cleaned[location] = text
                    if words(text) != words(raw) { changedWords.insert(location) }
                    #expect(!text.contains(" - ") && !text.contains(",-") && !text.contains(";-"), "\(location)")
                    #expect(!text.hasSuffix(" -"), "\(location)")
                }
            }
        }

        // The fixes, each where it belongs. The dashes change no word; the others change one each.
        let lookAlikes: [(VerseLocation, String)] = [
            (at("JDG", 6, 22), "лицом к лицу"), (at("JDG", 11, 11), "пред лицом Господа"),
            (at("JDG", 13, 20), "пали лицом на землю"), (at("PRO", 17, 24), "пред лицом у разумного"),
            (at("LAM", 2, 19), "пред лицом Господа"), (at("LAM", 3, 35), "пред лицом Всевышнего"),
            (at("EZK", 1, 12), "пред лицом его"), (at("EZK", 2, 4), "с огрубелым лицом"),
            (at("EZK", 3, 9), "перед лицом их"), (at("ZEP", 1, 7), "пред лицом Господа"),
            (at("MAL", 3, 14), "пред лицом Господа"), (at("MAL", 3, 16), "пред лицом Его"),
            (at("ACT", 7, 33), "ты стоишь,"), (at("ACT", 8, 2), "Стефана же"),
            (at("1CO", 4, 21), "с жезлом"), (at("1CO", 6, 19), "Духа, которого"),
            (at("1CO", 11, 29), "пьет В осуждение"), (at("2CO", 3, 10), "преимущественной славы"),
            (at("2CO", 9, 9), "пребывает во век"), (at("COL", 2, 16), "или субботу"),
            (at("COL", 2, 17), "Это есть тень"), (at("COL", 3, 13), "друг ко другу"),
            (at("1JN", 2, 16), "Ибо все, что"), (at("1JN", 2, 18), "мы и познаем из"),
            (at("1JN", 3, 19), "по чему узнаем, что"),
        ]
        #expect(changedWords == Set([at("NUM", 7, 2), at("JOS", 5, 6), at("PRO", 10, 31)] + lookAlikes.map(\.0)))
        for (location, words) in lookAlikes {
            #expect(try #require(cleaned[location]).contains(words), "\(location)")
        }
        #expect(try #require(cleaned[at("NUM", 7, 2)]).contains("главы семейств их"))
        #expect(try #require(cleaned[at("JOS", 5, 6)]).contains("не перемёр весь"))
        #expect(try #require(cleaned[at("EZR", 5, 6)]).contains("своими — Афарсахеями"))
        #expect(try #require(cleaned[at("PRO", 10, 31)]).contains("отсечётся."))
        #expect(try #require(cleaned[at("1TH", 4, 6)]).contains("Господь — мститель"))
        print("E03-T03 source: \(cleaned.count) verses cleaned (titles included), \(changedWords.count) with changed words")
    }

    @Test func buildsTheWholeSynodalWithItsRecipe() throws {
        let recipe = try TranslationRecipe(decoding: Data(contentsOf: synodalRecipeFile))

        let data = try TranslationBuilder.build(recipe: recipe, usfmFolder: folder)

        let chapters = data.books.flatMap(\.chapters)
        #expect(data.info == recipe.info)
        #expect(data.books.map(\.code) == Book.all.map(\.code))
        #expect(data.books.allSatisfy { $0.name == recipe.names[$0.code] })
        #expect(chapters.count == 1189)
        #expect(chapters.map { $0.dropFirst().compactMap { $0 }.count }.reduce(0, +) == 31169)
        #expect(chapters.compactMap(\.first).compactMap { $0 }.count == 80)
        #expect(chapters.allSatisfy { !$0.dropFirst().contains(nil) }, "no gaps in this source")
        #expect(data.text(at: at("PSA", 72, 0)) == "Псалом Асафа.")
        #expect(data.text(at: at("PSA", 10, 0)) == "Начальнику хора. Псалом Давида.")
    }

    /// The book's code and its words in order, found without the reader: the header lines
    /// dropped, the numbers of `\c` and `\v` removed, then every marker.
    private func sourceWords(_ text: String) throws -> (code: String, words: [String]) {
        let lines = text.split(separator: "\n").map { $0.drop { $0 == "\u{FEFF}" } }
        let code = try #require(lines.first?.split(separator: " ").dropFirst().first)
        let header = #/^\\(id|h|toc\d|mt\d)\b/#
        let numbered = #/\\[cv]\s+\d+/#
        let marker = #/\\\+?[a-z0-9]*\*?/#
        let body = lines.filter { $0.firstMatch(of: header) == nil }
            .map { $0.replacing(numbered, with: " ").replacing(marker, with: " ") }
        return (String(code), body.flatMap { words(String($0)) })
    }

    private func at(_ code: String, _ chapter: Int, _ verse: Int) -> VerseLocation {
        VerseLocation(book: Book(code: code)!, chapter: chapter, verse: verse)
    }
}

/// The maximal runs of Unicode letters and digits, in order.
func words(_ text: String) -> [String] {
    text.split { !($0.isLetter || $0.isNumber) }.map(String.init)
}
