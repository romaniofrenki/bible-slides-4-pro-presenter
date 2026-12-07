import Testing
import SlidesCore

/// Loaded once for the whole suite: the files are a few megabytes each.
private let synodal = Result { try BundledTranslations.load("russyn") }
private let kjv = Result { try BundledTranslations.load("kjv") }

/// Every verse of each bundled translation, mapped to the other (mapped verses the other lacks
/// dropped). Every verse with no counterpart, and every verse that two or more verses of the
/// other translation map to, must be in `NumberingAuditList.lines` with its reason; a wrong pair
/// is corrected in the tables, never listed. Locations only, no text.
struct NumberingAuditTests {
    private func verses(of source: TranslationData) -> [VerseLocation] {
        Book.all.flatMap { book in
            source.verseCounts(in: book).enumerated().flatMap { index, last in
                (0...last).map { VerseLocation(book: book, chapter: index + 1, verse: $0) }
                    .filter { source.text(at: $0) != nil }
            }
        }
    }

    /// Every verse of `from` with the verses of `to` it maps to.
    private func pairs(from: TranslationData, to: TranslationData) throws -> [(VerseLocation, [VerseLocation])] {
        let mapper = try VerseMapper(from: from.translation.numbering, to: to.translation.numbering)
        return verses(of: from).map { ($0, mapper.map($0).filter { to.text(at: $0) != nil }) }
    }

    private func written(_ location: VerseLocation) -> String {
        "\(location.book.code) \(location.chapter):\(location.verse)"
    }

    /// The audit's lines for one direction, in canon order: verses with no counterpart, then the
    /// other translation's verses that two or more map to.
    private func lines(_ direction: String, _ pairs: [(VerseLocation, [VerseLocation])]) -> [NumberingAuditList.Line] {
        let none = pairs.filter { $0.1.isEmpty }.map {
            NumberingAuditList.Line(direction, written($0.0), .noCounterpart, "")
        }
        var counts: [VerseLocation: Int] = [:]
        for (_, targets) in pairs { for target in targets { counts[target, default: 0] += 1 } }
        let shared = counts.filter { $0.value > 1 }.keys.sorted().map {
            NumberingAuditList.Line(direction, written($0), .sharedByTwo, "")
        }
        return none + shared
    }

    @Test func everyVerseWithoutACounterpartOrSharedIsListed() throws {
        let (russyn, kjv) = (try synodal.get(), try kjv.get())
        let found = lines("russyn→kjv", try pairs(from: russyn, to: kjv))
            + lines("kjv→russyn", try pairs(from: kjv, to: russyn))
        let listed = NumberingAuditList.lines
        let key = { (line: NumberingAuditList.Line) in "\(line.direction) \(line.location) \(line.kind)" }
        let foundKeys = found.map(key)
        let listedKeys = listed.map(key)
        let unlisted = foundKeys.filter { !listedKeys.contains($0) }
        let stale = listedKeys.filter { !foundKeys.contains($0) }
        #expect(unlisted.isEmpty, "found by the audit, not on the list:\n\(unlisted.joined(separator: "\n"))")
        #expect(stale.isEmpty, "on the list, not found by the audit:\n\(stale.joined(separator: "\n"))")
        #expect(listedKeys == foundKeys, "the list is not in the audit's order")
        #expect(listed.allSatisfy { !$0.reason.isEmpty }, "every line says why")
    }

    // Holds by construction of the pairing; it guards only against a future change that fills the two directions apart.
    @Test func bothDirectionsAgree() throws {
        let (russyn, kjv) = (try synodal.get(), try kjv.get())
        let there = Set(try pairs(from: russyn, to: kjv).flatMap { from, targets in targets.map { "\(written(from)) ↔ \(written($0))" } })
        let back = Set(try pairs(from: kjv, to: russyn).flatMap { from, targets in targets.map { "\(written($0)) ↔ \(written(from))" } })
        #expect(there.subtracting(back).isEmpty, "Synodal → KJV only: \(there.subtracting(back).sorted())")
        #expect(back.subtracting(there).isEmpty, "KJV → Synodal only: \(back.subtracting(there).sorted())")
    }
}
