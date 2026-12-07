import Testing
import SlidesCore

/// Loaded once for the whole suite: the file is a few megabytes.
private let synodal = Result { try BundledTranslations.load("russyn") }

private func references(_ list: String) -> [Reference] {
    ReferenceParser().parse(list).compactMap {
        if case .reference(let reference) = $0.outcome { reference } else { nil }
    }
}

/// From the pasted list to passages, on the bundled Synodal. Asserts counts and reference texts
/// only, never verse text.
struct ListToPassagesTests {
    @Test func aSampleListBecomesPassagesFromTheBundledSynodal() throws {
        let source = try synodal.get()
        // `Чис`: the name table has `Чис`, `Чисел` and `Числа`, not `Числ`.
        let list = "Ин 3:16-17\nПритчи 9:1-6; Пс 22:1-6\nЕккл 3:1-8\nЧис 7:12-14\nРим 14:24-26"
        let refs = references(list)
        #expect(refs.count == 6)

        let passages = try refs.map { reference throws(PassageError) in
            try PassageBuilder.passage(for: reference, typedIn: source, from: [source])
        }
        #expect(passages.map(\.units.count) == [2, 6, 6, 8, 3, 3])
        #expect(passages.map { $0.referenceText(translation: 0) } == [
            "Иоанна 3:16-17", "Притчи 9:1-6", "Псалом 22:1-6",
            "Екклесиаст 3:1-8", "Числа 7:12-14", "Римлянам 14:24-26",
        ])
        #expect(passages.allSatisfy { $0.units.allSatisfy { $0.verses[0].count == 1 && !$0.verses[0][0].text.isEmpty } })
    }

    @Test func aBadChapterIsATypedError() throws {
        let source = try synodal.get()
        let proverbs = try #require(references("Притчи 32:1").first)
        #expect(throws: PassageError.noSuchChapter(book: "Притчи", chapter: 32)) {
            try PassageBuilder.passage(for: proverbs, typedIn: source, from: [source])
        }
    }
}
