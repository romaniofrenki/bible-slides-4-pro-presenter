import Foundation
import ProPresenterFormat
import SlidesCore

/// `slides-cli make`: a list file in, a `.pro` file (or, with `--print-deck`, the deck as text)
/// out. The work is the core's `Job` and the format module's writer; this reads the options,
/// checks the output path first (PL-2), and prints.
enum MakeCommand {
    static func run(arguments: [String], environment: CommandEnvironment) -> CommandResult {
        do {
            return try make(MakeArguments(arguments), in: environment)
        } catch let error as ArgumentError {
            return .usageError(error.message, usage: MakeArguments.usage)
        } catch let failure as Failure {
            return .failure(failure.message, stdout: failure.stdout)
        } catch {
            return .failure(DeckPrinter.problem(error, themeName: "Theme"))
        }
    }

    /// Ends the command with nothing written; `stdout` is what was printed before.
    struct Failure: Error, Equatable {
        var message: String
        var stdout = ""
    }

    private static func make(_ arguments: MakeArguments, in environment: CommandEnvironment) throws -> CommandResult {
        // PL-2: before anything else is read or made.
        let output = arguments.output.map(environment.url(for:))
        if let output {
            do {
                try OutputLocation.check(output, home: environment.home)
            } catch .insideProPresenter(let folder) {
                throw Failure(message: "refused: \(output.lastPathComponent) would be inside \(shown(folder, home: environment.home)), "
                    + "and the tool never writes into ProPresenter's folders (PL-2)")
            }
            if FileManager.default.fileExists(atPath: output.path), !arguments.force {
                throw Failure(message: "\(output.lastPathComponent) exists; add --force to replace it")
            }
        }

        let listFile = environment.url(for: arguments.list)
        guard let list = try? String(contentsOf: listFile, encoding: .utf8) else {
            throw Failure(message: "can't read the list file \"\(listFile.lastPathComponent)\"")
        }
        let themePath = arguments.theme.map(environment.url(for:))
            ?? environment.home.appendingPathComponent("Documents/ProPresenter/Themes/Basic theme/Theme")
        let themeName = themePath.lastPathComponent
        let translations = try loadTranslations(arguments, themeName: themeName)
        let themeFile = try readCopy(of: themePath, in: environment)

        var job = Job(name: arguments.name ?? listFile.deletingPathExtension().lastPathComponent, list: list,
                      names: translations.names)
        job.mode = arguments.mode
        job.referenceMode = arguments.referenceMode
        job.showVerseNumbers = arguments.showVerseNumbers
        job.referenceFollowsText = arguments.referenceFollowsText
        for color in arguments.colors {
            let index = try entryIndex(color.entry, of: job, option: "--color \(color.entry)=\(DeckPrinter.hex(color.color))")
            job.entries[index].color = color.color
        }

        let resources = Job.Resources(sources: translations.shown, typedIn: translations.typedIn, theme: themeFile.theme,
                                      measurer: environment.measurer, names: translations.names)
        var built = try build(job, with: resources, themeName: themeName)
        // Options that change nothing say so, one line each, after the report.
        var notes: [String] = []
        for color in arguments.colors where !isPlanned(job.entries[color.entry - 1], in: built) {
            let entry = job.entries[color.entry - 1]
            notes.append("note: --color \(color.entry)=\(DeckPrinter.hex(color.color)): entry \(color.entry) \"\(entry.text)\" "
                + "gives no slides, so its color is unused")
        }
        if !arguments.breaks.isEmpty {
            for request in arguments.breaks {
                notes += try apply(request, to: &job, results: built.results)
            }
            built = try build(job, with: resources, themeName: themeName)
        }

        let languages = boxLanguages(resources)
        let report = DeckPrinter.report(job: job, output: built, theme: themeFile.theme, languages: languages,
                                        source: translations.typedIn,
                                        installed: environment.installedVersion())
            + notes.map { $0 + "\n" }.joined()
        let deck = built.deck
        let leftOut = job.entries.count - deck.groups.count
        guard !deck.groups.isEmpty else {
            // With --print-deck the report goes to standard error, as below.
            let error = "error: nothing written: no entry of the list gives slides\n"
            return arguments.printDeck ? CommandResult(exitCode: 2, stdout: "", stderr: report + error)
                : CommandResult(exitCode: 2, stdout: report, stderr: error)
        }
        let exitCode: Int32 = leftOut > 0 ? 1 : 0
        guard let output else {
            return CommandResult(exitCode: exitCode, stdout: DeckPrinter.deck(deck, theme: themeFile.theme, languages: languages),
                                 stderr: report)
        }

        let data: Data
        do {
            data = try ProPresentationFile.data(for: deck, themeFile: themeFile)
        } catch {
            throw Failure(message: "nothing written: " + DeckPrinter.problem(error, themeName: themeName), stdout: report)
        }
        do {
            try data.write(to: output, options: .atomic)
        } catch {
            throw Failure(message: "can't write \(output.lastPathComponent): \(error.localizedDescription)", stdout: report)
        }
        let slides = deck.groups.map(\.slides.count).reduce(0, +)
        var summary = "wrote \(output.lastPathComponent): \(DeckPrinter.counted(deck.groups.count, "group")), "
            + DeckPrinter.counted(slides, "slide")
        if leftOut > 0 { summary += "; \(DeckPrinter.counted(leftOut, "entry", plural: "entries")) left out" }
        return CommandResult(exitCode: exitCode, stdout: report + summary + "\n", stderr: "")
    }

    /// The translations of a run: the shown ones in language order, the one the list is typed in,
    /// and the book names the list is read with (ours and every loaded translation's own).
    private struct Translations {
        var shown: [TranslationData]
        var typedIn: TranslationData
        var names: BookNames
    }

    /// Loads each translation the options name once. An unknown one ends the run; a new option
    /// names itself in the error (`--translation`'s words are as they were before there were two).
    private static func loadTranslations(_ arguments: MakeArguments, themeName: String) throws -> Translations {
        let options: [(option: String, id: String?)] = [
            ("--translation", arguments.translation), ("--translation2", arguments.translation2), ("--typed-in", arguments.typedIn),
        ]
        var loaded: [String: TranslationData] = [:]
        var order: [String] = []
        for case let (option, id?) in options where loaded[id] == nil {
            do {
                loaded[id] = try BundledTranslations.load(id)
                order.append(id)
            } catch {
                let problem = DeckPrinter.problem(error, themeName: themeName)
                throw Failure(message: option == "--translation" ? problem : "\(option): \(problem)")
            }
        }
        // Only now: the standard names need the resources a load has just found.
        let names = order.reduce(BookNames.standard) { $0.adding(loaded[$1]!) }
        let shown = [arguments.translation] + (arguments.translation2.map { [$0] } ?? [])
        return Translations(shown: shown.map { loaded[$0]! }, typedIn: loaded[arguments.typedIn ?? arguments.translation]!,
                            names: names)
    }

    /// Each box's language when there are two, so the report and the printed deck can name it;
    /// empty for one language, which prints as it always has. The build has resolved the preset.
    private static func boxLanguages(_ resources: Job.Resources) -> [Box.ID: Slot.Language] {
        guard resources.sources.count > 1,
              let mapping = try? resources.presetForTwoLanguages.resolve(in: resources.theme) else { return [:] }
        return Dictionary(mapping.boxIDs.map { ($0.value, $0.key.language) }, uniquingKeysWith: { first, _ in first })
    }

    /// The theme read from a copy in a new temporary folder, which is removed afterwards: the
    /// original is only ever read, by the copy.
    private static func readCopy(of theme: URL, in environment: CommandEnvironment) throws -> ProThemeFile {
        let folder = try environment.makeTemporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let copy = folder.appendingPathComponent(theme.lastPathComponent)
        do {
            try FileManager.default.copyItem(at: theme, to: copy)
        } catch {
            throw Failure(message: "can't read the theme file \"\(theme.lastPathComponent)\"")
        }
        do {
            return try ProThemeFile(contentsOf: copy)
        } catch ProThemeFileError.notATheme(let why) {
            throw Failure(message: "the theme file \"\(theme.lastPathComponent)\" can't be used: \(why)")
        } catch {
            throw Failure(message: "can't read the theme file \"\(theme.lastPathComponent)\"")
        }
    }

    /// The job's build; a theme that can't take the deck is a failure that names the theme file.
    private static func build(_ job: Job, with resources: Job.Resources, themeName: String) throws -> Job.Output {
        do {
            return try job.build(with: resources)
        } catch {
            throw Failure(message: DeckPrinter.problem(error, themeName: themeName))
        }
    }

    /// Sets a `--break`'s verses to start new slides on its entry, which the first build planned.
    /// Returns a note for a verse that starts the entry, where the break changes nothing.
    static func apply(_ request: MakeArguments.Break, to job: inout Job,
                      results: [ListEntry.ID: Job.EntryResult]) throws -> [String] {
        let written = "\(request.entry)=" + request.verses.map(written).joined(separator: ",")
        let index = try entryIndex(request.entry, of: job, option: "--break \(written)")
        let entry = job.entries[index]
        let named = "entry \(request.entry) \"\(entry.text)\""
        guard case .planned(let passage) = results[entry.id] else {
            throw Failure(message: "--break \(written): \(named) gives no slides, so it has no verse to break at")
        }
        var notes: [String] = []
        for verse in request.verses {
            guard let unitID = passage.unitID(chapter: verse.chapter, verse: verse.verse) else {
                // Without its chapter, a verse is only found in an entry within one chapter.
                let chapters = passage.units.compactMap { $0.verses.first?.first?.location }
                let candidates = chapters.filter { $0.verse == verse.verse }.map(\.chapter)
                if verse.chapter == nil, let chapter = candidates.first, Set(chapters.map(\.chapter)).count > 1 {
                    throw Failure(message: "--break \(written): \(named) spans chapters; "
                        + "write the verse with its chapter, as \(chapter):\(verse.verse)")
                }
                throw Failure(message: "--break \(written): \(named) has no verse \(self.written(verse))")
            }
            if unitID == passage.units.first?.id {
                notes.append("note: --break \(written): verse \(self.written(verse)) is the first verse of \(named), "
                    + "which starts a slide anyway")
            }
            job.entries[index].overrides[unitID] = .newSlide
        }
        return notes
    }

    private static func isPlanned(_ entry: ListEntry, in output: Job.Output) -> Bool {
        if case .planned = output.results[entry.id] { return true }
        return false
    }

    /// The index of the entry numbered `number` from 1; an error naming the option otherwise.
    private static func entryIndex(_ number: Int, of job: Job, option: String) throws -> Int {
        guard job.entries.indices.contains(number - 1) else {
            throw Failure(message: "\(option): there is no entry \(number); "
                + "the list has \(DeckPrinter.counted(job.entries.count, "entry", plural: "entries"))")
        }
        return number - 1
    }

    private static func written(_ verse: MakeArguments.Break.Verse) -> String {
        verse.chapter.map { "\($0):\(verse.verse)" } ?? "\(verse.verse)"
    }

    /// A protected folder as the user knows it: `~/…` under the home folder.
    private static func shown(_ folder: String, home: URL) -> String {
        let home = home.path.hasSuffix("/") ? home.path : home.path + "/"
        return folder.hasPrefix(home) ? "~/" + folder.dropFirst(home.count) : folder
    }
}
