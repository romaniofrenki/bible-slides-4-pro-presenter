import Foundation
@testable import OnlineSources
import SlidesCore
import Testing
import TestSupport

private func at(_ code: String, _ chapter: Int, _ verse: Int) -> VerseLocation {
    VerseLocation(book: Book(code: code)!, chapter: chapter, verse: verse)
}

private let gen = Book(code: "GEN")!
private let psa = Book(code: "PSA")!
private let sa1 = Book(code: "1SA")!
private let exo = Book(code: "EXO")!

/// The made-up Bible loaded over a fake transport; its index has verse counts when `verseCounts`.
private func loaded(verseCounts: Bool) async throws -> (OnlineTranslation, FakeTransport) {
    let transport = FakeTransport()
    PlainJSONFixture.serve(transport, verseCounts: verseCounts)
    let library = OnlineLibrary(provider: PlainJSONProvider(), keys: MemoryKeyStore(["plain": "k"]),
                                transport: transport, sleep: { _ in })
    return (try await library.load(OnlineFixtureBible.id, numbering: nil), transport)
}

/// The chapter paths sent, in order.
private func chaptersSent(_ transport: FakeTransport) -> [String] {
    transport.requests.map(\.url!.path).filter { $0.contains("/chapters/") }
}

@Suite struct OnlineTranslationTests {
    @Test func namesAndCountsComeFromTheIndex() async throws {
        let (translation, _) = try await loaded(verseCounts: true)
        #expect(translation.bookName(gen) == "Orvane")
        #expect(translation.verseCounts(in: gen) == [5, 3])
        #expect(translation.verseCounts(in: psa) == [4, 30])
        #expect(translation.verseCounts(in: sa1) == [4])
        #expect(translation.bookName(exo) == nil)
        #expect(translation.verseCounts(in: exo) == [])
    }

    @Test func aChapterWhoseCountTheIndexLacksCounts300() async throws {
        let (translation, _) = try await loaded(verseCounts: false)
        #expect(OnlineTranslation.unknownVerseCount == 300)
        #expect(translation.verseCounts(in: gen) == [300, 300])
        #expect(translation.verseCounts(in: sa1) == [300])
    }

    @Test func itHasNoTextAndFetchesNothingUntilAsked() async throws {
        let (translation, transport) = try await loaded(verseCounts: true)
        #expect(translation.text(at: at("GEN", 1, 1)) == nil)
        #expect(translation.text(at: OnlineFixtureBible.psalmTitle) == nil)
        #expect(chaptersSent(transport).isEmpty)
    }

    @Test func hasVerseAnswersFromTheIndex() async throws {
        let (counted, _) = try await loaded(verseCounts: true)
        #expect(counted.hasVerse(at: at("GEN", 1, 1)))
        #expect(counted.hasVerse(at: at("GEN", 1, 5)))
        #expect(!counted.hasVerse(at: at("GEN", 1, 6)))
        #expect(!counted.hasVerse(at: at("GEN", 1, 0)))
        #expect(!counted.hasVerse(at: at("GEN", 3, 1)))
        #expect(!counted.hasVerse(at: at("EXO", 1, 1)))
        let (countless, _) = try await loaded(verseCounts: false)
        #expect(countless.hasVerse(at: at("GEN", 2, 300)))
        #expect(!countless.hasVerse(at: at("GEN", 2, 301)))
    }

    @Test(arguments: [true, false])
    func withTextGivesEveryVerseTheTitleAndNilForAMissingVerse(verseCounts: Bool) async throws {
        let (translation, _) = try await loaded(verseCounts: verseCounts)
        let fetched = try await translation.withText(of: OnlineFixtureBible.locations)
        for location in OnlineFixtureBible.locations {
            #expect(fetched.text(at: location) == OnlineFixtureBible.text(at: location), "\(location)")
        }
        #expect(fetched.text(at: OnlineFixtureBible.psalmTitle) != nil)
        #expect(fetched.text(at: OnlineFixtureBible.missingVerse) == nil)
        for book in OnlineFixtureBible.books {
            #expect(fetched.verseCounts(in: book.book) == book.verseCounts)
        }
    }

    @Test func theFetchedSourceAnswersAsTheLoadedOneElsewhere() async throws {
        let (translation, _) = try await loaded(verseCounts: true)
        let fetched = try await translation.withText(of: [at("GEN", 1, 1)])
        #expect(fetched.translation == translation.translation)
        #expect(fetched.bookName(psa) == "Tehvel")
        #expect(fetched.bookName(exo) == nil)
        #expect(fetched.verseCounts(in: exo) == [])
    }

    @Test func onlyTheChaptersTouchedAreFetchedEachOnce() async throws {
        let (translation, transport) = try await loaded(verseCounts: true)
        _ = try await translation.withText(of: [at("GEN", 1, 1), at("GEN", 1, 2), at("PSA", 2, 5), at("PSA", 2, 0)])
        #expect(Set(chaptersSent(transport)) == [PlainJSONFixture.chapterPath("GEN", 1), PlainJSONFixture.chapterPath("PSA", 2)])
        #expect(chaptersSent(transport).count == 2)
    }

    @Test func chaptersWithoutTextKeepTheIndexsCounts() async throws {
        let (translation, _) = try await loaded(verseCounts: true)
        let fetched = try await translation.withText(of: [at("GEN", 1, 1)])
        #expect(fetched.verseCounts(in: gen) == [5, 3])
        #expect(fetched.verseCounts(in: psa) == [4, 30])
        #expect(fetched.text(at: at("GEN", 2, 1)) == nil)
        #expect(fetched.text(at: at("GEN", 1, 5)) == OnlineFixtureBible.text(at: at("GEN", 1, 5)))
    }

    @Test func whereTheIndexHasNoCountsAFetchedChapterCountsToItsLastVerseAndAnUnfetchedOneIs0() async throws {
        let (translation, _) = try await loaded(verseCounts: false)
        let fetched = try await translation.withText(of: [at("GEN", 1, 1), at("1SA", 1, 2)])
        #expect(fetched.verseCounts(in: gen) == [5, 0])
        #expect(fetched.verseCounts(in: sa1) == [4])
        #expect(fetched.verseCounts(in: psa) == [0, 0])
    }

    @Test func versesPastTheIndexsCountAreLeftOut() async throws {
        let (translation, transport) = try await loaded(verseCounts: true)
        transport.answer(PlainJSONFixture.chapterPath("GEN", 2), body: PlainJSONFixture.chapter([1: "a", 3: "c", 4: "d"]))
        let fetched = try await translation.withText(of: [at("GEN", 2, 1)])
        #expect(fetched.verseCounts(in: gen) == [5, 3])
        #expect(fetched.text(at: at("GEN", 2, 3)) == "c")
        #expect(fetched.text(at: at("GEN", 2, 4)) == nil)
    }

    @Test func placesOutsideTheIndexAreIgnored() async throws {
        let (translation, transport) = try await loaded(verseCounts: true)
        let fetched = try await translation.withText(of: [at("EXO", 1, 1), at("GEN", 9, 1), at("GEN", 0, 1)])
        #expect(chaptersSent(transport).isEmpty)
        #expect(fetched.verseCounts(in: gen) == [5, 3])
    }

    @Test func aChapterThatFailsFailsTheFetchWithItsError() async throws {
        let (translation, transport) = try await loaded(verseCounts: true)
        transport.answer(PlainJSONFixture.chapterPath("PSA", 1), status: 403)
        await #expect(throws: OnlineError.notAvailable(service: "Plain", translation: "Made-up Version")) {
            _ = try await translation.withText(of: [at("GEN", 1, 1), at("PSA", 1, 1)])
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func theChaptersAreFetchedInParallel() async throws {
        let (translation, transport) = try await loaded(verseCounts: true)
        let paths = [("GEN", 1), ("GEN", 2), ("PSA", 1)].map { PlainJSONFixture.chapterPath($0, $1) }
        paths.forEach(transport.hold)
        let fetch = Task { try await translation.withText(of: [at("GEN", 1, 1), at("GEN", 2, 1), at("PSA", 1, 1)]) }
        await transport.untilOpen(3)
        paths.forEach(transport.release)
        _ = try await fetch.value
        #expect(transport.mostAtOnce == 3)
    }
}
