@testable import SlidesCore

/// The reasons a slide planned in the fill mode (SPL-8) may be short of full, checked from the
/// same inputs the planner had: the slide's own text, the unit and the boxes. The tests that
/// excuse a slide call these, so an excuse is a reason that holds, never a bound.
enum FillExpectations {
    /// The unit was not cut after `slide`, for a reason that holds: `VerseSplitter.fill` has no head
    /// for it there (not even 3 words of it fit, or a head or a rest would hold fewer than 3 words
    /// in some language), or the slide's verse box already overflows (a word too wide alone), so
    /// nothing joins it or is cut onto it, as in SPL-2. A unit that fits whole joins before fill
    /// is asked, so a unit that does fit is no excuse.
    static func fillCutsNothing(_ unit: VerseUnit, after slide: DeckSlide, in boxes: [Box], languages: [String],
                                numbers: Bool, measurer: any Measurer) throws -> Bool {
        if slide.issues.contains(where: { $0.kind == .overflow }) { return true }
        let earlier = boxes.map { slide.boxes[$0.id]?.text ?? .empty }
        return try VerseSplitter.fill(unit, after: earlier, verseBoxes: boxes, languages: languages,
                                      showVerseNumbers: numbers, measurer: measurer) == nil
    }

    /// The head `slide` ends with is the largest share of the unit that leaves every language's
    /// rest at `fewestWordsInAFillPart` words or more and ends no language's head on a word that
    /// binds to the next (`VerseSplitter.binds`). The deciding language (the smallest share of its
    /// words fits) has a head of `t` words, within what greedily fits; every language has `t` times
    /// its words over the decider's, rounded down; and every larger share up to all that fits
    /// leaves some language's rest under the minimum or ends some language's head on such a word.
    static func headIsTheLargestShare(_ unit: VerseUnit, on slide: DeckSlide, in boxes: [Box], languages: [String],
                                      numbers: Bool, measurer: any Measurer) throws -> Bool {
        let fewest = VerseSplitter.fewestWordsInAFillPart
        let counts = unit.verses.map { $0.reduce(0) { $0 + words($1.text).count } }
        let deciding = counts.indices.filter { counts[$0] > 0 }
        let heads = counts.indices.map { language in
            (slide.boxes[boxes[language].id]?.text.segments ?? []).filter { $0.unitID == unit.id }
                .reduce(0) { $0 + words($1.text).count }
        }
        // How many words fit greedily after what the slide held before the head.
        let greedy = try deciding.map { language -> Int in
            let earlier = (slide.boxes[boxes[language].id]?.text.segments ?? []).filter { $0.unitID != unit.id }
            var count = 0
            while count < counts[language],
                  try measurer.measure(BoxText(earlier + prefix(unit, language, count + 1, numbers).segments),
                                       in: boxes[language]).fits {
                count += 1
            }
            return count
        }
        let at = (0..<deciding.count).min { greedy[$0] * counts[deciding[$1]] < greedy[$1] * counts[deciding[$0]] }!
        let decider = deciding[at]
        let taken = heads[decider]
        func share(_ language: Int, _ taken: Int) -> Int { taken * counts[language] / counts[decider] }
        guard taken <= greedy[at], deciding.allSatisfy({ heads[$0] == share($0, taken) }) else { return false }
        let allWords = unit.verses.map { $0.flatMap { words($0.text) } }
        return (taken + 1 ..< greedy[at] + 1).allSatisfy { larger in
            deciding.contains { language in
                let head = share(language, larger)
                return counts[language] - head < fewest
                    || head > 0 && VerseSplitter.binds(allWords[language][head - 1], language: languages[language])
            }
        }
    }

    /// The unit's first `count` words in a language, as that language's verse box writes them:
    /// one segment per verse, the number where the verse begins.
    private static func prefix(_ unit: VerseUnit, _ language: Int, _ count: Int, _ numbers: Bool) -> BoxText {
        var left = count
        var segments: [BoxText.Segment] = []
        for verse in unit.verses[language] where left > 0 {
            let taken = Array(words(verse.text).prefix(left))
            left -= taken.count
            let number = numbers && verse.location.verse != 0 ? verse.location.verse : nil
            segments.append(BoxText.Segment(text: taken.joined(separator: " "), verseNumber: number, unitID: unit.id))
        }
        return BoxText(segments)
    }

    private static func words(_ text: String) -> [String] {
        text.split(whereSeparator: \.isWhitespace).map(String.init)
    }
}
