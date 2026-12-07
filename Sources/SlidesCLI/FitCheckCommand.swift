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

        // Each file's boxes, under a name that is unique on this command line.
        var files: [(name: String, boxes: [OracleBox])] = []
        for path in arguments {
            let file = environment.url(for: path)
            var name = file.lastPathComponent
            while files.contains(where: { $0.name == name }) { name += "'" }
            guard let data = try? Data(contentsOf: file), let boxes = try? FitOracle.boxes(in: data, file: name) else {
                return .failure("can't read the oracle file \"\(file.lastPathComponent)\"")
            }
            files.append((name, boxes))
        }
        // A group a later file repeats is counted once, in the first file.
        let sequences = FitOracle.sequences(files.flatMap(\.boxes), named: FitOracle.verseBoxNames)

        var lines: [String] = []
        var points = 0
        var mismatches = 0
        for file in files {
            let fresh = sequences.filter { $0[0].file == file.name }
            let groups = Set(file.boxes.filter { FitOracle.verseBoxNames.contains($0.name) && !FitOracle.ownGroups.contains($0.group) }
                .map(\.group))
            let repeated = groups.subtracting(fresh.map { $0[0].group }).count
            var checks: [FitOracle.SplitPoint] = []
            do throws(StylerError) {
                for sequence in fresh { checks += try FitOracle.splitPoints(in: sequence, measurer: environment.measurer) }
            } catch {
                switch error {
                case .fontNotFound(let font): return .failure("the font \"\(font)\" is not installed on this Mac")
                }
            }
            let fileMismatches = checks.filter { $0.problem != nil }.count
            var head = "\(file.name): \(tally(checks.count, fileMismatches))"
            if repeated > 0 {
                head += "; \(DeckPrinter.counted(repeated, "group")) \(repeated == 1 ? "repeats" : "repeat") an earlier file's, skipped"
            }
            lines.append(head)
            lines += checks.map { "   " + line($0) }
            points += checks.count
            mismatches += fileMismatches
        }
        lines.append(tally(points, mismatches))
        return CommandResult(exitCode: mismatches == 0 && points > 0 ? 0 : 1,
                             stdout: lines.joined(separator: "\n") + "\n", stderr: "")
    }

    /// `<group> | <box> | slide <n>: <lines> (<height>), with the next word …, room …: ok` or `MISMATCH, …`.
    private static func line(_ point: FitOracle.SplitPoint) -> String {
        var line = "\(point.group) | \(point.boxName) | slide \(point.slideIndex + 1): \(measured(point.fit))"
        if let withNextWord = point.withNextWord { line += ", with the next word \(measured(withNextWord))" }
        line += ", room \(points(point.room)): "
        return line + (point.problem.map { "MISMATCH, " + words($0) } ?? "ok")
    }

    private static func words(_ problem: FitOracle.SplitPoint.Problem) -> String {
        switch problem {
        case .overflows: "overflows, but ProPresenter kept it"
        case .fitsWithTheNextWord: "fits with the next word, which ProPresenter moved on"
        case .noNextWord: "the next slide starts with no word"
        }
    }

    private static func measured(_ fit: Fit) -> String {
        "\(DeckPrinter.counted(fit.lines, "line")) (\(points(fit.height)))"
    }

    private static func points(_ value: Double) -> String {
        String(format: "%.1f pt", value)
    }

    private static func tally(_ points: Int, _ mismatches: Int) -> String {
        "\(DeckPrinter.counted(points, "split point")), \(DeckPrinter.counted(mismatches, "mismatch", plural: "mismatches"))"
    }
}
