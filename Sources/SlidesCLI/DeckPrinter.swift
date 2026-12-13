import CoreGraphics
import ProPresenterFormat
import SlidesCore

/// The tool's two texts about a build: the report (what became of each entry, which slides to
/// look at) and the printed deck (`--print-deck`). Both hold nothing that differs between runs
/// or Macs (no measured heights, IDs, dates or paths), so they can be diffed. Boxes are named
/// by the theme's layout and, with two languages, by their language too: the theme's names
/// needn't say which language a box holds (`bibleVerse_de` holds English with the KJV).
enum DeckPrinter {
    /// One line per entry, in list order and numbered from 1 as `--break` and `--color` count
    /// them, under one line about the ProPresenter version. A planned entry whose translations
    /// number its verses differently says so on its line, and so does an entry with a mode of
    /// its own; its slides with issues follow it, one line each. The copyright group, when the
    /// deck ends with one, has the last line, `copyright → © NIV, 1 slide`, and its flagged slides.
    /// `languages`: each box's language when the deck has two; empty for one. `names`: the table
    /// the list was read with, which suggests a book for a name it doesn't know.
    static func report(job: Job, output: Job.Output, copyright: DeckGroup? = nil, theme: Theme,
                       languages: [Box.ID: Slot.Language] = [:], source: any VerseSource, names: BookNames = .standard,
                       installed: ProPresenterVersion.Check) -> String {
        var lines = [installed.sentence]
        func flagged(_ group: DeckGroup) {
            let layout = theme.layout(id: group.layoutID)
            for (number, slide) in zip(1..., group.slides) where !slide.issues.isEmpty {
                let issues = slide.issues.map { $0.sentence(in: layout, languages: languages) }
                lines.append("   slide \(number) \"\(slide.label)\": \(issues.joined(separator: ", "))")
            }
        }
        for (index, entry) in job.entries.enumerated() {
            let head = "\(index + 1). \(entry.text) → "
            guard let group = output.deck.groups.first(where: { $0.entryID == entry.id }) else {
                lines.append(head + (output.results[entry.id].flatMap { reason($0, source: source, names: names) } ?? "not built"))
                continue
            }
            var line = head + "\(group.name), \(counted(group.slides.count, "slide"))"
            if case .planned(let passage) = output.results[entry.id], passage.numbersDiffer {
                // Each shown translation's own reference: what to compare with the list's.
                line += "; numbering differs: " + passage.translations.indices.map { passage.referenceText(translation: $0) }
                    .joined(separator: " / ")
            }
            if let mode = entry.mode { line += "; mode: " + mode.sentence }
            lines.append(line)
            flagged(group)
        }
        if let copyright {
            lines.append("copyright → \(copyright.name), \(counted(copyright.slides.count, "slide"))")
            flagged(copyright)
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// The deck as text: `# name`, then per group `## name  #RRGGBB` (`-` without a color), per
    /// slide `- label`, and per box, in the layout's order, `    name: text (n lines)`, then
    /// `(moved up n pt)` when the slide moves the box from the layout's place (OUT-18), then
    /// `! issue, …`. Verse numbers are written as `⁽¹⁶⁾`.
    static func deck(_ deck: Deck, theme: Theme, languages: [Box.ID: Slot.Language] = [:]) -> String {
        var lines = ["# \(deck.name)"]
        for group in deck.groups {
            lines.append("## \(group.name)  \(group.color.map(hex) ?? "-")")
            let layout = theme.layout(id: group.layoutID)
            let order = layout?.boxes.map(\.id) ?? []
            for slide in group.slides {
                lines.append("- \(slide.label)")
                let ids = order.filter { slide.boxes[$0] != nil } + slide.boxes.keys.filter { !order.contains($0) }.sorted()
                for id in ids {
                    let box = slide.boxes[id]!
                    var line = "    \(SlideIssue.boxName(id, in: layout, languages: languages)): \(text(box.text)) ("
                        + (box.fit.map { counted($0.lines, "line") } ?? "not measured") + ")"
                    if let frame = box.frame, let mark = moved(frame, from: layout?.box(id: id)?.frame) { line += " " + mark }
                    let issues = slide.issues.filter { $0.boxID == id }.map(\.kind.sentence)
                    if !issues.isEmpty { line += " ! " + issues.joined(separator: ", ") }
                    lines.append(line)
                }
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// Why an entry gives no slides, as the report says it: `not read: ` or `failed: ` and the
    /// outcome's or error's own sentence (a verse past its chapter's end says where the chapter
    /// ends, by `source`'s data, as the app says it); nil for a planned one. A book that `names`
    /// doesn't know adds `; did you mean …?` (IN-5), the suggested books by `source`'s names.
    static func reason(_ result: Job.EntryResult, source: any VerseSource, names: BookNames = .standard) -> String? {
        switch result {
        case .planned: nil
        case .notRead(let outcome):
            "not read: " + outcome.sentence(bookNamesFrom: source) + didYouMean(outcome, source: source, names: names)
        case .failed(let error): "failed: " + error.sentence(chapterEndsFrom: source)
        }
    }

    /// `; did you mean A, B or C?` for an unknown book with suggestions; empty otherwise.
    private static func didYouMean(_ outcome: ParsedEntry.Outcome, source: any VerseSource, names: BookNames) -> String {
        guard case .bookNotFound(let name) = outcome else { return "" }
        let books = names.suggestions(for: name).map { source.bookName($0) ?? $0.code }
        return books.isEmpty ? "" : "; did you mean " + Explanation.alternatives(books) + "?"
    }

    /// `#RRGGBB`, opacity left out.
    static func hex(_ color: RGBAColor) -> String {
        "#" + [color.red, color.green, color.blue].map { channel in
            let value = Int((min(max(channel, 0), 1) * 255).rounded())
            return String(value, radix: 16, uppercase: true).leftPadded(to: 2)
        }.joined()
    }

    /// `1 slide`, `2 slides`; `plural` for a noun that doesn't just add an s.
    static func counted(_ count: Int, _ noun: String, plural: String? = nil) -> String {
        "\(count) \(count == 1 ? noun : plural ?? noun + "s")"
    }

    /// `(moved up 323 pt)`: how far a box's frame on a slide is above its place in the layout,
    /// in whole points; nil when it isn't moved up (the planner never moves a box down).
    private static func moved(_ frame: CGRect, from layout: CGRect?) -> String? {
        guard let layout else { return nil }
        let rise = Int((layout.minY - frame.minY).rounded())
        return rise > 0 ? "(moved up \(rise) pt)" : nil
    }

    /// A box's segments as the styler joins them, a verse number as superscript in brackets.
    private static func text(_ text: BoxText) -> String {
        text.segments.filter { !$0.text.isEmpty || $0.verseNumber != nil }.map { segment in
            (segment.verseNumber.map { "⁽" + superscript($0) + "⁾" } ?? "") + segment.text
        }.joined(separator: " ")
    }

    private static func superscript(_ number: Int) -> String {
        let digits: [Character] = ["⁰", "¹", "²", "³", "⁴", "⁵", "⁶", "⁷", "⁸", "⁹"]
        return String(String(number).map { $0.wholeNumberValue.map { digits[$0] } ?? $0 })
    }
}

private extension String {
    func leftPadded(to length: Int) -> String {
        String(repeating: "0", count: max(length - count, 0)) + self
    }
}
