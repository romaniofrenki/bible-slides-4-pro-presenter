import CoreGraphics
import Foundation
import SlidesCore
import TestSupport
import Testing

/// The measurer against ProPresenter's own splits (SPL-6): the oracle files (`OracleFiles`, read
/// with `FitOracle`) and round 1's committed boxes hold the slides ProPresenter's Bible panel
/// made. Where slide n+1 starts mid-verse, ProPresenter moved that word on, so slide n must fit
/// and slide n with that word must not. Evidence and numbers:
/// docs/research/2026-12-07-fit-oracle-round-2.md. The files hold copyrighted text: failures
/// name files, groups, slides and boxes, never words.
@Suite("Oracle fit")
struct OracleFitTests {
    /// The one verse ProPresenter itself lets overflow: in the two-language layout it doesn't
    /// split a verse (round 2, "One verse too long for the two-language layout").
    private static let overflowingGroup = "Esther 8:9"

    /// E04-T01: runs only where the oracle folder exists; skips with this reason elsewhere.
    @Test(.enabled(if: OracleFiles.folder != nil, "no oracle folder at ORACLE_DIR or local/oracle (E04-T01)"))
    func matchesEveryProPresenterSplitPoint() throws {
        let folder = try #require(OracleFiles.folder)
        // Round 1's split point (`Числа 7:12-14`, the 19th) lives only in the committed
        // spikes/fit/boxes.json: without that file the oracle folder gives 18.
        let roundOne = try OracleFiles.roundOneFile.map(FitOracle.load(file:)) ?? []
        let expectedPoints = roundOne.isEmpty ? 18 : 19
        let sequences = FitOracle.sequences(try FitOracle.load(folder: folder) + roundOne, named: FitOracle.verseBoxNames)
        let measurer = TextKitMeasurer()

        var points: [String: Int] = [:]
        var mismatches: [String] = []
        var falseOverflows: [String] = []
        var noFirstWord: [String] = []
        var tight: [String] = []
        var overflowingBoxes = 0
        var checked = 0
        for boxes in sequences {
            let key = "\(boxes[0].file) | \(boxes[0].group) | \(boxes[0].name)"
            for box in boxes {
                let fit = try measurer.measure(box.text, in: box.box)
                let location = "\(key) | slide \(box.slideIndex + 1)"
                checked += 1
                if fit.tight { tight.append(location) }
                if box.group == Self.overflowingGroup {
                    overflowingBoxes += 1
                    if fit.fits { mismatches.append("\(location): fits, ProPresenter lets it overflow") }
                } else if !fit.fits {
                    falseOverflows.append("\(location): \(fit.lines) lines, \(Int(fit.height)) pt")
                }
            }
            for point in try FitOracle.splitPoints(in: boxes, measurer: measurer) {
                points[Self.tally(boxes), default: 0] += 1
                let location = "\(key) | slide \(point.slideIndex + 1)"
                switch point.problem {
                case nil: break
                case .noNextWord: noFirstWord.append(location)
                case .overflows: mismatches.append("\(location): overflows, ProPresenter kept it (safe side)")
                case .fitsWithTheNextWord:
                    mismatches.append("\(location): fits with the next word, ProPresenter moved it on (unsafe side)")
                }
            }
        }

        let total = points.values.reduce(0, +)
        let summary = "split points \(total) (\(points.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)" }.joined(separator: ", "))); "
            + "boxes \(checked); mismatches \(mismatches.count); false overflows \(falseOverflows.count); "
            + "tight \(tight.count) (\(tight.joined(separator: "; ")))"
        print("Oracle fit: \(summary)")
        // Round 2 counts 19 split points: fewer means a shrunken oracle or a wrong reading of it.
        #expect(total >= expectedPoints, "\(summary)")
        #expect(noFirstWord.isEmpty, "split points without a first word: \(noFirstWord.joined(separator: "; "))")
        #expect(mismatches.isEmpty, "\(summary)\n\(mismatches.joined(separator: "\n"))")
        #expect(falseOverflows.isEmpty, "\(summary)\n\(falseOverflows.joined(separator: "\n"))")
        // Both boxes of the overflowing verse must have been checked (and each found not to fit, above).
        #expect(overflowingBoxes >= 1, "no boxes of the group \(Self.overflowingGroup)")
        // Round 2: the tight flag fires once over these boxes, on this slide (12 digits of verse numbers).
        #expect(tight == ["test-copy | Psalms 119:100-120 | bibleVerse | slide 3"], "\(summary)")
    }

    /// `90 pt RU`: a sequence's font size and language, for the summary.
    private static func tally(_ boxes: [OracleBox]) -> String {
        let size = boxes.map(\.fontSize).max() ?? 0
        let cyrillic = boxes.contains { $0.rtf.contains(#"\u10"#) }
        return "\(Int(size)) pt \(cyrillic ? "RU" : "EN")"
    }
}
