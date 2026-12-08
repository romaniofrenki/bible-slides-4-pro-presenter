import Testing
import SlidesCore

private func id(_ verse: Int, _ translation: String = "one") -> VerseUnitID {
    VerseUnitID(translationID: translation, book: 20, chapter: 9, verse: verse)
}

private func numbered(_ verses: [Int]) -> BoxText {
    BoxText(verses.map { BoxText.Segment(text: "x", verseNumber: $0, unitID: id($0)) })
}

struct DeckSlideTests {
    @Test func unitIDsComeFromTheSegmentsOnceEach() {
        // A reference segment has no ID; a split verse would give one ID twice.
        let slide = DeckSlide(label: "", boxes: [
            "a-verse": DeckBox(text: BoxText([
                .init(text: "x", verseNumber: 1, unitID: id(1)),
                .init(text: "y", unitID: id(1)),
                .init(text: "z", verseNumber: 2, unitID: id(2)),
            ])),
            "b-reference": DeckBox(text: BoxText(plain: "Ref 9:1-2")),
            "c-verse": DeckBox(text: numbered([1, 2])),
        ])
        #expect(slide.unitIDs == [id(1), id(2)])
    }

    @Test func unitIDsKeepTheOrderWhenOneLanguageLacksAVerse() {
        // Verse 2 is only in the second language's box: it still sits between 1 and 3,
        // whichever box is read first.
        for (first, second) in [("a", "b"), ("b", "a")] {
            let slide = DeckSlide(label: "", boxes: [
                first: DeckBox(text: numbered([1, 3])),
                second: DeckBox(text: numbered([1, 2, 3, 4])),
            ])
            #expect(slide.unitIDs == [id(1), id(2), id(3), id(4)])
        }
    }

    @Test func unitIDsComeFromTheBoxWithTheMostUnits() {
        // Box b lists every unit (an empty segment for verse 2's missing counterpart in box a
        // would be there too; here a lacks it altogether): b's order wins, whatever the IDs.
        let slide = DeckSlide(label: "", boxes: [
            "a": DeckBox(text: numbered([3, 1])),
            "b": DeckBox(text: numbered([3, 2, 1])),
        ])
        #expect(slide.unitIDs == [id(3), id(2), id(1)])
        // A tie goes to the smaller box ID.
        let tie = DeckSlide(label: "", boxes: ["b": DeckBox(text: numbered([1, 2])), "a": DeckBox(text: numbered([2, 1]))])
        #expect(tie.unitIDs == [id(2), id(1)])
    }

    @Test func aSlideWithoutVersesHasNoUnitIDs() {
        #expect(DeckSlide(label: "", boxes: ["r": DeckBox(text: BoxText(plain: "Ref"))]).unitIDs.isEmpty)
        #expect(DeckSlide(label: "", boxes: [:]).unitIDs.isEmpty)
    }

    @Test func defaultsKeepOldCallSitesCompiling() {
        let old = DeckSlide(label: "A 1", boxes: ["v": DeckBox(text: BoxText(plain: "Hi"))])
        let spelled = DeckSlide(label: "A 1", boxes: ["v": DeckBox(text: BoxText(plain: "Hi"), frame: nil, fit: nil)],
                                issues: [])
        #expect(old == spelled)
        #expect(old.issues.isEmpty)
        #expect(old.boxes["v"]?.fit == nil)
    }

    @Test func fitAndIssuesAreKept() {
        let fit = Fit(height: 3, lines: 3, fits: false, tight: false)
        let slide = DeckSlide(label: "A 1", boxes: ["v": DeckBox(text: .empty, fit: fit)],
                              issues: [SlideIssue(kind: .overflow, boxID: "v")])
        #expect(slide.boxes["v"]?.fit == fit)
        #expect(slide.issues == [SlideIssue(kind: .overflow, boxID: "v")])
    }

    @Test func planInputDefaults() {
        let input = SlidePlanInput()
        #expect(input.mode == .joinIfFits)
        #expect(input.overrides.isEmpty)
        #expect(input.referenceMode == .slide)
        #expect(input.showVerseNumbers)
        #expect(SplitMode.allCases == [.onePerVerse, .joinIfFits, .joinOneLiners, .fillSlides])
        #expect(ReferenceMode.allCases == [.slide, .passage, .last, .none])
    }
}
