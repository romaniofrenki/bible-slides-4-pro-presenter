import BibleSources
import Foundation
import ProPresenterFormat
import SlidesCore

/// `slides-cli make`: a list file in, a `.pro` file (or, with `--print-deck`, the deck as text)
/// out. The work is the core's `Job` and the format module's writer; this reads the options,
/// checks the output path first (PL-2), and prints.
enum MakeCommand {
    static func run(arguments: [String], environment: CommandEnvironment) async -> CommandResult {
        do {
            return try await make(MakeArguments(arguments), in: environment)
        } catch let error as ArgumentError {
            return .usageError(error.message, usage: MakeArguments.usage)
        } catch let failure as Failure {
            return .failure(failure.message, stdout: failure.stdout)
        } catch {
            return .failure(Explanation.sentence(of: error, themeFile: "Theme"))
        }
    }

    /// Ends the command with nothing written; `stdout` is what was printed before.
    struct Failure: Error, Equatable {
        var message: String
        var stdout = ""
    }

    private static func make(_ arguments: MakeArguments, in environment: CommandEnvironment) async throws -> CommandResult {
        // PL-2: before anything else is read or made.
        let output = arguments.output.map(environment.url(for:))
        if let output {
            do {
                try OutputLocation.check(output, home: environment.home)
            } catch {
                throw Failure(message: error.sentence(file: output, home: environment.home))
            }
            if FileManager.default.fileExists(atPath: output.path), !arguments.force {
                throw Failure(message: "\(output.lastPathComponent) exists; add --force to replace it")
            }
        }

        let listFile = environment.url(for: arguments.list)
        guard let list = try? String(contentsOf: listFile, encoding: .utf8) else {
            throw Failure(message: "can't read the list file \"\(listFile.lastPathComponent)\"")
        }
        let presetFile = try arguments.preset.map { path throws(Failure) in try PresetFile(contentsOf: environment.url(for: path)) }
        let themePath = arguments.theme.map(environment.url(for:))
            ?? environment.home.appendingPathComponent("Documents/ProPresenter/Themes/Basic theme/Theme")
        let themeName = themePath.lastPathComponent
        let translations = try await loadTranslations(arguments, themeName: themeName, in: environment)
        let themeFile = try readCopy(of: themePath, in: environment)
        // The saved mapping replaces the built-in preset for the run's language count.
        let languageCount = arguments.translation2 == nil ? 1 : 2
        let presetNotes = try presetFile?.notes(languages: languageCount, theme: themeFile.theme, themeName: themeName) ?? []

        var job = Job(name: arguments.name ?? listFile.deletingPathExtension().lastPathComponent, list: list,
                      names: translations.names)
        job.mode = arguments.mode
        for request in arguments.entryModes {
            let option = "--mode \(request.entry)=\(MakeArguments.name(of: request.mode))"
            job.entries[try entryIndex(request.entry, of: job, option: option)].mode = request.mode
        }
        job.referenceMode = arguments.referenceMode
        job.showVerseNumbers = arguments.showVerseNumbers
        job.showTranslationName = arguments.showTranslationName
        job.referenceFollowsText = arguments.referenceFollowsText
        for color in arguments.colors {
            let index = try entryIndex(color.entry, of: job, option: "--color \(color.entry)=\(DeckPrinter.hex(color.color))")
            job.entries[index].color = color.color
        }

        // An online translation's text: only the chapters this list reads, fetched before building.
        let fetched = try await job.withText(translations.shown, typedIn: translations.typedIn, names: translations.names)
        var resources = Job.Resources(sources: fetched.sources, typedIn: fetched.typedIn, theme: themeFile.theme,
                                      measurer: environment.measurer, names: translations.names)
        if let preset = presetFile?.preset {
            if languageCount == 1 { resources.presetForOneLanguage = preset } else { resources.presetForTwoLanguages = preset }
        }
        var built = try build(job, with: resources, themeName: themeName)
        // Options that change nothing say so, one line each, after the report.
        var notes = presetNotes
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

        // The translations' copyright notices, after the entries' groups: not part of the plan,
        // and none when no entry gives slides (nothing is written then).
        let copyright: DeckGroup?
        do {
            copyright = built.deck.groups.isEmpty ? nil : try resources.attributionGroup()
        } catch {
            throw Failure(message: Explanation.sentence(of: error, themeFile: themeName))
        }

        let languages = resources.boxLanguages
        let report = DeckPrinter.report(job: job, output: built, copyright: copyright, theme: themeFile.theme,
                                        languages: languages, source: translations.typedIn, names: translations.names,
                                        installed: environment.installedVersion())
            + notes.map { $0 + "\n" }.joined()
        var deck = built.deck
        let leftOut = job.entries.count - deck.groups.count
        guard !deck.groups.isEmpty else {
            // With --print-deck the report goes to standard error, as below.
            let error = "error: nothing written: no entry of the list gives slides\n"
            return arguments.printDeck ? CommandResult(exitCode: 2, stdout: "", stderr: report + error)
                : CommandResult(exitCode: 2, stdout: report, stderr: error)
        }
        deck.groups += [copyright].compactMap { $0 }
        let exitCode: Int32 = leftOut > 0 ? 1 : 0
        guard let output else {
            return CommandResult(exitCode: exitCode, stdout: DeckPrinter.deck(deck, theme: themeFile.theme, languages: languages),
                                 stderr: report)
        }

        let data: Data
        do {
            data = try ProPresentationFile.data(for: deck, themeFile: themeFile)
        } catch {
            throw Failure(message: "nothing written: " + Explanation.sentence(of: error, themeFile: themeName), stdout: report)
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
    /// and the book names the list is read with (ours and every loaded translation's own). An
    /// online one is its index: its text is fetched per job.
    private struct Translations {
        var shown: [any VerseSource]
        var typedIn: any VerseSource
        var names: BookNames
    }

    /// Loads each translation the options name once. An unknown one ends the run; a new option
    /// names itself in the error (`--translation`'s words are as they were before there were two).
    private static func loadTranslations(_ arguments: MakeArguments, themeName: String,
                                         in environment: CommandEnvironment) async throws -> Translations {
        let options: [(option: String, id: String?)] = [
            ("--translation", arguments.translation), ("--translation2", arguments.translation2), ("--typed-in", arguments.typedIn),
        ]
        let online = OnlineServices(environment)
        var loaded: [String: any VerseSource] = [:]
        var order: [String] = []
        for case let (option, id?) in options where loaded[id] == nil {
            do {
                loaded[id] = try await translation(id, online: online, in: environment)
                order.append(id)
            } catch {
                var problem = Explanation.sentence(of: error, themeFile: themeName)
                if case BundledTranslations.LoadError.noResourceBundle = error {
                    problem += "; keep the .bundle folders next to slides-cli"
                }
                throw Failure(message: option == "--translation" ? problem : "\(option): \(problem)")
            }
        }
        // Only now: the standard names need the resources a load has just found.
        let names = order.reduce(BookNames.standard) { $0.adding(loaded[$1]!) }
        let shown = [arguments.translation] + (arguments.translation2.map { [$0] } ?? [])
        return Translations(shown: shown.map { loaded[$0]! }, typedIn: loaded[arguments.typedIn ?? arguments.translation]!,
                            names: names)
    }

    /// An argument with a `/`, or ending in `.rvbible` or `.json`, is a path; anything else is a
    /// bundled ID (no bundled ID has either).
    static func isPath(_ argument: String) -> Bool {
        let lowercased = argument.lowercased()
        return argument.contains("/") || lowercased.hasSuffix(".rvbible") || lowercased.hasSuffix(".json")
    }

    /// An online translation by its ID, `<service>:<id>` with a service of the environment's
    /// providers (asked first, so `youversion:143` is never taken for a bundled ID or a path); a bundled
    /// translation by its ID; an installed ProPresenter Bible by its path, read through a copy in
    /// a new temporary folder (removed afterwards), numbered as its language suggests; any other
    /// path, the app's own translation file, read with the import's checks.
    private static func translation(_ argument: String, online: OnlineServices,
                                    in environment: CommandEnvironment) async throws -> any VerseSource {
        if let translation = try await online.translation(argument) { return translation }
        guard isPath(argument) else { return try BundledTranslations.load(argument) }
        let file = environment.url(for: argument)
        guard file.pathExtension.lowercased() == "rvbible" else { return try TranslationImport.translationFile(at: file) }
        let cache = try environment.makeTemporaryFolder()
        defer { try? FileManager.default.removeItem(at: cache) }
        return try RVBibleReader.read(installed: file, cacheFolder: cache).data
    }

    /// The theme read from a copy in a new temporary folder, which is removed afterwards: the
    /// original is only ever read, by the copy.
    private static func readCopy(of theme: URL, in environment: CommandEnvironment) throws -> ProThemeFile {
        let folder = try environment.makeTemporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        do {
            return try ProThemeFile.readCopy(of: theme, into: folder)
        } catch {
            throw Failure(message: error.sentence(themeFile: theme.lastPathComponent))
        }
    }

    /// The job's build; a theme that can't take the deck is a failure that names the theme file.
    private static func build(_ job: Job, with resources: Job.Resources, themeName: String) throws -> Job.Output {
        do {
            return try job.build(with: resources)
        } catch {
            throw Failure(message: Explanation.sentence(of: error, themeFile: themeName))
        }
    }

    /// Sets the decision of a `--break`, `--join` or `--alone` on its verses of its entry, which the
    /// first build planned. A verse another of the three options already named is an error.
    /// Returns a note for a `--break` or `--join` at the entry's first verse, where it changes nothing.
    static func apply(_ request: MakeArguments.Break, to job: inout Job,
                      results: [ListEntry.ID: Job.EntryResult]) throws -> [String] {
        let option = "\(request.option) \(request.entry)=" + request.verses.map(written).joined(separator: ",")
        let index = try entryIndex(request.entry, of: job, option: option)
        let entry = job.entries[index]
        let named = "entry \(request.entry) \"\(entry.text)\""
        guard case .planned(let passage) = results[entry.id] else {
            throw Failure(message: "\(option): \(named) gives no slides, so it has no verse to break at")
        }
        var notes: [String] = []
        for verse in request.verses {
            guard let unitID = passage.unitID(chapter: verse.chapter, verse: verse.verse) else {
                // Without its chapter, a verse is only found in an entry within one chapter.
                let chapters = passage.units.compactMap { $0.verses.first?.first?.location }
                let candidates = chapters.filter { $0.verse == verse.verse }.map(\.chapter)
                if verse.chapter == nil, let chapter = candidates.first, Set(chapters.map(\.chapter)).count > 1 {
                    throw Failure(message: "\(option): \(named) spans chapters; "
                        + "write the verse with its chapter, as \(chapter):\(verse.verse)")
                }
                throw Failure(message: "\(option): \(named) has no verse \(self.written(verse))")
            }
            if let earlier = job.entries[index].overrides[unitID], earlier != request.decision {
                let other = MakeArguments.Break(entry: request.entry, verses: [], decision: earlier).option
                throw Failure(message: "\(option): verse \(self.written(verse)) of \(named) is also given to \(other)")
            }
            if unitID == passage.units.first?.id {
                switch request.decision {
                case .newSlide:
                    notes.append("note: \(option): verse \(self.written(verse)) is the first verse of \(named), "
                        + "which starts a slide anyway")
                case .joinPrevious:
                    notes.append("note: \(option): verse \(self.written(verse)) is the first verse of \(named), "
                        + "which has no slide before it to join")
                case .alone:
                    break
                }
            }
            job.entries[index].overrides[unitID] = request.decision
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
}
