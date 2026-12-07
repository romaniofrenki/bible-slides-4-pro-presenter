import Foundation
import SlidesCore

/// `slides-cli fit-check <oracle files…>`: the app's measurer against ProPresenter's own splits
/// (SPL-6), on the Mac it runs on. Where slide n+1 of a verse box starts mid-verse, ProPresenter
/// moved that word on: slide n must fit, and slide n with that word must not. Prints file names,
/// group names, slide numbers, box names, line counts and heights; never the slides' text.
enum FitCheckCommand {
    static let usage = "usage: slides-cli fit-check <oracle.slides.json>…"

    static func run(arguments: [String], environment: CommandEnvironment) -> CommandResult {
        if let option = arguments.first(where: { $0.hasPrefix("-") }) {
            return .usageError("unknown option \(option)", usage: usage)
        }
        guard !arguments.isEmpty else { return .usageError("no oracle file given", usage: usage) }

        var lines: [String] = []
        var points = 0
        var mismatches = 0
        var seen = Set<String>()
        for path in arguments {
            let file = environment.url(for: path)
            guard let data = try? Data(contentsOf: file), let sequences = try? OracleFile.sequences(in: data) else {
                return .failure("can't read the oracle file \"\(file.lastPathComponent)\"")
            }
            let fresh = sequences.filter { seen.insert($0.content).inserted }
            let repeated = Set(sequences.map(\.group)).subtracting(fresh.map(\.group)).count
            var checks: [Check] = []
            do throws(StylerError) {
                for sequence in fresh { checks += try self.checks(of: sequence, measurer: environment.measurer) }
            } catch {
                switch error {
                case .fontNotFound(let font): return .failure("the font \"\(font)\" is not installed on this Mac")
                }
            }
            let fileMismatches = checks.filter { $0.problem != nil }.count
            var head = "\(file.lastPathComponent): \(tally(checks.count, fileMismatches))"
            if repeated > 0 {
                head += "; \(DeckPrinter.counted(repeated, "group")) \(repeated == 1 ? "repeats" : "repeat") an earlier file's, skipped"
            }
            lines.append(head)
            lines += checks.map { "   " + $0.line }
            points += checks.count
            mismatches += fileMismatches
        }
        lines.append(tally(points, mismatches))
        return CommandResult(exitCode: mismatches == 0 && points > 0 ? 0 : 1,
                             stdout: lines.joined(separator: "\n") + "\n", stderr: "")
    }

    /// One split point: slide n of a sequence, whose next slide starts mid-verse.
    private struct Check {
        var location: String
        var fit: Fit
        /// Nil when the next slide starts with no word.
        var withWord: Fit?
        var room: Double

        var problem: String? {
            guard let withWord else { return "the next slide starts with no word" }
            if !fit.fits { return "overflows, but ProPresenter kept it" }
            if withWord.fits { return "fits with the next word, which ProPresenter moved on" }
            return nil
        }

        var line: String {
            var line = "\(location): \(measured(fit))"
            if let withWord { line += ", with the next word \(measured(withWord))" }
            line += ", room \(points(room))"
            return line + ": " + (problem.map { "MISMATCH, \($0)" } ?? "ok")
        }

        private func measured(_ fit: Fit) -> String {
            "\(DeckPrinter.counted(fit.lines, "line")) (\(points(fit.height)))"
        }

        private func points(_ value: Double) -> String {
            String(format: "%.1f pt", value)
        }
    }

    private static func checks(of sequence: OracleFile.Sequence, measurer: any Measurer) throws(StylerError) -> [Check] {
        var checks: [Check] = []
        for (index, slide) in sequence.slides.enumerated().dropLast() {
            guard let first = sequence.slides[index + 1].text.segments.first, first.verseNumber == nil else { continue }
            let box = slide.box
            let room = box.frame.height - box.style.margins.top - box.style.margins.bottom
            var withWord: Fit?
            if let word = firstWord(first.text) { withWord = try measurer.measure(appending(word, to: slide.text), in: box) }
            checks.append(Check(location: "\(sequence.group) | \(sequence.boxName) | slide \(index + 1)",
                                fit: try measurer.measure(slide.text, in: box), withWord: withWord, room: room))
        }
        return checks
    }

    private static func tally(_ points: Int, _ mismatches: Int) -> String {
        "\(DeckPrinter.counted(points, "split point")), \(DeckPrinter.counted(mismatches, "mismatch", plural: "mismatches"))"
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
