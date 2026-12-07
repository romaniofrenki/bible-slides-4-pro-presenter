import Testing
import SlidesCore

private func at(_ code: String, _ chapter: Int, _ verse: Int) -> VerseLocation {
    VerseLocation(book: Book(code: code)!, chapter: chapter, verse: verse)
}

private func numbering(_ scheme: String, _ corrections: [Numbering.Correction] = []) -> Numbering {
    Numbering(scheme: scheme, corrections: corrections)
}

private func table(_ scheme: String, _ pairs: [(String, [String])]) -> NumberingTable {
    NumberingTable(scheme: scheme, pairs: pairs.map { NumberingTable.Pair(from: $0.0, to: $0.1) })
}

/// The rules, with made-up schemes and tables. Scheme `c` has an empty table: it numbers like
/// the common numbering.
private let common = table("c", [])

private func mapper(_ from: Numbering, _ to: Numbering, _ tables: [NumberingTable]) throws -> VerseMapper {
    try VerseMapper(from: from, to: to, tables: tables)
}

struct VerseMapperTests {
    @Test func equalNumberingsMapEveryVerseToItselfWithoutATable() throws {
        let same = numbering("x", [.init(from: "PRO 4:28", to: nil)])
        let mapper = try VerseMapper(from: same, to: same, tables: [])
        #expect(mapper.map(at("PRO", 4, 28)) == [at("PRO", 4, 28)])
        #expect(mapper.map(at("PSA", 22, 0)) == [at("PSA", 22, 0)])
    }

    @Test func aSchemeWithoutATableIsATypedError() {
        #expect(throws: NumberingError.noTable(scheme: "b")) {
            try VerseMapper(from: numbering("c"), to: numbering("b"), tables: [common])
        }
        #expect(throws: NumberingError.noTable(scheme: "b")) {
            try VerseMapper(from: numbering("b"), to: numbering("c"), tables: [common])
        }
    }

    @Test func outAndBackForListedAndUnlistedVerses() throws {
        let a = table("a", [("PSA 22:0-6", ["PSA 23:0-6"])])
        let out = try mapper(numbering("a"), numbering("c"), [a, common])
        let back = try mapper(numbering("c"), numbering("a"), [a, common])
        // A listed verse goes to the verse it is listed for, and back.
        #expect(out.map(at("PSA", 22, 0)) == [at("PSA", 23, 0)])
        #expect(out.map(at("PSA", 22, 6)) == [at("PSA", 23, 6)])
        #expect(back.map(at("PSA", 23, 1)) == [at("PSA", 22, 1), at("PSA", 23, 1)])
        // Any other verse keeps its number, also in a book the table doesn't mention.
        #expect(out.map(at("JHN", 3, 16)) == [at("JHN", 3, 16)])
        #expect(back.map(at("JHN", 3, 16)) == [at("JHN", 3, 16)])
        #expect(out.map(at("PSA", 23, 1)) == [at("PSA", 23, 1)])
        // A number that is a listed verse of the scheme stands for something else: not kept.
        #expect(back.map(at("PSA", 22, 1)) == [])
    }

    @Test func overlappingEntriesAccumulate() throws {
        let a = table("a", [("PSA 9:22", ["PSA 10:0"]), ("PSA 9:22-39", ["PSA 10:1-18"])])
        let out = try mapper(numbering("a"), numbering("c"), [a, common])
        let back = try mapper(numbering("c"), numbering("a"), [a, common])
        #expect(out.map(at("PSA", 9, 22)) == [at("PSA", 10, 0), at("PSA", 10, 1)])
        #expect(out.map(at("PSA", 9, 23)) == [at("PSA", 10, 2)])
        #expect(back.map(at("PSA", 10, 0)) == [at("PSA", 9, 22), at("PSA", 10, 0)])
        #expect(back.map(at("PSA", 10, 1)) == [at("PSA", 9, 22), at("PSA", 10, 1)])
        #expect(back.map(at("PSA", 10, 18)) == [at("PSA", 9, 39), at("PSA", 10, 18)])
    }

    @Test func rangesOfDifferentLengthsPairAllWithAll() throws {
        let a = table("a", [("PSA 89:0-1", ["PSA 90:0"]), ("PSA 141:0", ["PSA 142:0-1"])])
        let out = try mapper(numbering("a"), numbering("c"), [a, common])
        let back = try mapper(numbering("c"), numbering("a"), [a, common])
        #expect(out.map(at("PSA", 89, 0)) == [at("PSA", 90, 0)])
        #expect(out.map(at("PSA", 89, 1)) == [at("PSA", 90, 0)])
        #expect(back.map(at("PSA", 90, 0)) == [at("PSA", 89, 0), at("PSA", 89, 1), at("PSA", 90, 0)])
        #expect(out.map(at("PSA", 141, 0)) == [at("PSA", 142, 0), at("PSA", 142, 1)])
        #expect(back.map(at("PSA", 142, 1)) == [at("PSA", 141, 0), at("PSA", 142, 1)])
    }

    @Test func severalTargetsAlsoInAnotherChapter() throws {
        let a = table("a", [("1SA 20:42", ["1SA 20:42", "1SA 21:1"])])
        let out = try mapper(numbering("a"), numbering("c"), [a, common])
        let back = try mapper(numbering("c"), numbering("a"), [a, common])
        #expect(out.map(at("1SA", 20, 42)) == [at("1SA", 20, 42), at("1SA", 21, 1)])
        #expect(back.map(at("1SA", 21, 1)) == [at("1SA", 20, 42), at("1SA", 21, 1)])
        #expect(back.map(at("1SA", 20, 42)) == [at("1SA", 20, 42)])
    }

    @Test func aCorrectionWithoutACounterpartGivesNoneAndNothingComesBack() throws {
        let edition = numbering("c", [.init(from: "PRO 13:14", to: nil), .init(from: "PRO 13:15-26", to: "PRO 13:14-25")])
        let out = try mapper(edition, numbering("c"), [])
        let back = try mapper(numbering("c"), edition, [])
        #expect(out.map(at("PRO", 13, 14)) == [])
        #expect(out.map(at("PRO", 13, 15)) == [at("PRO", 13, 14)])
        #expect(back.map(at("PRO", 13, 14)) == [at("PRO", 13, 15)])
        #expect(back.map(at("PRO", 13, 26)) == [])
        #expect(out.map(at("PRO", 13, 1)) == [at("PRO", 13, 1)])
    }

    @Test func correctionsApplyOnBothEnds() throws {
        // A's corrections first going out, the table steps between, B's corrections last coming in.
        let a = table("a", [("REV 13:1", ["REV 13:1"]), ("JOS 24:30-33", ["JOS 24:29-32"])])
        let editionA = numbering("a", [.init(from: "JOS 24:34-36", to: nil), .init(from: "JOS 24:37", to: "JOS 24:33")])
        let editionB = numbering("c", [.init(from: "REV 13:1", to: "REV 12:18,REV 13:1")])
        let there = try mapper(editionA, editionB, [a, common])
        let home = try mapper(editionB, editionA, [a, common])
        #expect(there.map(at("REV", 12, 18)) == [at("REV", 12, 18), at("REV", 13, 1)])
        #expect(there.map(at("REV", 13, 1)) == [at("REV", 13, 1)])
        #expect(home.map(at("REV", 13, 1)) == [at("REV", 12, 18), at("REV", 13, 1)])
        #expect(there.map(at("JOS", 24, 34)) == [])
        // Edition A's 24:37 is the scheme's 24:33, which the table pairs with the common 24:32.
        // Coming back, the scheme's 24:33 is edition A's 24:37 and keeps its own number too, as
        // edition A lists no 24:33.
        #expect(there.map(at("JOS", 24, 37)) == [at("JOS", 24, 32)])
        #expect(home.map(at("JOS", 24, 32)) == [at("JOS", 24, 33), at("JOS", 24, 37)])
    }

    @Test func anEntryThatCantBeReadIsATypedError() {
        #expect(throws: NumberingError.badEntry("REV 12:18-13:1")) {
            try mapper(numbering("a"), numbering("c"), [table("a", [("REV 12:18-13:1", ["REV 12:18"])]), common])
        }
        #expect(throws: NumberingError.badEntry("PSA 1:1,XYZ 1:1")) {
            try mapper(numbering("c", [.init(from: "PSA 1:1", to: "PSA 1:1,XYZ 1:1")]), numbering("c"), [])
        }
        #expect(throws: NumberingError.badEntry("PSA 1")) {
            try mapper(numbering("c"), numbering("c", [.init(from: "PSA 1", to: nil)]), [])
        }
    }

    @Test func resultsAreSortedAndEachOnce() throws {
        let a = table("a", [("PSA 5:1", ["PSA 5:3", "PSA 5:2", "PSA 5:3"])])
        let out = try mapper(numbering("a"), numbering("c"), [a, common])
        #expect(out.map(at("PSA", 5, 1)) == [at("PSA", 5, 2), at("PSA", 5, 3)])
    }
}
