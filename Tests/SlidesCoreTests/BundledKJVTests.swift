import Foundation
import Testing
import SlidesCore

private func book(_ code: String) -> Book { Book(code: code)! }
private func at(_ code: String, _ chapter: Int, _ verse: Int) -> VerseLocation {
    VerseLocation(book: book(code), chapter: chapter, verse: verse)
}

/// Loaded once for the whole suite: the file is a few megabytes.
private let kjv = Result { try BundledTranslations.load("kjv") }

/// The bundled eBible KJV (public domain). The expected verse texts below were typed from
/// eBible's USFM files with the markup removed by hand (the word markers and their dictionary
/// numbers, the footnotes, `¶`), never taken from the built file.
struct BundledKJVTests {
    @Test func loads() throws {
        let clock = ContinuousClock()
        let elapsed = try clock.measure { _ = try BundledTranslations.load("kjv") }
        print("E05-T01: BundledTranslations.load(\"kjv\") took \(elapsed)")

        let source = try kjv.get()
        #expect(BundledTranslations.ids.contains("kjv"))
        #expect(source.translation == TranslationInfo(
            id: "kjv", name: "King James Version", shortName: "KJV", language: "en",
            numbering: Numbering(scheme: "eng", corrections: [
                .init(from: "3JN 1:14", to: "3JN 1:14-15"),
                .init(from: "REV 13:1", to: "REV 12:18,REV 13:1"),
            ])
        ))
        #expect(source.books.map(\.code) == Book.all.map(\.code))
    }

    @Test func bookNames() throws {
        let source = try kjv.get()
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
        #expect(Book.all.map { source.bookName($0) } == names)
    }

    @Test func verseCounts() throws {
        let source = try kjv.get()
        let genesis = source.verseCounts(in: book("GEN"))
        #expect(genesis.count == 50)
        #expect(genesis.first == 31)
        let psalms = source.verseCounts(in: book("PSA"))
        #expect(psalms.count == 150)
        #expect(psalms[23 - 1] == 6)
        #expect(psalms[119 - 1] == 176)
        // One verse fewer than the `eng` table: the recipe's corrections.
        #expect(source.verseCounts(in: book("3JN")) == [14])
        #expect(source.verseCounts(in: book("REV"))[12 - 1] == 17)
    }

    @Test(arguments: [
        (at("JHN", 3, 16), "For God so loved the world, that he gave his only begotten Son, that whosoever believeth in him should not perish, but have everlasting life."),
        (at("JHN", 3, 17), "For God sent not his Son into the world to condemn the world; but that the world through him might be saved."),

        (at("PRO", 9, 1), "Wisdom hath builded her house, she hath hewn out her seven pillars:"),
        (at("PRO", 9, 2), "She hath killed her beasts; she hath mingled her wine; she hath also furnished her table."),
        (at("PRO", 9, 3), "She hath sent forth her maidens: she crieth upon the highest places of the city,"),
        (at("PRO", 9, 4), "Whoso is simple, let him turn in hither: as for him that wanteth understanding, she saith to him,"),
        (at("PRO", 9, 5), "Come, eat of my bread, and drink of the wine which I have mingled."),
        (at("PRO", 9, 6), "Forsake the foolish, and live; and go in the way of understanding."),

        (at("PSA", 23, 1), "The LORD is my shepherd; I shall not want."),
        (at("PSA", 23, 2), "He maketh me to lie down in green pastures: he leadeth me beside the still waters."),
        (at("PSA", 23, 3), "He restoreth my soul: he leadeth me in the paths of righteousness for his name’s sake."),
        (at("PSA", 23, 4), "Yea, though I walk through the valley of the shadow of death, I will fear no evil: for thou art with me; thy rod and thy staff they comfort me."),
        (at("PSA", 23, 5), "Thou preparest a table before me in the presence of mine enemies: thou anointest my head with oil; my cup runneth over."),
        (at("PSA", 23, 6), "Surely goodness and mercy shall follow me all the days of my life: and I will dwell in the house of the LORD for ever."),

        (at("PSA", 51, 0), "To the chief Musician, A Psalm of David, when Nathan the prophet came unto him, after he had gone in to Bath-sheba."),
        (at("PSA", 51, 1), "Have mercy upon me, O God, according to thy lovingkindness: according unto the multitude of thy tender mercies blot out my transgressions."),
        (at("PSA", 51, 2), "Wash me throughly from mine iniquity, and cleanse me from my sin."),

        (at("ECC", 3, 1), "To every thing there is a season, and a time to every purpose under the heaven:"),
        (at("ECC", 3, 2), "A time to be born, and a time to die; a time to plant, and a time to pluck up that which is planted;"),
        (at("ECC", 3, 3), "A time to kill, and a time to heal; a time to break down, and a time to build up;"),
        (at("ECC", 3, 4), "A time to weep, and a time to laugh; a time to mourn, and a time to dance;"),
        (at("ECC", 3, 5), "A time to cast away stones, and a time to gather stones together; a time to embrace, and a time to refrain from embracing;"),
        (at("ECC", 3, 6), "A time to get, and a time to lose; a time to keep, and a time to cast away;"),
        (at("ECC", 3, 7), "A time to rend, and a time to sew; a time to keep silence, and a time to speak;"),
        (at("ECC", 3, 8), "A time to love, and a time to hate; a time of war, and a time of peace."),
    ])
    func testVerses(location: VerseLocation, expected: String) throws {
        #expect(try kjv.get().text(at: location) == expected)
    }

    @Test func psalm23TitleIsVerseZero() throws {
        let source = try kjv.get()
        #expect(source.text(at: at("PSA", 23, 0)) == "A Psalm of David.")
        #expect(source.text(at: at("PSA", 119, 0)) == nil, "Psalm 119's letters are headings, not a title")
    }

    /// Every verse and title of every book, with where it is.
    private func everyText() throws -> [(String, String)] {
        try kjv.get().books.flatMap { book in
            book.chapters.enumerated().flatMap { chapter, verses in
                verses.enumerated().compactMap { verse, text in
                    text.map { ("\(book.code) \(chapter + 1):\(verse)", $0) }
                }
            }
        }
    }

    @Test func noParagraphMarkAnywhere() throws {
        #expect(try everyText().filter { $0.1.contains("¶") }.map(\.0) == [])
    }

    @Test func noMarkerDebrisAnywhere() throws {
        let debris = #/\\|\||strong=|\p{L}\*/#
        let found = try everyText().filter { $0.1.firstMatch(of: debris) != nil }.map(\.0)
        #expect(found == [])
        #expect(try everyText().filter { $0.1.contains("  ") || $0.1.hasPrefix(" ") || $0.1.hasSuffix(" ") }.map(\.0) == [])
    }
}
