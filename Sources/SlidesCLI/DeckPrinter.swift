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
    /// number its verses differently says so on its line; its slides with issues follow it, one
    /// line each.
    /// `languages`: each box's language when the deck has two; empty for one.
    static func report(job: Job, output: Job.Output, theme: Theme, languages: [Box.ID: Slot.Language] = [:],
                       source: any VerseSource, installed: ProPresenterVersion.Check) -> String {
        var lines = [versionLine(installed)]
        for (index, entry) in job.entries.enumerated() {
            let head = "\(index + 1). \(entry.text) → "
            guard let group = output.deck.groups.first(where: { $0.entryID == entry.id }) else {
                lines.append(head + (output.results[entry.id].flatMap { reason($0, source: source) } ?? "not built"))
                continue
            }
            var line = head + "\(group.name), \(counted(group.slides.count, "slide"))"
            if case .planned(let passage) = output.results[entry.id], passage.numbersDiffer {
                // Each shown translation's own reference: what to compare with the list's.
                line += "; numbering differs: " + passage.translations.indices.map { passage.referenceText(translation: $0) }
                    .joined(separator: " / ")
            }
            lines.append(line)
            let layout = theme.layout(id: group.layoutID)
            for (number, slide) in zip(1..., group.slides) where !slide.issues.isEmpty {
                let issues = slide.issues.map { "\(boxName($0.boxID, in: layout, languages: languages)) \(words($0.kind))" }
                lines.append("   slide \(number) \"\(slide.label)\": \(issues.joined(separator: ", "))")
            }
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
                    var line = "    \(boxName(id, in: layout, languages: languages)): \(text(box.text)) ("
                        + (box.fit.map { counted($0.lines, "line") } ?? "not measured") + ")"
                    if let frame = box.frame, let mark = moved(frame, from: layout?.box(id: id)?.frame) { line += " " + mark }
                    let issues = slide.issues.filter { $0.boxID == id }.map { words($0.kind) }
                    if !issues.isEmpty { line += " ! " + issues.joined(separator: ", ") }
                    lines.append(line)
                }
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// Why an entry gives no slides, in plain words; nil for a planned one.
    static func reason(_ result: Job.EntryResult, source: any VerseSource) -> String? {
        switch result {
        case .planned: return nil
        case .notRead(let outcome):
            let why = switch outcome {
            case .reference: "it is more than one reference"
            case .bookNotFound(let name): "no book called \"\(name)\""
            case .bookAmbiguous(let name, let candidates):
                "\"\(name)\" could be \(alternatives(candidates.map { source.bookName($0) ?? $0.code }))"
            case .notAReference(let problem, _):
                switch problem {
                case .noNumbers: "no chapter or verse after the book's name"
                case .unsupportedForm: "this form of reference can't be read yet"
                case .malformedNumbers: "the numbers are no chapter and verse"
                case .trailingText: "there is text after the reference"
                case .noBook: "no book's name"
                }
            }
            return "not read: " + why
        case .failed(let error):
            let why = switch error {
            case .bookMissing(let book, let translation): "the translation \(translation) has no book \(book.code)"
            case .noSuchChapter(let book, let chapter): "no chapter \(chapter) in \(book)"
            case .noSuchVerse(let book, let chapter, let verse): "no verse \(verse) in \(book) \(chapter)"
            case .backwardsSpan: "the verses run backwards"
            case .noNumberingTable(let translation, let scheme):
                "no verse numbering table for the scheme \(scheme), needed to map to the translation \(translation)"
            case .badNumbering(let translation, let entry):
                "the translation \(translation) has a numbering entry that can't be read: \(entry)"
            case .noTranslation: "no translation to read it in"
            }
            return "failed: " + why
        }
    }

    /// A typed error of the core or the format module in plain words, for a run that ends with
    /// it; `themeName` names the theme file the theme's errors are about. Never Swift's own
    /// description of an error.
    static func problem(_ error: any Error, themeName: String) -> String {
        let theme = "the theme file \"\(themeName)\""
        switch error {
        case let error as SlotPresetError:
            let why = switch error {
            case .layoutNotFound(let name): "it has no layout named \"\(name)\""
            case .ambiguousLayout(let name): "it has more than one layout named \"\(name)\""
            case .boxNotFound(_, let name, let layout): "its layout \"\(layout)\" has no box named \"\(name)\""
            case .ambiguousBox(_, let name, let layout): "its layout \"\(layout)\" has more than one box named \"\(name)\""
            }
            return "\(theme) can't be used: \(why)"
        case StylerError.fontNotFound(let font), ProPresentationFileError.fontNotFound(let font):
            return "the font \"\(font)\" of \(theme) is not installed on this Mac"
        case let error as SlidePlannerError:
            switch error {
            case .noBox(let slot):
                return "\(theme) can't be used: it has no box for the \(slot.role.rawValue) in language \(slot.language.rawValue)"
            case .tooManyTranslations(let count):
                return "a slide holds at most two languages, not \(count)"
            }
        case Job.BuildError.noTranslation:
            return "no translation to read the list in"
        case ProThemeFileError.notATheme(let why):
            return "\(theme) can't be used: \(why)"
        case let error as ProPresentationFileError:
            switch error {
            case .unknownLayout(let layout): return "\(theme) has no layout \(layout), which the deck uses"
            case .unknownBox(let box, let layout): return "\(theme) has no box \(box) in its layout \(layout), which the deck uses"
            case .fontNotFound(let font): return "the font \"\(font)\" of \(theme) is not installed on this Mac"
            case .invalid(let issues):
                return "the presentation failed the format check:\n" + issues.map { "  \($0)" }.joined(separator: "\n")
            }
        case let error as BundledTranslations.LoadError:
            switch error {
            case .unknownID(let id):
                return "no bundled translation \"\(id)\"; the bundled ones: \(BundledTranslations.ids.joined(separator: ", "))"
            case .missingFile(let id):
                return "the bundled translation \"\(id)\" is missing from the tool's resources"
            case .noResourceBundle(let name, let places):
                return "the tool's resources are missing: no \(name) in \(alternatives(places)); "
                    + "keep the .bundle folders next to slides-cli"
            }
        default:
            return "something unexpected went wrong: \(error.localizedDescription)"
        }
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

    private static func versionLine(_ installed: ProPresenterVersion.Check) -> String {
        let target = "writes for ProPresenter \(ProPresenterVersion.target)"
        return switch installed {
        case .matches: "\(target); installed: the same"
        case .differs(let version): "\(target); warning: the installed ProPresenter is \(version)"
        case .notInstalled: "\(target); no ProPresenter is installed on this Mac"
        }
    }

    /// `(moved up 323 pt)`: how far a box's frame on a slide is above (or below) its place in
    /// the layout, in whole points; nil when it isn't moved up or down.
    private static func moved(_ frame: CGRect, from layout: CGRect?) -> String? {
        guard let layout else { return nil }
        let rise = Int((layout.minY - frame.minY).rounded())
        guard rise != 0 else { return nil }
        return rise > 0 ? "(moved up \(rise) pt)" : "(moved down \(-rise) pt)"
    }

    /// `bibleVerse`, or `bibleVerse_de (language 2)` when the box's language is given.
    private static func boxName(_ id: Box.ID, in layout: Layout?, languages: [Box.ID: Slot.Language]) -> String {
        let name = layout?.box(id: id)?.name ?? id
        return languages[id].map { "\(name) (language \($0.rawValue))" } ?? name
    }

    /// An issue's kind in plain words.
    static func words(_ kind: SlideIssue.Kind) -> String {
        switch kind {
        case .overflow: "overflow"
        case .tight: "tight"
        case .noCounterpart: "no counterpart"
        case .split: "split"
        }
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

    /// `A or B`, `A, B or C`.
    private static func alternatives(_ names: [String]) -> String {
        guard let last = names.last, names.count > 1 else { return names.first ?? "" }
        return names.dropLast().joined(separator: ", ") + " or " + last
    }
}

private extension String {
    func leftPadded(to length: Int) -> String {
        String(repeating: "0", count: max(length - count, 0)) + self
    }
}
