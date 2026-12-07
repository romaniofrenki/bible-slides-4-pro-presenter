import Testing
@testable import SlidesCore

private func book(_ code: String) -> Book { Book(code: code)! }

/// The bundled tables hold verse locations only, no Bible text.
struct NumberingTableTests {
    private let schemes = ["rsc", "eng"]

    @Test func bothTablesLoad() throws {
        for scheme in schemes {
            let table = try #require(NumberingTable.bundled(scheme))
            #expect(table.scheme == scheme)
            #expect(!table.pairs.isEmpty)
        }
        #expect(NumberingTable.bundled("xyz") == nil)
    }

    @Test func theNotationReadsAVerseOrARangeWithinOneChapter() {
        #expect(VerseRange("PSA 22:0-6") == VerseRange(book: book("PSA"), chapter: 22, verses: 0...6))
        #expect(VerseRange("3JN 1:15") == VerseRange(book: book("3JN"), chapter: 1, verses: 15...15))
        #expect(VerseRange("REV 12:18-13:1") == nil)
        #expect(VerseRange("XYZ 1:1") == nil)
        #expect(VerseRange("PSA 3:5-2") == nil)
        #expect(VerseRange("PSA 3") == nil)
        #expect(VerseRange("PSA 3:5,PSA 3:6") == nil)
        #expect(VerseRange.list("REV 12:18,REV 13:1") == [
            VerseRange(book: book("REV"), chapter: 12, verses: 18...18),
            VerseRange(book: book("REV"), chapter: 13, verses: 1...1),
        ])
        #expect(VerseRange.list("REV 12:18,") == nil)
        #expect(VerseRange("PSA 22:0-6")?.locations.count == 7)
    }

    @Test func everyPairIsReadableAndStaysInItsBook() throws {
        for scheme in schemes {
            let table = try #require(NumberingTable.bundled(scheme))
            for pair in table.pairs {
                let from = try #require(VerseRange(pair.from), "\(scheme): \(pair.from)")
                for target in pair.to {
                    let to = try #require(VerseRange(target), "\(scheme): \(target)")
                    // The builder relies on it: a passage is one book.
                    #expect(to.book == from.book, "\(scheme): \(pair.from) → \(target)")
                }
            }
        }
    }

    @Test func rangesOfDifferentLengthsAreTheListedOnes() throws {
        var unequal: [String] = []
        for scheme in schemes {
            let table = try #require(NumberingTable.bundled(scheme))
            for pair in table.pairs where pair.to.count == 1 {
                let from = try #require(VerseRange(pair.from))
                let to = try #require(VerseRange(pair.to[0]))
                if from.verses.count != to.verses.count { unequal.append("\(scheme) \(pair.from)") }
            }
        }
        // Two published (the Psalm titles of 90 and 142), the rest our corrections (see the notice).
        #expect(unequal == [
            "rsc LEV 14:55", "rsc PSA 89:0-1", "rsc PSA 141:0", "rsc ISA 3:19", "rsc ACT 19:40", "rsc 2CO 11:32",
            "rsc 2CO 13:12", "eng PSA 51:0", "eng PSA 52:0", "eng PSA 54:0", "eng PSA 60:0",
        ])
    }

    @Test func pairsAreInCanonOrder() throws {
        for scheme in schemes {
            let table = try #require(NumberingTable.bundled(scheme))
            let starts = table.pairs.compactMap { VerseRange($0.from)?.locations.first }
            #expect(starts.count == table.pairs.count)
            #expect(starts == starts.sorted(), "\(scheme)")
        }
    }

    @Test func theSynodalsPsalm22PairIsThere() throws {
        let table = try #require(NumberingTable.bundled("rsc"))
        #expect(table.pairs.contains(NumberingTable.Pair(from: "PSA 22:0-6", to: ["PSA 23:0-6"])))
    }
}
