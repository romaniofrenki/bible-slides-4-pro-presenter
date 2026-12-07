/// Cuts a verse unit too long for an empty verse box into parts (SPL-5), the same number in every
/// language. The planner's: it decides where a unit is cut, the planner where the parts go.
enum VerseSplitter {
    /// The unit's parts as `[language][part]`, each part the text of that language's verse box;
    /// nil when there is nothing to cut: the unit fits its verse box in every language, or what
    /// doesn't fit is a single word.
    ///
    /// Each language's verses are one run of words (cut at whitespace; a word keeps its
    /// punctuation), cut greedily: a part takes words while its verse box fits, and at least one,
    /// so a word too wide for the box stays whole on a part of its own. The unit has as many
    /// parts as the language that needs most. A language that needs fewer is cut into that many
    /// parts by word count (the first ones one word longer when they don't divide evenly) when
    /// each of those fits, else it keeps its own cuts and its last parts are empty.
    ///
    /// A part has one segment per verse it holds, with the unit's ID and its `Part`; a verse's
    /// number (when shown, never for a title) is on the part where the verse begins. An empty
    /// part, and every part of a language without a verse in the unit, is one empty segment
    /// with only the unit's ID.
    ///
    /// - Parameter verseBoxes: the verse box of each language, in the unit's translation order.
    static func parts(of unit: VerseUnit, verseBoxes: [Box], showVerseNumbers: Bool,
                      measurer: any Measurer) throws -> [[BoxText]]? {
        let cutter = Cutter(unit: unit, showVerseNumbers: showVerseNumbers, measurer: measurer)
        let languages = verseBoxes.indices.map { (box: verseBoxes[$0], words: cutter.words(language: $0)) }
        let own = try languages.map { try cutter.greedy($0.words, in: $0.box) }
        let count = own.map(\.count).max() ?? 0
        guard count > 1 else { return nil }
        return try zip(languages, own).map { language, own in
            var cuts = own
            if own.count < count {
                let even = Cutter.even(language.words.count, into: count)
                cuts = try even.allSatisfy({ try cutter.fits(language.words[$0], in: language.box) }) ? even
                    : own + Array(repeating: language.words.count..<language.words.count, count: count - own.count)
            }
            return cuts.enumerated().map { index, range in
                cutter.text(language.words[range], part: .init(index: index + 1, count: count))
            }
        }
    }
}

/// One language's word of the unit: which of its verses it belongs to and whether the verse
/// begins with it.
private struct Word {
    var verse: VerseUnit.Verse
    var verseIndex: Int
    var beginsVerse: Bool
    var text: String
}

private struct Cutter {
    let unit: VerseUnit
    let showVerseNumbers: Bool
    let measurer: any Measurer

    func words(language: Int) -> [Word] {
        unit.verses[language].enumerated().flatMap { verseIndex, verse in
            verse.text.split(whereSeparator: \.isWhitespace).enumerated().map { index, word in
                Word(verse: verse, verseIndex: verseIndex, beginsVerse: index == 0, text: String(word))
            }
        }
    }

    /// Each part takes words while the box fits, and always one.
    func greedy(_ words: [Word], in box: Box) throws -> [Range<Int>] {
        var cuts: [Range<Int>] = []
        var start = 0
        for end in words.indices.dropFirst() where try !fits(words[start...end], in: box) {
            cuts.append(start..<end)
            start = end
        }
        return words.isEmpty ? [] : cuts + [start..<words.count]
    }

    /// `count` words in `parts` consecutive ranges, the first `count % parts` one word longer.
    static func even(_ count: Int, into parts: Int) -> [Range<Int>] {
        var start = 0
        return (0..<parts).map { index in
            let size = count / parts + (index < count % parts ? 1 : 0)
            defer { start += size }
            return start..<(start + size)
        }
    }

    func fits(_ words: ArraySlice<Word>, in box: Box) throws -> Bool {
        try words.isEmpty || measurer.measure(text(words, part: nil), in: box).fits
    }

    /// The verse box's text of a part: one segment per verse, the number where the verse begins.
    func text(_ words: ArraySlice<Word>, part: BoxText.Segment.Part?) -> BoxText {
        guard !words.isEmpty else { return BoxText([BoxText.Segment(text: "", unitID: unit.id)]) }
        var segments: [BoxText.Segment] = []
        var verseIndex: Int?
        for word in words {
            if word.verseIndex == verseIndex {
                segments[segments.count - 1].text += " " + word.text
                continue
            }
            verseIndex = word.verseIndex
            let number = showVerseNumbers && word.beginsVerse && word.verse.location.verse != 0
            segments.append(BoxText.Segment(text: word.text, verseNumber: number ? word.verse.location.verse : nil,
                                            unitID: unit.id, part: part))
        }
        return BoxText(segments)
    }
}
