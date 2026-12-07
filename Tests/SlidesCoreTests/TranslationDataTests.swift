import Foundation
import Testing
@testable import SlidesCore

private func book(_ code: String) -> Book { Book(code: code)! }
private func at(_ code: String, _ chapter: Int, _ verse: Int) -> VerseLocation {
    VerseLocation(book: book(code), chapter: chapter, verse: verse)
}

/// A made-up two-book translation: short invented phrases, not Bible text.
private let sample = TranslationData(
    info: TranslationInfo(
        id: "test",
        name: "Тестовый перевод",
        shortName: "Тест",
        language: "ru",
        numbering: Numbering(
            scheme: "rsc",
            corrections: [
                .init(from: "PSA 2:4-5", to: "PSA 2:3-4"),
                .init(from: "PSA 2:6", to: nil),
            ]
        )
    ),
    books: [
        .init(code: "PSA", name: "Псалом", chapters: [
            [nil, "Первый стих.", "Второй стих."],
            ["Песнь о мосте.", "Слово одно.", nil, "Слово три."],
        ]),
        .init(code: "JHN", name: "Иоанна", chapters: [
            [nil, "Вначале было слово.", "Оно было с ним.", "Всё через него."],
        ]),
    ]
)

struct TranslationDataTests {
    @Test func answersNamesCountsAndText() {
        let source: any VerseSource = sample
        #expect(source.translation.id == "test")
        #expect(source.bookName(book("PSA")) == "Псалом")
        #expect(source.bookName(book("JHN")) == "Иоанна")
        #expect(source.verseCounts(in: book("PSA")) == [2, 3])
        #expect(source.verseCounts(in: book("JHN")) == [3])
        #expect(source.text(at: at("JHN", 1, 1)) == "Вначале было слово.")
        #expect(source.text(at: at("JHN", 1, 3)) == "Всё через него.")
        #expect(source.text(at: at("PSA", 2, 3)) == "Слово три.")
    }

    @Test func titleIsVerseZero() {
        #expect(sample.text(at: at("PSA", 2, 0)) == "Песнь о мосте.")
        #expect(sample.text(at: at("PSA", 2, 1)) == "Слово одно.")
        // A chapter without a title has nothing at verse 0.
        #expect(sample.text(at: at("PSA", 1, 0)) == nil)
    }

    @Test func gapIsNil() {
        #expect(sample.text(at: at("PSA", 2, 2)) == nil)
        // The gap doesn't shorten the chapter: its last verse is still 3.
        #expect(sample.verseCounts(in: book("PSA"))[1] == 3)
    }

    /// Review focus 5: nothing asked of the source crashes it.
    @Test func missingBookChapterVerseGiveNilOrEmpty() {
        #expect(sample.bookName(book("GEN")) == nil)
        #expect(sample.verseCounts(in: book("GEN")) == [])
        #expect(sample.text(at: at("GEN", 1, 1)) == nil)
        #expect(sample.text(at: at("JHN", 0, 1)) == nil)
        #expect(sample.text(at: at("JHN", 2, 1)) == nil)
        #expect(sample.text(at: at("JHN", -1, 1)) == nil)
        #expect(sample.text(at: at("JHN", 1, 999)) == nil)
        #expect(sample.text(at: at("JHN", 1, 4)) == nil)
        #expect(sample.text(at: at("JHN", 1, -1)) == nil)
    }

    @Test func encodingIsDeterministicAndRoundTrips() throws {
        let first = try sample.encoded()
        let second = try sample.encoded()
        #expect(first == second)
        #expect(try TranslationData(decoding: first) == sample)

        let text = try #require(String(data: first, encoding: .utf8))
        #expect(text.hasSuffix("}\n"))
        #expect(!text.hasSuffix("\n\n"))
        // Non-ASCII and slashes are written as they are, so the file reads and diffs as text.
        #expect(text.contains("Вначале было слово."))
        #expect(!text.contains("\\u"))
        #expect(!text.contains("\\/"))
        // Keys are sorted, and a correction with no counterpart says so explicitly.
        #expect(text.contains("\"to\" : null"))
        let books = try #require(text.range(of: "\"books\""))
        let info = try #require(text.range(of: "\"info\""))
        #expect(books.lowerBound < info.lowerBound)
        // A gap is a null in the chapter's list.
        #expect(text.contains("null"))
    }
}

struct BundledTranslationsTests {
    @Test func listsTheSynodalAndTheKJV() {
        #expect(BundledTranslations.ids == ["russyn", "kjv"])
    }

    /// The names are known without loading a text, for the app's pickers: each is the file's own.
    @Test func eachNameIsItsFilesOwn() throws {
        #expect(Set(BundledTranslations.names.keys) == Set(BundledTranslations.ids))
        for id in BundledTranslations.ids {
            #expect(BundledTranslations.names[id] == (try BundledTranslations.load(id).translation.name), "\(id)")
        }
    }

    @Test func unknownIdThrows() {
        #expect(throws: BundledTranslations.LoadError.unknownID("kjv-nope")) {
            try BundledTranslations.load("kjv-nope")
        }
    }
}
