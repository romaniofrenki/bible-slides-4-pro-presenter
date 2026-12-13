import Foundation
import OnlineSources
import ProPresenterFormat
@testable import SlidesCLI
import SlidesCore
import Testing
import TestSupport

/// `slides-cli make` with an online translation and `slides-cli online`, in-process, over the
/// sandbox's `FakeTransport` serving the made-up Bible (`OnlineFixtureBible`, translation `7`) in
/// the dialect of `PlainJSONProvider`, the sandbox's only provider: the command runs whatever
/// providers its environment gives. No test reaches the network; the key is a made-up one in the
/// command's own variables, never the process's.
@Suite("make and online, an online translation")
struct OnlineCommandTests {
    private static let key = "made-up-key"
    private static let notice = OnlineFixtureBible.listing.attribution!
    private let target = ProPresenterVersion.target.description

    /// A sandbox whose network serves the made-up Bible and whose variables hold `variables`.
    private func sandbox(_ list: String, variables: [String: String] = ["PLAIN_API_KEY": key]) throws -> Sandbox {
        let sandbox = try Sandbox(list: list)
        PlainJSONFixture.serve(sandbox.transport)
        sandbox.variables = variables
        return sandbox
    }

    /// The made-up text of a verse of Orvane (Genesis) 1.
    private func orvane(_ verse: Int) -> String {
        OnlineFixtureBible.text(at: VerseLocation(book: Book(code: "GEN")!, chapter: 1, verse: verse))!
    }

    /// The chapters the command asked the service for, in order.
    private func chapters(_ sandbox: Sandbox) -> [String] {
        sandbox.transport.requests.compactMap(\.url?.path).filter { $0.contains("/chapters/") }
    }

    // MARK: - make

    @Test func anOnlineTranslationIsFetchedAndTheDeckEndsWithItsCopyrightSlide() async throws {
        let sandbox = try sandbox("Genesis 1:1")
        defer { sandbox.remove() }

        let result = await sandbox.make(["--print-deck", "--translation", "plain:7"])

        #expect(result.exitCode == 0, "\(result.stderr)")
        #expect(result.stdout.contains("## Orvane 1:1  #1E88E5\n- Orvane 1:1\n"), "\(result.stdout)")
        #expect(result.stdout.contains("    bibleVerse: ⁽¹⁾\(orvane(1)) (1 line)\n"), "\(result.stdout)")
        #expect(result.stdout.hasSuffix("""
            ## © MUV  #808080
            - ©
                Reference:  (0 lines)
                bibleVerse: \(Self.notice) (2 lines)

            """), "\(result.stdout)")
        #expect(result.stderr == """
            writes for ProPresenter \(target); installed: the same
            1. Genesis 1:1 → Orvane 1:1, 1 slide
            copyright → © MUV, 1 slide

            """)
    }

    @Test func onlyTheChaptersTheListReadsAreFetched() async throws {
        let sandbox = try sandbox("Genesis 1:2-3; Psalm 1")
        defer { sandbox.remove() }

        let result = await sandbox.make(["--print-deck", "--translation", "plain:7"])

        #expect(result.exitCode == 0, "\(result.stderr)")
        #expect(chapters(sandbox).sorted() == [PlainJSONFixture.chapterPath("GEN", 1), PlainJSONFixture.chapterPath("PSA", 1)])
    }

    @Test func theWrittenFileHoldsTheCopyrightGroupAndTheSummaryCountsIt() async throws {
        let sandbox = try sandbox("Genesis 1:1")
        defer { sandbox.remove() }

        let result = await sandbox.make(["-o", sandbox.outFile.path, "--translation", "plain:7"])

        #expect(result.exitCode == 0, "\(result.stderr)")
        #expect(result.stdout.hasSuffix("copyright → © MUV, 1 slide\nwrote Sunday.pro: 2 groups, 2 slides\n"), "\(result.stdout)")
        #expect(FileManager.default.fileExists(atPath: sandbox.outFile.path))
    }

    /// A notice too long for one line is split over slides, each flagged under the `copyright →` line.
    @Test func aSplitCopyrightNoticeIsFlaggedUnderItsLine() async throws {
        let sandbox = try sandbox("Genesis 1:1")
        defer { sandbox.remove() }
        let oneLine = FakeMeasurer(charactersPerLine: 20, linesPerBox: 1, perBoxName: ["Reference": (40, 1)])

        let result = await sandbox.make(["--print-deck", "--translation", "plain:7"], measurer: oneLine)

        #expect(result.stderr.hasSuffix("""
            copyright → © MUV, 2 slides
               slide 1 "©": bibleVerse split
               slide 2 "©": bibleVerse split

            """), "\(result.stderr)")
    }

    /// No entry gives slides, so no copyright group is written and the report doesn't list one.
    @Test func aListThatGivesNoSlidesReportsNoCopyrightGroup() async throws {
        let sandbox = try sandbox("Нечто 1:1")
        defer { sandbox.remove() }

        let result = await sandbox.make(["-o", sandbox.outFile.path, "--translation", "plain:7"])

        #expect(result == CommandResult(exitCode: 2, stdout: """
            writes for ProPresenter \(target); installed: the same
            1. Нечто 1:1 → not read: no book called "Нечто"

            """, stderr: "error: nothing written: no entry of the list gives slides\n"))
    }

    @Test func theKeyComesFromTheCommandsVariablesUnderEitherName() async throws {
        for name in ["PLAIN_API_KEY", "PLAIN_API"] {
            let sandbox = try sandbox("Genesis 1:1", variables: [name: Self.key])
            defer { sandbox.remove() }

            let result = await sandbox.make(["--print-deck", "--translation", "plain:7"])

            #expect(result.exitCode == 0, "\(name): \(result.stderr)")
            #expect(!sandbox.transport.requests.isEmpty)
            #expect(sandbox.transport.requests.allSatisfy { $0.value(forHTTPHeaderField: "Authorization") == "Bearer \(Self.key)" })
        }
    }

    @Test func anOnlineSecondLanguageAfterABundledFirst() async throws {
        let sandbox = try sandbox("Быт 1:1")
        defer { sandbox.remove() }

        let result = await sandbox.make(["--print-deck", "--translation", "russyn", "--translation2", "plain:7"])

        #expect(result.exitCode == 0, "\(result.stderr)")
        #expect(result.stdout.contains("bibleVerse_de (language 2): ⁽¹⁾\(orvane(1)) "), "\(result.stdout)")
        // The bundled Synodal has no notice: its side of the copyright slide is empty.
        #expect(result.stdout.contains("## © MUV  #808080\n- ©\n    bibleVerse_main (language 1):  (0 lines)\n"), "\(result.stdout)")
        #expect(result.stdout.contains("    bibleVerse_de (language 2): \(Self.notice) (2 lines)\n"), "\(result.stdout)")
        #expect(chapters(sandbox) == [PlainJSONFixture.chapterPath("GEN", 1)])
    }

    /// The typed-in translation that isn't shown is fetched too: the builder asks it whether the
    /// verses exist. It isn't shown, so the deck has no copyright slide.
    @Test func anOnlineTypedInTranslationThatIsntShownIsFetched() async throws {
        let sandbox = try sandbox("Genesis 1:1")
        defer { sandbox.remove() }

        let result = await sandbox.make(["--print-deck", "--translation", "russyn", "--typed-in", "plain:7"])

        #expect(result.exitCode == 0, "\(result.stderr)")
        #expect(result.stdout.contains("## Бытие 1:1"), "\(result.stdout)")
        #expect(!result.stdout.contains("©"))
        #expect(!result.stderr.contains("copyright"))
        #expect(chapters(sandbox) == [PlainJSONFixture.chapterPath("GEN", 1)])
    }

    /// Only a known service's prefix makes an online ID; any other is a bundled ID, as before.
    @Test func anUnknownServicePrefixIsABundledID() async throws {
        let sandbox = try sandbox("Genesis 1:1")
        defer { sandbox.remove() }

        let result = await sandbox.make(["--print-deck", "--translation", "nowhere:7"])

        #expect(result.stderr.hasPrefix("error: no bundled translation \"nowhere:7\""), "\(result.stderr)")
        #expect(sandbox.transport.requests.isEmpty)
    }

    // MARK: - Failures

    enum Problem: String, CaseIterable, Sendable {
        case noKey, badKey, offline, notAvailable, rateLimited, rateLimitedChapter
    }

    /// Each failure ends the run with its sentence and the unknown translation's exit code, with
    /// nothing written; a second language's names its option.
    @Test(arguments: Problem.allCases, ["--translation", "--translation2"])
    func eachFailureEndsTheRunWithItsSentence(problem: Problem, option: String) async throws {
        let sandbox = try sandbox("Genesis 1:1")
        defer { sandbox.remove() }
        var id = "plain:7"
        // Load reads the index whichever way it finds the translation's listing.
        let index = PlainJSONFixture.indexPath
        let sentence: String
        switch problem {
        case .noKey:
            sandbox.variables = [:]
            sentence = "no API key for Plain: set PLAIN_API_KEY"
        case .badKey:
            sandbox.transport.answer(index, status: 401)
            sentence = "Plain doesn't accept this API key"
        case .offline:
            sandbox.transport.fail(index, with: URLError(.notConnectedToInternet))
            sentence = "can't reach Plain: check the internet connection"
        case .notAvailable:
            id = "plain:99"
            sentence = "\"99\" isn't available to this Plain API key"
        case .rateLimited:
            sandbox.transport.answer(index, status: 429)
            sentence = "Plain is asking the app to slow down: try again in a minute"
        case .rateLimitedChapter:
            sandbox.transport.answer(PlainJSONFixture.chapterPath("GEN", 1), status: 429)
            sentence = "Plain is asking the app to slow down: try again in a minute"
        }
        let languages = option == "--translation" ? ["--translation", id] : ["--translation", "russyn", "--translation2", id]

        let result = await sandbox.make(["-o", sandbox.outFile.path] + languages)

        // A failed fetch happens after every load: it names no option.
        let named = option == "--translation2" && problem != .rateLimitedChapter ? "--translation2: " : ""
        #expect(result == CommandResult(exitCode: 2, stdout: "", stderr: "error: \(named)\(sentence)\n"))
        #expect(!FileManager.default.fileExists(atPath: sandbox.outFile.path))
        if problem == .noKey { #expect(sandbox.transport.requests.isEmpty) }
    }

    /// The tool on this Mac runs the app's providers, reads the key from the process's variables
    /// and sends through URLSession, whose guard refuses inside this test process.
    @Test func theLiveEnvironmentRunsTheAppsProvidersOverTheProcesssVariablesAndTheNetwork() {
        let live = CommandEnvironment.live
        #expect(live.providers.map(\.service) == OnlineProviders.all.map(\.service))
        #expect(live.variables == ProcessInfo.processInfo.environment)
        #expect(live.transport is URLSessionTransport)
    }

    /// Every provider the environment gives is listed, service by service.
    @Test func onlineListsEveryProviderTheEnvironmentGives() async throws {
        let sandbox = try sandbox("", variables: ["PLAIN_API_KEY": Self.key, "OTHER_API_KEY": Self.key])
        defer { sandbox.remove() }
        sandbox.providers.append(PlainJSONProvider(id: "other", name: "Other"))

        let result = await SlidesTool.run(["online"], environment: sandbox.environment())

        #expect(result.exitCode == 0, "\(result.stderr)")
        #expect(result.stdout.split(separator: "\n").map { $0.prefix { $0 != "\t" } }
            == ["plain:7", "plain:8", "plain:9", "other:7", "other:8", "other:9"])
    }

    // MARK: - online

    @Test func onlineListsTheKeysTranslationsOnePerLine() async throws {
        let sandbox = try sandbox("")
        defer { sandbox.remove() }

        let result = await SlidesTool.run(["online"], environment: sandbox.environment())

        #expect(result == CommandResult(exitCode: 0, stdout: """
            plain:7\tMUV\ten\tMade-up Version
            plain:8\tSMU\ten\tSecond Made-up
            plain:9\tTMU\ten\tThird Made-up

            """, stderr: ""))
    }

    @Test func onlineWithoutAKeySaysWhichVariableToSet() async throws {
        let sandbox = try sandbox("", variables: [:])
        defer { sandbox.remove() }

        let result = await SlidesTool.run(["online"], environment: sandbox.environment())

        #expect(result == CommandResult(exitCode: 2, stdout: "", stderr: "error: no API key for Plain: set PLAIN_API_KEY\n"))
        #expect(sandbox.transport.requests.isEmpty)
    }

    /// The variable named is the first one the key store reads, whatever the service.
    @Test func theMissingKeySentenceNamesTheStoresFirstVariable() {
        let service = OnlineService(id: "stub", name: "Stub", host: "api.example.org", needsKey: true,
                                    languages: ["en"], numberings: [:])
        #expect(OnlineServices.MissingKey(service: service).sentence(themeFile: "") == "no API key for Stub: set STUB_API_KEY")
    }

    @Test func onlineWhoseListingFailsEndsWithItsSentence() async throws {
        let sandbox = try sandbox("")
        defer { sandbox.remove() }
        sandbox.transport.fail(PlainJSONFixture.listingPath, with: URLError(.notConnectedToInternet))

        let result = await SlidesTool.run(["online"], environment: sandbox.environment())

        #expect(result == CommandResult(exitCode: 2, stdout: "",
                                        stderr: "error: can't reach Plain: check the internet connection\n"))
    }

    @Test func onlineTakesNoArguments() async throws {
        let sandbox = try sandbox("")
        defer { sandbox.remove() }

        let result = await SlidesTool.run(["online", "--all"], environment: sandbox.environment())

        #expect(result.exitCode == 2)
        #expect(result.stderr.hasPrefix("error: online takes no arguments\nusage: slides-cli online"), "\(result.stderr)")
    }

    @Test func theToolsUsageNamesOnline() async throws {
        let sandbox = try sandbox("")
        defer { sandbox.remove() }

        let result = await SlidesTool.run([], environment: sandbox.environment())

        #expect(result.stderr.contains("\nusage: slides-cli online\n"), "\(result.stderr)")
    }
}
