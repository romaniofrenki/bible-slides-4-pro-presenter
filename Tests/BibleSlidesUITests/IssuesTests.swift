@testable import BibleSlidesUI
import BibleSources
import Foundation
import SlidesCore
import Testing

/// What an issue is (E09-T03, PRV-2, IN-6): an entry that needs attention, a slide that overflows,
/// a slide with a verse without a counterpart. The count, `Next Issue`, `canGoToNextIssue` and the
/// Export sheet's `Before you save` all read the model's one list of them; a tight fit and a part
/// of a verse stay marks and are neither counted nor visited. Made-up translations only.
@MainActor
struct IssuesTests {
    let harness: Harness

    init() throws {
        harness = try Harness()
    }

    // MARK: - Fixtures

    /// John 1 whose verse 2 is as long as the fake measurer's box allows twice over (cut into parts)
    /// and whose verse 4 is missing.
    private static func translation(_ id: String, verses: [String?]) -> TranslationData {
        TranslationData(
            info: TranslationInfo(id: id, name: id, shortName: id, language: "ru",
                                  numbering: Numbering(scheme: "rsc", corrections: [])),
            books: [.init(code: "JHN", name: "Иоанна", chapters: [[nil] + verses])])
    }

    /// Language 1: every verse short (`1:1` to `1:4`); language 2 lacks verse 4.
    private func twoLanguagesWithAGap() async throws -> AppModel {
        try harness.importTranslation(Self.translation("full", verses: ["aaaaaa", "bbbbbb", "cccccc", "dddddd"]))
        try harness.importTranslation(Self.translation("gap", verses: ["aaaaaa", "bbbbbb", "cccccc", nil]))
        let model = await harness.model()
        model.setTranslations(["full", "gap"], typedIn: nil)
        return model
    }

    /// A verse of 31 characters in a box of 20: cut into parts, each fitting.
    private func modelWithACutVerse() async throws -> AppModel {
        try harness.importTranslation(Self.translation("long", verses: ["aaa bbb ccc ddd eee fff ggg hhh", "short"]))
        let model = await harness.model()
        model.setTranslations(["long"], typedIn: nil)
        return model
    }

    /// Every box that fits only just fitting.
    private struct TightMeasurer: Measurer {
        func measure(_ text: BoxText, in box: Box) throws(StylerError) -> Fit {
            var fit = try fakeMeasurer.measure(text, in: box)
            fit.tight = fit.fits
            return fit
        }
    }

    private func join(_ model: AppModel, entry: Int, units: ClosedRange<Int>) async {
        let ids = model.groups[entry].slides.flatMap(\.unitIDs)
        model.setOverrides(Dictionary(uniqueKeysWithValues: ids[units].map { ($0, BreakDecision.joinPrevious) }),
                           for: model.entries[entry].id)
        await model.settled()
    }

    // MARK: - Each kind alone

    @Test func anEntryThatNeedsAttentionIsOneIssueAtItsRow() async {
        let model = await harness.model()
        await model.read("Нечто 1:1\nИн 3:16")
        #expect(model.issues.map(\.place) == [.entry(model.entries[0].id)])
        #expect(model.issueText == "1 issue")
        #expect(model.canGoToNextIssue)
    }

    @Test func aSlideThatOverflowsIsOneIssueAtTheSlide() async {
        let model = await harness.model()
        await model.read("Ин 3:16-18")
        #expect(model.issues.isEmpty)
        await join(model, entry: 0, units: 1...2)
        #expect(model.issues.map(\.place) == [.slide(entry: model.entries[0].id, index: 0)])
        #expect(model.issues.first?.text == model.groups[0].slides[0].label)
        #expect(model.issues.first?.sentence.hasPrefix("Verse box: overflow, ") == true)
        #expect(model.issueText == "1 issue")
    }

    @Test func aVerseWithoutACounterpartIsOneIssueAtItsSlide() async throws {
        let model = try await twoLanguagesWithAGap()
        await model.read("Ин 1:1-4")
        let slides = model.groups[0].slides
        let withGap = slides.indices.filter { slides[$0].issues.contains { $0.kind == .noCounterpart } }
        #expect(!withGap.isEmpty)
        #expect(model.issues.map(\.place) == withGap.map { .slide(entry: model.entries[0].id, index: $0) })
        #expect(model.issues.allSatisfy { $0.sentence.hasSuffix("no counterpart") })
        #expect(model.issueText == "1 issue")
    }

    // MARK: - What isn't an issue

    @Test func aTightFitIsNotAnIssue() async {
        let model = await harness.model(measurer: TightMeasurer())
        await model.read("Ин 3:16-18\nИн 4:1")
        #expect(model.groups.allSatisfy { $0.slides.allSatisfy { $0.issues.contains { $0.kind == .tight } } })
        #expect(model.issues.isEmpty)
        #expect(model.issueText == nil)
        #expect(!model.hasIssues && !model.canGoToNextIssue)
        // The mark is still on the slides and the row.
        #expect(model.preview.markCounts(for: model.entries[0].id)[.tight] > 0)
    }

    @Test func aPartOfAVerseIsNotAnIssue() async throws {
        let model = try await modelWithACutVerse()
        await model.read("Ин 1:1-2")
        #expect(model.groups[0].slides.contains { $0.issues.contains { $0.kind == .split } })
        #expect(model.groups[0].slides.allSatisfy { $0.issues.allSatisfy { $0.kind == .split } })
        #expect(model.issues.isEmpty)
        #expect(model.issueText == nil)
        #expect(!model.hasIssues && !model.canGoToNextIssue)
        #expect(model.preview.markCounts(for: model.entries[0].id)[.split] > 0)
        let selection = model.selection
        model.nextIssue()
        #expect(model.selection == selection, "Next Issue goes nowhere")
    }

    // MARK: - A slide with two issues

    @Test func aSlideWithTwoIssuesIsOneStopAndOneCount() async throws {
        let model = try await twoLanguagesWithAGap()
        await model.read("Ин 1:2-4")
        await join(model, entry: 0, units: 1...2)
        let slide = try #require(model.groups[0].slides.first { $0.issues.contains { $0.kind == .noCounterpart } })
        let kinds = Set(slide.issues.map(\.kind))
        #expect(kinds.isSuperset(of: [.overflow, .noCounterpart]), "an overflow and no counterpart on one slide")
        #expect(model.issues.count == 1)
        #expect(model.issueText == "1 issue")
        // The sentence is the first issue's: the overflow before no counterpart.
        #expect(model.issues[0].sentence.contains("overflow"))
        model.nextIssue()
        #expect(model.preview.selectedSlide == PreviewSlide.ID(entry: model.entries[0].id, index: 0))
        model.nextIssue()
        #expect(model.preview.selectedSlide == PreviewSlide.ID(entry: model.entries[0].id, index: 0), "round to the same one")
    }

    // MARK: - The count and the stops agree

    /// `Ин 4:1`, an entry not found, a psalm-like passage joined into two slides that overflow, and
    /// another entry not found: four stops, four issues.
    private func modelWithFourIssues() async -> AppModel {
        let model = await harness.model()
        await model.read("Ин 4:1\nНечто 1:1\nПритчи 9:1-6\nИн 9:1")
        let ids = model.groups[1].slides.flatMap(\.unitIDs)
        model.setOverrides(Dictionary(uniqueKeysWithValues: [ids[1], ids[2], ids[4], ids[5]].map { ($0, BreakDecision.joinPrevious) }),
                           for: model.entries[2].id)
        await model.settled()
        return model
    }

    @Test func theCountIsTheNumberOfStopsInWords() async {
        let model = await modelWithFourIssues()
        #expect(model.issues.count == 4)
        #expect(model.issueText == "4 issues")
        var visited: [ListPlace] = []
        for _ in 0..<4 {
            model.nextIssue()
            if let place = model.issues.first(where: { $0.matches(selection: model.selection, slide: model.preview.selectedSlide) })?.place {
                visited.append(place)
            }
        }
        #expect(visited == model.issues.map(\.place), "in list order, every issue once")
        model.nextIssue()
        #expect(model.selection == model.entries[1].id, "round to the first")
    }

    @Test func theWordsOfTheCount() async {
        let model = await harness.model()
        await model.read("Ин 3:16")
        #expect(model.issueText == nil)
        await model.read("Нечто 1:1")
        #expect(model.issueText == "1 issue")
        await model.read("Нечто 1:1\nИн 9:1\nИн 3:16")
        #expect(model.issueText == "2 issues")
    }

    @Test func nextIssueIsOffRightWhileASheetIsOpenAndOnOtherwise() async {
        let model = await modelWithFourIssues()
        #expect(model.canGoToNextIssue)
        model.openExport()
        #expect(!model.canGoToNextIssue)
        model.closeExport()
        #expect(model.canGoToNextIssue)
        let clean = await harness.model()
        await clean.read("Ин 3:16")
        #expect(!clean.canGoToNextIssue)
    }

    // MARK: - Before you save

    @Test func beforeYouSaveListsTheEntriesThenTheTranslationsAndTheSlides() async throws {
        let model = await modelWithFourIssues()
        model.openExport()
        let sheet = try #require(model.exportSheet)
        let items = sheet.needsALook
        let places = items.map(\.place)
        let entries = model.entries.map(\.id)
        #expect(places == [.entry(entries[1]), .entry(entries[3]),
                           .slide(entry: entries[2], index: 0), .slide(entry: entries[2], index: 1)],
                "the entries first, then the slides, in list order")
        // One item per issue, with the issue's own words.
        #expect(items.map(\.place) == (model.issues.filter { if case .entry = $0.place { true } else { false } }
            + model.issues.filter { if case .slide = $0.place { true } else { false } }).map(\.place))
        // Only the entries hold `Save`: the tick goes under them, the warnings follow it.
        #expect(sheet.asksToLeaveOut)
        #expect(sheet.leftOutItems.map(\.place) == [.entry(entries[1]), .entry(entries[3])])
        #expect(sheet.warningItems.map(\.place) == [.slide(entry: entries[2], index: 0), .slide(entry: entries[2], index: 1)])
    }

    @Test func aSlideWithAVerseWithoutACounterpartIsListedAndHoldsNothing() async throws {
        let model = try await twoLanguagesWithAGap()
        await model.read("Ин 1:1-4")
        model.openExport()
        let sheet = try #require(model.exportSheet)
        #expect(sheet.needsALook.map(\.place) == model.issues.map(\.place))
        #expect(!sheet.needsALook.isEmpty)
        #expect(sheet.needsALook.allSatisfy { if case .slide = $0.place { true } else { false } })
        #expect(sheet.needsALook.allSatisfy { $0.sentence.hasSuffix("no counterpart") })
        #expect(!sheet.asksToLeaveOut)
        #expect(sheet.saveHold == nil, "a slide is written as it is")
    }

    @Test func aSlideWithTwoIssuesIsOneItemWithTheOverflowFirst() async throws {
        let model = try await twoLanguagesWithAGap()
        await model.read("Ин 1:2-4")
        await join(model, entry: 0, units: 1...2)
        model.openExport()
        let sheet = try #require(model.exportSheet)
        #expect(sheet.needsALook.count == 1)
        #expect(sheet.needsALook[0].sentence.contains("overflow"))
    }

    @Test func tightFitsAndPartsAreNotListed() async throws {
        let tight = await harness.model(measurer: TightMeasurer())
        await tight.read("Ин 3:16-18")
        tight.openExport()
        #expect(tight.exportSheet?.needsALook.isEmpty == true)

        let cut = try await modelWithACutVerse()
        await cut.read("Ин 1:1-2")
        cut.openExport()
        #expect(cut.exportSheet?.needsALook.isEmpty == true)
    }
}

private extension ListIssue {
    /// Whether the selection (an entry, and a slide of it) is this issue's place.
    func matches(selection: ListEntry.ID?, slide: PreviewSlide.ID?) -> Bool {
        switch place {
        case .entry(let entry): selection == entry && slide == nil
        case .slide(let entry, let index): slide == PreviewSlide.ID(entry: entry, index: index)
        case .translations: false
        }
    }
}
