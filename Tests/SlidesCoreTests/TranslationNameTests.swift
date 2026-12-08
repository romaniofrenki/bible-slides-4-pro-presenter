import CoreGraphics
import Foundation
import SlidesCore
import TestSupport
import Testing

// Made-up words only. The translation name after the reference (OUT-13): ` (<shortName>)` ends
// each language's reference box text when `showTranslationName` is on. The fake measurer's height
// is its line count, so the boxes' frames are in lines; the y axis grows downwards.

private let numbering = Numbering(scheme: "rsc", corrections: [])

/// A made-up translation of Proverbs 9 (book `name`): `verses[v - 1]` at verse v, nil for none.
private func translation(_ id: String, name: String, shortName: String, _ verses: [String?]) -> TranslationData {
    TranslationData(
        info: TranslationInfo(id: id, name: id, shortName: shortName, language: "ru", numbering: numbering),
        books: [.init(code: "PRO", name: name, chapters: Array(repeating: [nil], count: 8) + [[nil] + verses])])
}

/// Proverbs 9:1-n in language 1 (`Пр`, short name `Од.`) and, with `second`, language 2 (`Pr`,
/// short name `Tw`), same numbering.
private func passage(_ first: [String?], second: [String?]? = nil, shortName: String = "Од.") throws -> Passage {
    let one = translation("one", name: "Пр", shortName: shortName, first)
    let sources = [one] + (second.map { [translation("two", name: "Pr", shortName: "Tw", $0)] } ?? [])
    return try PassageBuilder.passage(for: .verses(Book(code: "PRO")!, 9, 1, first.count), typedIn: one, from: sources)
}

private func box(_ name: String, _ frame: CGRect) -> Box {
    Box(id: name, name: name, frame: frame, style: BoxStyle(fontName: "Fake", fontSize: 10))
}

/// Each language's verse box, `lines` lines high, and its reference box right below it.
private func boxes(lines: Double) -> [Slot: Box] {
    [Slot(role: .verse, language: .first): box("v1", CGRect(x: 5, y: 1, width: 100, height: lines)),
     Slot(role: .reference, language: .first): box("r1", CGRect(x: 5, y: 1 + lines, width: 100, height: 1)),
     Slot(role: .verse, language: .second): box("v2", CGRect(x: 5, y: 20, width: 100, height: lines)),
     Slot(role: .reference, language: .second): box("r2", CGRect(x: 5, y: 20 + lines, width: 100, height: 1))]
}

/// Verse boxes of `lines` lines of 10 characters; reference boxes of `reference` (anything, by default).
private func plan(_ passage: Passage, _ mode: ReferenceMode, name: Bool = true, split: SplitMode = .joinIfFits,
                  lines: Int = 1, reference: FakeMeasurer.Limits = (100, 1)) throws -> [DeckSlide] {
    let measurer = FakeMeasurer(charactersPerLine: 10, linesPerBox: lines, perBoxName: ["r1": reference, "r2": reference])
    let input = SlidePlanInput(mode: split, referenceMode: mode, showTranslationName: name)
    let slides = try SlidePlanner.plan(passage, input: input, boxes: boxes(lines: Double(lines)), measurer: measurer)
    #expect(unitsInOrder(slides) == passage.units.map(\.id), "units lost, repeated or out of order")
    return slides
}

/// Each slide's text in box `id`.
private func references(_ slides: [DeckSlide], _ id: String = "r1") -> [BoxText?] {
    slides.map { $0.boxes[id]?.text }
}

private func frames(_ slides: [DeckSlide], _ id: String = "r1") -> [CGRect?] {
    slides.map { $0.boxes[id]?.frame }
}

/// The verse numbers on each slide.
private func runs(_ slides: [DeckSlide]) -> [[Int]] {
    slides.map { $0.unitIDs.map(\.verse) }
}

/// `1aaa bbb` 8, `ccc ddd` 7, `eee` 3: three parts in a verse box of 10 characters.
private let long = "aaa bbb ccc ddd eee"

private func plain(_ text: String) -> BoxText { BoxText(plain: text) }

/// A box's text as one string.
private func text(_ boxText: BoxText) -> String { boxText.segments.map(\.text).joined() }

struct TranslationNameTests {
    // MARK: - The setting

    @Test func isOffByDefault() {
        #expect(SlidePlanInput().showTranslationName == false)
        #expect(Job(name: "Service", entries: []).showTranslationName == false)
    }

    @Test(arguments: ReferenceMode.allCases)
    func offLeavesEveryReferenceAsItWas(mode: ReferenceMode) throws {
        // The explicit `false` plans exactly what the default input plans, in every mode.
        let passage = try passage(["aa", "bb", long], second: ["cc", nil, "dd"])
        let measurer = FakeMeasurer(charactersPerLine: 10, linesPerBox: 3, perBoxName: ["r1": (8, 1), "r2": (8, 1)])
        let byDefault = try SlidePlanner.plan(passage, input: SlidePlanInput(referenceMode: mode),
                                              boxes: boxes(lines: 3), measurer: measurer)
        let off = try SlidePlanner.plan(passage, input: SlidePlanInput(referenceMode: mode, showTranslationName: false),
                                        boxes: boxes(lines: 3), measurer: measurer)
        #expect(off == byDefault)
        #expect(!references(off).contains { $0.map(text)?.contains("(") == true })
    }

    // MARK: - Each mode, one language and two

    @Test func slideEndsEachSlidesReferenceWithTheName() throws {
        let slides = try plan(passage(["aa", "bb"]), .slide, split: .onePerVerse)
        #expect(references(slides) == [plain("Пр 9:1 (Од.)"), plain("Пр 9:2 (Од.)")])
    }

    @Test func slideNamesEachLanguagesOwnTranslation() throws {
        let slides = try plan(passage(["aa", "bb"], second: ["cc", "dd"]), .slide, split: .onePerVerse)
        #expect(references(slides, "r1") == [plain("Пр 9:1 (Од.)"), plain("Пр 9:2 (Од.)")])
        #expect(references(slides, "r2") == [plain("Pr 9:1 (Tw)"), plain("Pr 9:2 (Tw)")])
    }

    @Test func passageEndsTheWholeReferenceOnEverySlideWithTheName() throws {
        let slides = try plan(passage(["aa", "bb"]), .passage, split: .onePerVerse)
        #expect(references(slides) == [plain("Пр 9:1-2 (Од.)"), plain("Пр 9:1-2 (Од.)")])
    }

    @Test func passageNamesEachLanguagesOwnTranslation() throws {
        let slides = try plan(passage(["aa", "bb"], second: ["cc", "dd"]), .passage, split: .onePerVerse)
        #expect(references(slides, "r1") == [plain("Пр 9:1-2 (Од.)"), plain("Пр 9:1-2 (Од.)")])
        #expect(references(slides, "r2") == [plain("Pr 9:1-2 (Tw)"), plain("Pr 9:1-2 (Tw)")])
    }

    @Test func lastPutsTheNameOnTheLastSlidesReferenceOnly() throws {
        let slides = try plan(passage(["aa", "bb"]), .last, split: .onePerVerse)
        #expect(references(slides) == [.empty, plain("Пр 9:1-2 (Од.)")])
    }

    @Test func lastNamesEachLanguagesOwnTranslation() throws {
        let slides = try plan(passage(["aa", "bb"], second: ["cc", "dd"]), .last, split: .onePerVerse)
        #expect(references(slides, "r1") == [.empty, plain("Пр 9:1-2 (Од.)")])
        #expect(references(slides, "r2") == [.empty, plain("Pr 9:1-2 (Tw)")])
    }

    @Test func noneShowsNoNameInEitherLanguage() throws {
        let slides = try plan(passage(["aa", "bb"], second: ["cc", "dd"]), .none, split: .onePerVerse)
        #expect(references(slides, "r1") == [.empty, .empty])
        #expect(references(slides, "r2") == [.empty, .empty])
    }

    // MARK: - Never a name alone

    @Test func aReferenceBoxWithNoTextStaysEmpty() throws {
        // Language 2 has no verse 2, so its slide's reference box has no text: never a name alone,
        // and it stays where the layout puts it (OUT-18).
        let slides = try plan(passage(["aa", "bb"], second: ["cc", nil]), .slide, split: .onePerVerse, lines: 6)
        #expect(references(slides, "r2") == [plain("Pr 9:1 (Tw)"), .empty])
        #expect(frames(slides, "r2")[1] == nil)
    }

    @Test func aLanguageWithoutAnyVerseHasNoNameInModePassage() throws {
        let slides = try plan(passage(["aa", "bb"], second: [nil, nil]), .passage, split: .onePerVerse)
        #expect(references(slides, "r2") == [.empty, .empty])
    }

    // MARK: - The label stays

    @Test func theLabelNamesTheVersesOnly() throws {
        let slides = try plan(passage(["aa", "bb"], second: ["cc", "dd"]), .slide, split: .onePerVerse)
        #expect(slides.map(\.label) == ["Пр 9:1", "Пр 9:2"])
    }

    // MARK: - The longer text is measured

    @Test func theNameStopsAJoinInModeSlide() throws {
        // A reference box of 12 characters: `Пр 9:1 (Од.)` is 12 and fits, `Пр 9:1-2 (Од.)` is 14
        // and doesn't, so verse 2 starts its own slide. Without the name, `Пр 9:1-2` (8) fits and
        // the verses share one (`1aa 2bb` is 7 of the verse box's 10).
        let passage = try passage(["aa", "bb"])
        #expect(runs(try plan(passage, .slide, name: false, reference: (12, 1))) == [[1, 2]])
        let slides = try plan(passage, .slide, reference: (12, 1))
        #expect(runs(slides) == [[1], [2]])
        #expect(slides.allSatisfy { $0.issues.isEmpty })
    }

    @Test func theNameStopsAJoinInEitherLanguage() throws {
        // Language 2's `Pr 9:1-2 (Tw)` is 13 of 12; language 1's reference fits either way.
        let passage = try passage(["aa", "bb"], second: ["cc", "dd"], shortName: "")
        #expect(runs(try plan(passage, .slide, name: false, reference: (12, 1))) == [[1, 2]])
        #expect(runs(try plan(passage, .slide, reference: (12, 1))) == [[1], [2]])
    }

    @Test func aReferenceThatNoLongerFitsIsFlaggedOverflow() throws {
        // `Пр 9:1-2` is 8 of 8; with the name it is 14.
        let passage = try passage(["aa", "bb"])
        #expect(try plan(passage, .passage, name: false, reference: (8, 1)).allSatisfy { $0.issues.isEmpty })
        let slides = try plan(passage, .passage, reference: (8, 1))
        #expect(slides.map(\.issues) == [[SlideIssue(kind: .overflow, boxID: "r1")]])
        #expect(slides[0].boxes["r1"]?.fit?.lines == 2)
    }

    @Test func aMovedReferenceBoxHoldsTheNameAndMovesAsWithout() throws {
        // Verse boxes of 6 lines: one line leaves five empty, so the reference rises by five; the
        // name changes its text, not where it goes.
        let slides = try plan(passage(["aa"]), .slide, lines: 6)
        #expect(references(slides) == [plain("Пр 9:1 (Од.)")])
        #expect(frames(slides) == frames(try plan(passage(["aa"]), .slide, name: false, lines: 6)))
        #expect(frames(slides) == [CGRect(x: 5, y: 2, width: 100, height: 1)])
    }

    // MARK: - Cut verses

    @Test func everyPartOfACutVerseHasTheNameInModeSlide() throws {
        let slides = try plan(passage([long]), .slide)
        #expect(runs(slides) == [[1], [1], [1]])
        let off = try plan(passage([long]), .slide, name: false)
        #expect(references(slides) == references(off).map { $0.map { plain(text($0) + " (Од.)") } })
    }

    @Test func lastPutsTheNameOnACutVersesLastPartOnly() throws {
        let slides = try plan(passage(["aa", long], second: ["cc", "dd"]), .last)
        #expect(runs(slides) == [[1], [2], [2], [2]])
        #expect(references(slides, "r1") == [.empty, .empty, .empty, plain("Пр 9:1-2 (Од.)")])
        #expect(references(slides, "r2") == [.empty, .empty, .empty, plain("Pr 9:1-2 (Tw)")])
    }

    // MARK: - The short name itself

    @Test func anEmptyShortNameAppendsNothing() throws {
        #expect(references(try plan(passage(["aa"], shortName: ""), .slide)) == [plain("Пр 9:1")])
        #expect(references(try plan(passage(["aa"], shortName: "  "), .slide)) == [plain("Пр 9:1")])
    }

    @Test func aShortNameInBracketsIsNotBracketedTwice() throws {
        #expect(references(try plan(passage(["aa"], shortName: "(Од.)"), .slide)) == [plain("Пр 9:1 (Од.)")])
        #expect(references(try plan(passage(["aa"], shortName: "((A) B)"), .slide)) == [plain("Пр 9:1 ((A) B)")])
    }

    /// Already in brackets means one pair around the whole name: `(A) (B)` is two pairs side by side.
    @Test func twoBracketedPartsAreBracketedAsAWhole() throws {
        #expect(references(try plan(passage(["aa"], shortName: "(A) (B)"), .slide)) == [plain("Пр 9:1 ((A) (B))")])
        #expect(references(try plan(passage(["aa"], shortName: "(A)B)"), .slide)) == [plain("Пр 9:1 ((A)B))")])
    }

    @Test func aShortNameIsTrimmed() throws {
        #expect(references(try plan(passage(["aa"], shortName: " Од. "), .slide)) == [plain("Пр 9:1 (Од.)")])
    }
}
