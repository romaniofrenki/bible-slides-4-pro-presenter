import CoreGraphics
import Foundation
import SlidesCore
import TestSupport
import Testing

// Made-up texts only: verse v of chapter c is `<tag> c:v`, never Bible text.

/// Verses 1...last, `"<tag> c:v"` each, after the title (or nil), with `gaps` left out.
private func chapter(_ tag: String, _ number: Int, last: Int, title: String? = nil, gaps: Set<Int> = []) -> [String?] {
    [title] + (1...last).map { gaps.contains($0) ? nil : "\(tag) \(number):\($0)" }
}

/// In the `rsc` scheme: John 1–4 (20 verses, 2:5 missing), Psalms 1–3 of 9 verses, Psalm 2 titled.
/// Its Psalm 3:1 is the `eng` scheme's 3:0, the title.
private let one = TranslationData(
    info: TranslationInfo(id: "one", name: "Один", shortName: "О", language: "ru",
                          numbering: Numbering(scheme: "rsc", corrections: [])),
    books: [
        .init(code: "PSA", name: "Псалом", chapters: [
            chapter("Пс", 1, last: 9), chapter("Пс", 2, last: 9, title: "Заглавие."), chapter("Пс", 3, last: 9),
        ]),
        .init(code: "JHN", name: "Иоанна", chapters: (1...4).map { chapter("И", $0, last: 20, gaps: $0 == 2 ? [5] : []) }),
    ])

/// In the `eng` scheme: John 1–4 (20 verses), Psalms 1–3, Psalms 2 and 3 titled and Psalm 3 of 8 verses.
private let eng = TranslationData(
    info: TranslationInfo(id: "eng", name: "Two", shortName: "T", language: "en",
                          numbering: Numbering(scheme: "eng", corrections: [])),
    books: [
        .init(code: "PSA", name: "Psalm", chapters: [
            chapter("Ps", 1, last: 9), chapter("Ps", 2, last: 9, title: "Title."),
            chapter("Ps", 3, last: 8, title: "Title."),
        ]),
        .init(code: "JHN", name: "John", chapters: (1...4).map { chapter("J", $0, last: 20) }),
    ])

/// Every fetch asked, in the order asked.
private actor FetchLog {
    private(set) var fetches: [(id: String, locations: Set<VerseLocation>)] = []

    func record(_ id: String, _ locations: Set<VerseLocation>) {
        fetches.append((id, locations))
    }

    func locations(of id: String) -> [Set<VerseLocation>] {
        fetches.filter { $0.id == id }.map(\.locations)
    }
}

/// An online translation's stand-in: `whole`'s books and counts, no text, and on a fetch a source
/// holding only the verses asked (stricter than the chapters a real one fetches).
private struct Fetching: FetchingVerseSource {
    let whole: TranslationData
    let log: FetchLog
    var failure: (any Error)?
    /// When set, the fetch waits a moment, then says whether it was cancelled.
    var cancelled: AsyncStream<Bool>.Continuation?

    var translation: TranslationInfo { whole.info }
    func bookName(_ book: Book) -> String? { whole.bookName(book) }
    func verseCounts(in book: Book) -> [Int] { whole.verseCounts(in: book) }
    func text(at location: VerseLocation) -> String? { nil }

    func withText(of locations: Set<VerseLocation>) async throws -> any VerseSource {
        await log.record(whole.info.id, locations)
        if let cancelled {
            try? await Task.sleep(for: .milliseconds(100))
            cancelled.yield(Task.isCancelled)
            cancelled.finish()
        }
        if let failure { throw failure }
        return Fetched(whole: whole, kept: locations)
    }
}

private struct Fetched: VerseSource {
    let whole: TranslationData
    let kept: Set<VerseLocation>

    var translation: TranslationInfo { whole.info }
    func bookName(_ book: Book) -> String? { whole.bookName(book) }
    func verseCounts(in book: Book) -> [Int] { whole.verseCounts(in: book) }
    func text(at location: VerseLocation) -> String? { kept.contains(location) ? whole.text(at: location) : nil }
}

private struct Offline: ExplainedError, TransientError {
    func sentence(themeFile: String) -> String { "the service can't be reached" }
}

private func at(_ code: String, _ chapter: Int, _ verses: ClosedRange<Int>) -> Set<VerseLocation> {
    Set(verses.map { VerseLocation(book: Book(code: code)!, chapter: chapter, verse: $0) })
}

private func job(_ texts: [String]) -> Job {
    Job(name: "Service", entries: texts.map { ListEntry(text: $0) })
}

/// The verses each fetch was asked for, after `withText` over the list.
private func asked(_ texts: [String], shown: [TranslationData] = [one], typedIn: TranslationData? = nil)
    async throws -> [String: [Set<VerseLocation>]] {
    let log = FetchLog()
    _ = try await job(texts).withText(shown.map { Fetching(whole: $0, log: log) },
                                      typedIn: typedIn.map { Fetching(whole: $0, log: log) }, names: .standard)
    var result: [String: [Set<VerseLocation>]] = [:]
    for id in ["one", "eng"] {
        let locations = await log.locations(of: id)
        if !locations.isEmpty { result[id] = locations }
    }
    return result
}

// MARK: - Building

private func box(_ name: String) -> Box {
    Box(id: "id-" + name, name: name, frame: CGRect(x: 0, y: 0, width: 100, height: 100),
        style: BoxStyle(fontName: "Fake", fontSize: 10))
}

private let theme = Theme(layouts: [
    Layout(id: "regular", name: "BibleVerses Regular", size: CGSize(width: 1920, height: 1080),
           boxes: ["bibleVerse", "Reference"].map(box)),
    Layout(id: "double", name: "BibleVerses Double Lang", size: CGSize(width: 1920, height: 1080),
           boxes: ["bibleVerse_main", "reference_main", "bibleVerse_de", "reference_de"].map(box)),
])

private let measurer = FakeMeasurer(charactersPerLine: 10, linesPerBox: 2, perBoxName: [
    "Reference": (100, 1), "reference_main": (100, 1), "reference_de": (100, 1),
])

private func build(_ job: Job, _ sources: [any VerseSource], typedIn: (any VerseSource)?) throws -> Job.Output {
    try job.build(with: Job.Resources(sources: sources, typedIn: typedIn, theme: theme, measurer: measurer))
}

/// Every case at once: one verse, ranges, a whole chapter, across chapters, Psalm titles, a missing
/// verse, a missing chapter, a range over a gap, and a line that isn't a reference.
private let mixed = ["Ин 3:16", "Ин 3:16-18", "Ин 3:18-20", "Ин 3", "Ин 3:19-4:2", "Пс 2", "Пс 3:1-2", "Пс 3",
                     "Ин 2:5", "Ин 2:4-6", "Ин 9:1", "Ин 3:99", "просто слова"]

struct JobWithTextTests {
    // MARK: - The verses asked for

    @Test func oneVerse() async throws {
        #expect(try await asked(["Ин 3:16"]) == ["one": [at("JHN", 3, 16...16)]])
    }

    @Test func aRange() async throws {
        #expect(try await asked(["Ин 3:16-18"]) == ["one": [at("JHN", 3, 16...18)]])
    }

    @Test func aRangeToTheChaptersEnd() async throws {
        #expect(try await asked(["Ин 3:18-20"]) == ["one": [at("JHN", 3, 18...20)]])
    }

    @Test func aWholeChapterWithItsTitlePlace() async throws {
        #expect(try await asked(["Ин 3"]) == ["one": [at("JHN", 3, 0...20)]])
    }

    @Test func aRangeAcrossChapters() async throws {
        #expect(try await asked(["Ин 3:19-4:2"]) == ["one": [at("JHN", 3, 19...20).union(at("JHN", 4, 0...2))]])
    }

    @Test func aPsalmsTitle() async throws {
        #expect(try await asked(["Пс 2"]) == ["one": [at("PSA", 2, 0...9)]])
    }

    @Test func aMissingVerseIsAskedForToo() async throws {
        #expect(try await asked(["Ин 2:5"]) == ["one": [at("JHN", 2, 5...5)]])
    }

    @Test func versesBeyondTheIndexAreNotAskedFor() async throws {
        #expect(try await asked(["Ин 3:99", "Ин 9:1", "просто слова"]) == ["one": [[]]])
    }

    @Test func entriesTogetherAreOneFetch() async throws {
        #expect(try await asked(["Ин 3:16", "Ин 4:1"]) == ["one": [at("JHN", 3, 16...16).union(at("JHN", 4, 1...1))]])
    }

    @Test func aReferenceMappedIntoAnotherScheme() async throws {
        // The rsc Psalm 3:1–2 is the eng Psalm 3:0–1: the title and the first verse.
        #expect(try await asked(["Пс 3:1-2"], shown: [one, eng]) ==
            ["one": [at("PSA", 3, 1...2)], "eng": [at("PSA", 3, 0...1)]])
    }

    @Test func aTypedInTranslationThatIsNotShown() async throws {
        #expect(try await asked(["Пс 3:1-2"], shown: [eng], typedIn: one) ==
            ["one": [at("PSA", 3, 1...2)], "eng": [at("PSA", 3, 0...1)]])
    }

    @Test func aTranslationShownAndTypedInIsFetchedOnceForBoth() async throws {
        // Typed in eng, shown second: one fetch of eng for what is read in it as typed in and as shown.
        #expect(try await asked(["Пс 3:1-2"], shown: [one, eng], typedIn: eng) ==
            ["one": [at("PSA", 3, 2...3)], "eng": [at("PSA", 3, 1...2)]])
    }

    // MARK: - What comes back

    @Test func fetchedSourcesReplaceTheirsInBothPlaces() async throws {
        let log = FetchLog()
        let shown = Fetching(whole: one, log: log)
        let result = try await job(["Ин 3:16"]).withText([shown], typedIn: shown, names: .standard)
        let location = VerseLocation(book: Book(code: "JHN")!, chapter: 3, verse: 16)
        #expect(result.sources.map { $0.text(at: location) } == ["И 3:16"])
        #expect(result.typedIn?.text(at: location) == "И 3:16")
        #expect(await log.fetches.count == 1)
    }

    @Test func sourcesThatDontFetchComeBackAsTheyWere() async throws {
        let log = FetchLog()
        let result = try await job(["Пс 3:1-2"]).withText([Fetching(whole: one, log: log), eng], typedIn: eng,
                                                          names: .standard)
        #expect(result.sources.first is Fetched)
        #expect(result.sources.last as? TranslationData == eng)
        #expect(result.typedIn as? TranslationData == eng)
        #expect(await log.locations(of: "one") == [at("PSA", 3, 2...3)])
    }

    @Test func noTypedInStaysNone() async throws {
        let log = FetchLog()
        let result = try await job(["Ин 3:16"]).withText([Fetching(whole: one, log: log)], typedIn: nil,
                                                         names: .standard)
        #expect(result.typedIn == nil)
        #expect(result.sources.first is Fetched)
        #expect(await log.locations(of: "one") == [at("JHN", 3, 16...16)])
    }

    @Test func noSourcesFetchNothing() async throws {
        let result = try await job(["Ин 3:16"]).withText([], typedIn: nil, names: .standard)
        #expect(result.sources.isEmpty)
        #expect(result.typedIn == nil)
    }

    // MARK: - Failures

    @Test func aFailedFetchNamesItsTranslation() async throws {
        let log = FetchLog()
        let failing = Fetching(whole: eng, log: log, failure: Offline())
        do {
            _ = try await job(["Ин 3:16"]).withText([Fetching(whole: one, log: log), failing], typedIn: nil,
                                                    names: .standard)
            Issue.record("expected a failure")
        } catch let error as TextFetchError {
            #expect(error.translationID == "eng")
            #expect(Explanation.sentence(of: error, themeFile: "T") == "the service can't be reached")
            #expect(Explanation.isTransient(error))
        }
    }

    @Test func theFirstFailingSourceInOrderIsTheOneNamed() async throws {
        let log = FetchLog()
        do {
            _ = try await job(["Ин 3:16"]).withText([Fetching(whole: one, log: log, failure: Offline()),
                                                     Fetching(whole: eng, log: log, failure: Offline())],
                                                    typedIn: nil, names: .standard)
            Issue.record("expected a failure")
        } catch let error as TextFetchError {
            #expect(error.translationID == "one")
        }
    }

    @Test func theOtherFetchesAreNotCancelled() async throws {
        let log = FetchLog()
        let (stream, continuation) = AsyncStream<Bool>.makeStream()
        let slow = Fetching(whole: eng, log: log, cancelled: continuation)
        await #expect(throws: TextFetchError.self) {
            _ = try await job(["Ин 3:16"]).withText([Fetching(whole: one, log: log, failure: Offline()), slow],
                                                    typedIn: nil, names: .standard)
        }
        var iterator = stream.makeAsyncIterator()
        #expect(await iterator.next() == false)
    }

    // MARK: - The job built over the result

    @Test(arguments: [
        (["one"], nil),
        (["one", "eng"], nil),
        (["one", "eng"], "eng"),
        (["eng", "one"], nil),
        (["eng"], "one"),
    ] as [([String], String?)])
    func aJobBuiltOverTheFetchedTextIsTheJobBuiltOverTheWhole(shownIDs: [String], typedInID: String?) async throws {
        let byID = ["one": one, "eng": eng]
        let shown = shownIDs.map { byID[$0]! }
        let typedIn = typedInID.map { byID[$0]! }
        let job = job(mixed)
        let log = FetchLog()
        let fetched = try await job.withText(shown.map { Fetching(whole: $0, log: log) },
                                             typedIn: typedIn.map { Fetching(whole: $0, log: log) }, names: .standard)
        let expected = try build(job, shown, typedIn: typedIn)
        #expect(try build(job, fetched.sources, typedIn: fetched.typedIn) == expected)
        #expect(!expected.deck.groups.isEmpty)
    }
}
