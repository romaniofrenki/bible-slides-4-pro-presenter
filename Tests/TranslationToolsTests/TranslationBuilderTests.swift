import Foundation
import SlidesCore
import Testing
import TranslationTools

@Suite struct TranslationBuilderTests {
    let info = TranslationInfo(
        id: "test", name: "Тестовый перевод", shortName: "Тест.", language: "ru",
        numbering: Numbering(scheme: "rsc", corrections: [.init(from: "GEN 1:3", to: nil)])
    )

    func recipe(names: [String: String], cleaner: String = "ebible-synodal") -> TranslationRecipe {
        TranslationRecipe(
            info: info, cleaner: cleaner, names: names,
            source: .init(url: "https://example.org/test.zip", retrieved: "2026-12-07", license: "Public Domain", sha256: [:])
        )
    }

    @Test func buildsNamesCleansAndKeepsNumbering() throws {
        let folder = try TemporaryFolder()
        try folder.write("43-JHN.usfm", #"\id JHN\n\c 1\n\p\n\v 1 Альфа - бета.\n\v 2 Гамма,- дельта.\n"#.lines)
        try folder.write("02-GEN.usfm", #"\id GEN\n\c 1\n\d Заглавие  - тест.\n\v 1 Альфа.\n\v 3 Гамма -\n\c 2\n\v 1 Дельта.\n"#.lines)

        let data = try TranslationBuilder.build(
            recipe: recipe(names: ["GEN": "Бытие", "JHN": "Иоанна", "REV": "Откровение"]), usfmFolder: folder.url
        )

        #expect(data == TranslationData(info: info, books: [
            .init(code: "GEN", name: "Бытие", chapters: [
                ["Заглавие — тест.", "Альфа.", nil, "Гамма —"],
                [nil, "Дельта."],
            ]),
            .init(code: "JHN", name: "Иоанна", chapters: [[nil, "Альфа — бета.", "Гамма, — дельта."]]),
        ]))
    }

    @Test func missingNameIsAnError() throws {
        let folder = try TemporaryFolder()
        try folder.write("02-GEN.usfm", #"\id GEN\n\c 1\n\v 1 Альфа.\n"#.lines)

        #expect(throws: TranslationBuilder.BuildError.missingName("GEN")) {
            try TranslationBuilder.build(recipe: recipe(names: ["EXO": "Исход"]), usfmFolder: folder.url)
        }
    }

    @Test func unknownCleanerIsAnError() throws {
        let folder = try TemporaryFolder()
        try folder.write("02-GEN.usfm", #"\id GEN\n\c 1\n\v 1 Альфа.\n"#.lines)

        #expect(throws: TranslationBuilder.BuildError.unknownCleaner("no-such-cleaner")) {
            try TranslationBuilder.build(
                recipe: recipe(names: ["GEN": "Бытие"], cleaner: "no-such-cleaner"), usfmFolder: folder.url
            )
        }
    }

    @Test func fixThatDoesNotApplyIsAnError() throws {
        // The Synodal cleaner fixes `се- мейств` in Numbers 7:2; here the verse has no `- `.
        let folder = try TemporaryFolder()
        // Chapters 1 to 6 are there too: the reader wants every chapter, in order.
        let before = (1...6).map { "\\c \($0)\n\\v 1 Альфа.\n" }.joined()
        try folder.write("05-NUM.usfm", "\\id NUM\n" + before + #"\c 7\n\v 1 Альфа.\n\v 2 Бета гамма.\n"#.lines)
        let fix = try #require(TextCleaner.ebibleSynodal.fixes.first { $0.at.book.code == "NUM" })

        let error = #expect(throws: TextCleaner.FixError.self) {
            try TranslationBuilder.build(recipe: recipe(names: ["NUM": "Числа"]), usfmFolder: folder.url)
        }
        #expect(error?.fix == fix)
        #expect(error?.occurrences == 0)
    }

    @Test func fixWhoseVerseIsMissingIsAnError() throws {
        // The book is built, but the verse the fix belongs to isn't in it: the fix would be lost.
        let folder = try TemporaryFolder()
        try folder.write("05-NUM.usfm", #"\id NUM\n\c 1\n\v 1 Альфа.\n"#.lines)
        let fix = try #require(TextCleaner.ebibleSynodal.fixes.first { $0.at.book.code == "NUM" })

        #expect(throws: TranslationBuilder.BuildError.fixHasNoVerse(fix)) {
            try TranslationBuilder.build(recipe: recipe(names: ["NUM": "Числа"]), usfmFolder: folder.url)
        }
    }

    @Test func buildingTwiceGivesTheSameBytes() throws {
        let folder = try TemporaryFolder()
        try folder.write("02-GEN.usfm", #"\id GEN\n\c 1\n\v 1 Альфа - бета.\n"#.lines)
        try folder.write("43-JHN.usfm", #"\id JHN\n\c 1\n\v 1 Гамма.\n"#.lines)
        let recipe = recipe(names: ["GEN": "Бытие", "JHN": "Иоанна"])

        let first = try TranslationBuilder.build(recipe: recipe, usfmFolder: folder.url).encoded()
        let second = try TranslationBuilder.build(recipe: recipe, usfmFolder: folder.url).encoded()

        #expect(first == second)
    }
}

/// Translations/russyn.recipe.json in this checkout.
let synodalRecipeFile = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("Translations/russyn.recipe.json")

@Suite struct SynodalRecipeTests {
    let file = synodalRecipeFile

    @Test func describesTheSynodal() throws {
        let recipe = try TranslationRecipe(decoding: Data(contentsOf: file))

        #expect(recipe.info == TranslationInfo(
            id: "russyn", name: "Синодальный перевод", shortName: "Синод.", language: "ru",
            numbering: Numbering(scheme: "rsc", corrections: [
                .init(from: "JOS 24:34-36", to: nil),
                .init(from: "PRO 4:28-29", to: nil),
                .init(from: "PRO 13:14", to: nil),
                .init(from: "PRO 13:15-26", to: "PRO 13:14-25"),
            ])
        ))
        #expect(recipe.cleaner == "ebible-synodal")
        #expect(recipe.source.url == "https://eBible.org/Scriptures/russyn_usfm.zip")
        #expect(recipe.source.retrieved == "2026-12-07")
        #expect(recipe.source.license == "Public Domain")
        #expect(recipe.source.sha256 == [
            "russyn_usfm.zip": "9af20fe73fff9370acc8fd03cc0ffa718e1cf107d83fc401d41dcadc6c4e4a88",
        ])
    }

    @Test func namesEveryBookAsTheSlidesSayIt() throws {
        let recipe = try TranslationRecipe(decoding: Data(contentsOf: file))

        // The 66 short names in the Synodal's own book order, each with its book.
        let synodalOrder: [(String, String)] = [
            ("GEN", "Бытие"), ("EXO", "Исход"), ("LEV", "Левит"), ("NUM", "Числа"), ("DEU", "Второзаконие"),
            ("JOS", "Иисус Навин"), ("JDG", "Судьи"), ("RUT", "Руфь"), ("1SA", "1 Царств"), ("2SA", "2 Царств"),
            ("1KI", "3 Царств"), ("2KI", "4 Царств"), ("1CH", "1 Паралипоменон"), ("2CH", "2 Паралипоменон"),
            ("EZR", "Ездра"), ("NEH", "Неемия"), ("EST", "Есфирь"), ("JOB", "Иов"), ("PSA", "Псалом"),
            ("PRO", "Притчи"), ("ECC", "Екклесиаст"), ("SNG", "Песнь Песней"), ("ISA", "Исаия"),
            ("JER", "Иеремия"), ("LAM", "Плач Иеремии"), ("EZK", "Иезекииль"), ("DAN", "Даниил"),
            ("HOS", "Осия"), ("JOL", "Иоиль"), ("AMO", "Амос"), ("OBA", "Авдий"), ("JON", "Иона"),
            ("MIC", "Михей"), ("NAM", "Наум"), ("HAB", "Аввакум"), ("ZEP", "Софония"), ("HAG", "Аггей"),
            ("ZEC", "Захария"), ("MAL", "Малахия"),
            ("MAT", "Матфея"), ("MRK", "Марка"), ("LUK", "Луки"), ("JHN", "Иоанна"), ("ACT", "Деяния"),
            ("JAS", "Иакова"), ("1PE", "1 Петра"), ("2PE", "2 Петра"), ("1JN", "1 Иоанна"), ("2JN", "2 Иоанна"),
            ("3JN", "3 Иоанна"), ("JUD", "Иуды"), ("ROM", "Римлянам"), ("1CO", "1 Коринфянам"),
            ("2CO", "2 Коринфянам"), ("GAL", "Галатам"), ("EPH", "Ефесянам"), ("PHP", "Филиппийцам"),
            ("COL", "Колоссянам"), ("1TH", "1 Фессалоникийцам"), ("2TH", "2 Фессалоникийцам"),
            ("1TI", "1 Тимофею"), ("2TI", "2 Тимофею"), ("TIT", "Титу"), ("PHM", "Филимону"),
            ("HEB", "Евреям"), ("REV", "Откровение"),
        ]
        #expect(synodalOrder.count == 66)
        #expect(Set(recipe.names.keys) == Set(Book.all.map(\.code)))
        #expect(recipe.names == Dictionary(uniqueKeysWithValues: synodalOrder))
    }
}

extension String {
    /// A one-line raw sample with written `\n`s, turned into lines.
    var lines: String { replacingOccurrences(of: #"\n"#, with: "\n") }
}

/// Translations/kjv.recipe.json in this checkout.
let kjvRecipeFile = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("Translations/kjv.recipe.json")

@Suite struct KJVRecipeTests {
    let file = kjvRecipeFile

    @Test func describesTheKJV() throws {
        let recipe = try TranslationRecipe(decoding: Data(contentsOf: file))

        #expect(recipe.info == TranslationInfo(
            id: "kjv", name: "King James Version", shortName: "KJV", language: "en",
            numbering: Numbering(scheme: "eng", corrections: [
                .init(from: "3JN 1:14", to: "3JN 1:14-15"),
                .init(from: "REV 13:1", to: "REV 12:18,REV 13:1"),
            ])
        ))
        #expect(recipe.cleaner == "ebible-kjv")
        #expect(recipe.source.url == "https://eBible.org/Scriptures/eng-kjv2006_usfm.zip")
        #expect(recipe.source.retrieved == "2026-12-07")
        #expect(recipe.source.license == "Public Domain")
        #expect(recipe.source.sha256 == [
            "eng-kjv2006_usfm.zip": "b6faa67117ccaba49df9e7df224a553f11758ae7c5d58f0f7979e2b73ac4480b",
        ])
    }

    @Test func namesEveryBookAsEnglishBiblesPrintItInReferences() throws {
        let recipe = try TranslationRecipe(decoding: Data(contentsOf: file))

        let names = [
            "Genesis", "Exodus", "Leviticus", "Numbers", "Deuteronomy", "Joshua", "Judges", "Ruth",
            "1 Samuel", "2 Samuel", "1 Kings", "2 Kings", "1 Chronicles", "2 Chronicles", "Ezra",
            "Nehemiah", "Esther", "Job", "Psalm", "Proverbs", "Ecclesiastes", "Song of Solomon",
            "Isaiah", "Jeremiah", "Lamentations", "Ezekiel", "Daniel", "Hosea", "Joel", "Amos",
            "Obadiah", "Jonah", "Micah", "Nahum", "Habakkuk", "Zephaniah", "Haggai", "Zechariah",
            "Malachi", "Matthew", "Mark", "Luke", "John", "Acts", "Romans", "1 Corinthians",
            "2 Corinthians", "Galatians", "Ephesians", "Philippians", "Colossians", "1 Thessalonians",
            "2 Thessalonians", "1 Timothy", "2 Timothy", "Titus", "Philemon", "Hebrews", "James",
            "1 Peter", "2 Peter", "1 John", "2 John", "3 John", "Jude", "Revelation",
        ]
        #expect(names.count == 66)
        #expect(recipe.names == Dictionary(uniqueKeysWithValues: zip(Book.all.map(\.code), names)))
    }

    /// Review focus 2 through the whole build: a note between two spaces leaves one space, and
    /// the paragraph mark goes with the space after it.
    @Test func buildsWithTheKJVCleaner() throws {
        let folder = try TemporaryFolder()
        try folder.write("73-JHN.usfm", #"""
            \id JHN
            \c 1
            \p
            \v 1 \wj ¶ \+w Alpha|strong="G1"\+w* \f + \fr 1.1 \ft a note\f* \+add  beta\+add*.\wj*   
            """#)
        var recipe = try TranslationRecipe(decoding: Data(contentsOf: file))
        recipe.names = ["JHN": "John"]

        let data = try TranslationBuilder.build(recipe: recipe, usfmFolder: folder.url)

        #expect(data.text(at: VerseLocation(book: Book(code: "JHN")!, chapter: 1, verse: 1)) == "Alpha beta.")
    }
}
