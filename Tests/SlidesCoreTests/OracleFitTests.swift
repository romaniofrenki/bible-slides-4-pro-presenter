import CoreGraphics
import Foundation
import SlidesCore
import TestSupport
import Testing

/// The measurer against ProPresenter's own splits (SPL-6): the oracle files (`OracleBoxes`) and
/// round 1's committed boxes hold the slides ProPresenter's Bible panel made. Where slide n+1
/// starts mid-verse, ProPresenter moved that word on, so slide n must fit and slide n with that
/// word must not. Evidence and numbers: docs/research/2026-12-07-fit-oracle-round-2.md. The
/// files hold copyrighted text: failures name files, groups, slides and boxes, never words.
@Suite("Oracle fit")
struct OracleFitTests {
    private static let verseBoxes: Set<String> = ["bibleVerse", "bibleVerse_main", "bibleVerse_de"]

    /// The one verse ProPresenter itself lets overflow: in the two-language layout it doesn't
    /// split a verse (round 2, "One verse too long for the two-language layout").
    private static let overflowingGroup = "Esther 8:9"

    /// One box name's slides in one group of one file, in slide order.
    private struct Sequence {
        var boxes: [OracleBox]
        var key: String { "\(boxes[0].file) | \(boxes[0].group) | \(boxes[0].name)" }
        var tally: String {
            let size = boxes.map(\.fontSize).max() ?? 0
            let cyrillic = boxes.contains { $0.rtf.contains(#"\u10"#) }
            return "\(Int(size)) pt \(cyrillic ? "RU" : "EN")"
        }
    }

    /// E04-T01: runs only where the oracle folder exists; skips with this reason elsewhere.
    @Test(.enabled(if: OracleBoxes.folder != nil, "no oracle folder at ORACLE_DIR or local/oracle (E04-T01)"))
    func matchesEveryProPresenterSplitPoint() throws {
        let folder = try #require(OracleBoxes.folder)
        // Round 1's split point (`Числа 7:12-14`, the 19th) lives only in the committed
        // spikes/fit/boxes.json: without that file the oracle folder gives 18.
        let roundOne = try OracleBoxes.roundOneFile.map(OracleBoxes.load(file:)) ?? []
        let expectedPoints = roundOne.isEmpty ? 18 : 19
        let sequences = Self.sequences(try OracleBoxes.load(folder: folder) + roundOne)
        let measurer = TextKitMeasurer()

        var points: [String: Int] = [:]
        var mismatches: [String] = []
        var falseOverflows: [String] = []
        var noFirstWord: [String] = []
        var tight: [String] = []
        var overflowingBoxes = 0
        var checked = 0
        for sequence in sequences {
            let fits = try sequence.boxes.map { try measurer.measure($0.text, in: Self.box($0)) }
            for (index, (box, fit)) in zip(sequence.boxes, fits).enumerated() {
                let location = "\(sequence.key) | slide \(box.slideIndex + 1)"
                checked += 1
                if fit.tight { tight.append(location) }
                if box.group == Self.overflowingGroup {
                    overflowingBoxes += 1
                    if fit.fits { mismatches.append("\(location): fits, ProPresenter lets it overflow") }
                } else if !fit.fits {
                    falseOverflows.append("\(location): \(fit.lines) lines, \(Int(fit.height)) pt")
                }

                guard index + 1 < sequence.boxes.count,
                      let first = sequence.boxes[index + 1].text.segments.first, first.verseNumber == nil
                else { continue }
                // Slide n+1 starts mid-verse: a split point.
                points[sequence.tally, default: 0] += 1
                guard let word = Self.firstWord(first.text) else {
                    noFirstWord.append(location)
                    continue
                }
                let withWord = try measurer.measure(Self.appending(word, to: box.text), in: Self.box(box))
                if !fit.fits {
                    mismatches.append("\(location): overflows, ProPresenter kept it (safe side)")
                } else if withWord.fits {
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

    /// The verse boxes grouped into sequences, without our own generator's groups and without
    /// sequences an earlier file already has (a later save repeats groups).
    private static func sequences(_ boxes: [OracleBox]) -> [Sequence] {
        var order: [String] = []
        var byKey: [String: [OracleBox]] = [:]
        for box in boxes where verseBoxes.contains(box.name) && !OracleBoxes.ownGroups.contains(box.group) {
            let key = "\(box.file)|\(box.groupIndex ?? -1)|\(box.group)|\(box.name)"
            if byKey[key] == nil { order.append(key) }
            byKey[key, default: []].append(box)
        }
        var seen = Set<String>()
        return order.compactMap { key in
            let boxes = byKey[key]!
            let content = "\(boxes[0].group)|\(boxes[0].name)|" + boxes.map(\.rtf).joined()
            return seen.insert(content).inserted ? Sequence(boxes: boxes) : nil
        }
    }

    /// The box the oracle box sits in: every Bible box in the reference files is HelveticaNeue
    /// with tab interval 84.
    private static func box(_ box: OracleBox) -> Box {
        Box(
            id: box.name, name: box.name, frame: CGRect(x: 0, y: 0, width: box.width, height: box.height),
            style: BoxStyle(
                fontName: "HelveticaNeue", fontSize: box.fontSize, alignment: box.isRightAligned ? .right : .left,
                margins: box.margins, defaultTabInterval: 84
            )
        )
    }

    /// The first word of a text, leading whitespace skipped; nil when it has none.
    private static func firstWord(_ text: String) -> String? {
        let word = String(text.drop { $0.isWhitespace }.prefix { !$0.isWhitespace })
        return word.isEmpty ? nil : word
    }

    /// The slide with `word` after its last segment and one space, as if ProPresenter had kept it.
    private static func appending(_ word: String, to text: BoxText) -> BoxText {
        var text = text
        guard let last = text.segments.indices.last else { return BoxText(plain: word) }
        while text.segments[last].text.last?.isWhitespace == true { text.segments[last].text.removeLast() }
        text.segments[last].text += " " + word
        return text
    }
}
