/// Cuts a verse unit into parts, the same number in every language: a unit too long for an empty
/// verse box (SPL-5), or a unit that fills the rest of a slide and continues on the next (SPL-8).
/// The planner's: it decides where a unit is cut, the planner where the parts go.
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
        let cutter = Cutter(unit: unit, languages: [], showVerseNumbers: showVerseNumbers, measurer: measurer)
        let words = verseBoxes.indices.map { cutter.words(language: $0) }
        let cuts = try cutter.cut(words, in: verseBoxes)
        let count = cuts.first?.count ?? 0
        guard count > 1 else { return nil }
        return zip(words, cuts).map { words, cuts in
            cuts.enumerated().map { index, range in
                cutter.text(words[range], part: .init(index: index + 1, count: count))
            }
        }
    }

    /// The fewest words a head or a rest holds in each language with a verse when a unit is cut to
    /// fill a slide (SPL-8): a line of one or two words reads badly. SPL-5's parts have no minimum.
    static let fewestWordsInAFillPart = 3

    /// The short words that bind to the word after them (prepositions, conjunctions, particles),
    /// by translation language code. When a unit is cut to fill a slide (SPL-8), no part that ends
    /// a slide ends on one: "И свет во" reads as cut mid-phrase. A language without a list has no
    /// such rule. SPL-5's parts have none either.
    static let bindingWords: [String: Set<String>] = [
        "ru": ["в", "во", "без", "до", "из", "к", "ко", "на", "по", "о", "об", "обо", "от", "перед", "при", "про",
               "с", "со", "у", "через", "над", "под", "за", "и", "а", "но", "да", "или", "либо", "ни", "не", "же",
               "ли", "бы", "что", "чтобы", "как", "чрез", "дабы", "ибо", "пред", "предо", "если", "когда"],
        "en": ["a", "an", "the", "of", "to", "in", "on", "at", "by", "for", "from", "with", "and", "or", "but", "nor",
               "as", "that", "into", "unto", "upon", "if", "when", "so", "my", "thy", "his", "her", "our", "their", "your", "its"],
    ]

    /// Whether `word` binds to the word after it: its language's list holds it, compared ignoring
    /// case and the punctuation before it (`«И`). A word with punctuation after it (`и,`) doesn't.
    static func binds(_ word: String, language: String) -> Bool {
        guard let list = bindingWords[language], let last = word.last, !last.isPunctuation else { return false }
        return list.contains(String(word.drop(while: \.isPunctuation)).lowercased())
    }

    /// The unit cut to fill a slide that already holds `earlier` (SPL-8), as `[language][part]`:
    /// part 1 is the head, which ends the slide, and the parts after it the rest, each on a slide
    /// of its own; nil when the unit isn't cut, and starts the next slide whole.
    ///
    /// The head, in each language that has a verse for the unit, takes the words that fit
    /// greedily in its verse box after `earlier`. The language whose head is the smallest share
    /// of its words decides: every language takes that share of its own words, rounded down, so
    /// no head is longer than what fits and every language stops at about the same point of the
    /// verse. In every language with a verse, the head and the rest hold at least
    /// `fewestWordsInAFillPart` words, and no head ends on a word that `binds` to the next: when a
    /// rest would hold fewer or a head would end on such a word, the deciding language gives up
    /// words one at a time and the others follow by the same share; when no head of at least
    /// `fewestWordsInAFillPart` words is left, the unit isn't cut. The rest, in each language the
    /// words after its head, is cut as `parts` cuts a whole unit (one part when it fits), except
    /// that a part ending on a word that binds gives it up, as long as it keeps
    /// `fewestWordsInAFillPart` words; where it can't, the part keeps its cut.
    ///
    /// - Parameters:
    ///   - earlier: each language's verse box text on the slide before the unit.
    ///   - languages: each language's code (`TranslationInfo.language`), for `binds`.
    static func fill(_ unit: VerseUnit, after earlier: [BoxText], verseBoxes: [Box], languages: [String],
                     showVerseNumbers: Bool, measurer: any Measurer) throws -> [[BoxText]]? {
        let cutter = Cutter(unit: unit, languages: languages, showVerseNumbers: showVerseNumbers, measurer: measurer)
        let words = verseBoxes.indices.map { cutter.words(language: $0) }
        let greedy = try verseBoxes.indices.map { language in
            try cutter.head(words[language], after: earlier[language], in: verseBoxes[language])
        }
        let deciding = words.indices.filter { !words[$0].isEmpty }
        let fewest = fewestWordsInAFillPart
        // The smallest share: fits / words, compared as a × d < c × b.
        guard let decider = deciding.min(by: { greedy[$0] * words[$1].count < greedy[$1] * words[$0].count }),
              greedy[decider] >= fewest else { return nil }
        let taken = stride(from: greedy[decider], through: fewest, by: -1).lazy.map { taken in
            words.map { $0.isEmpty ? 0 : taken * $0.count / words[decider].count }
        }
        guard let heads = taken.first(where: { heads in
            deciding.allSatisfy { language in
                heads[language] >= fewest && words[language].count - heads[language] >= fewest
                    && !cutter.binds(words[language][heads[language] - 1], language: language)
            }
        }) else { return nil }
        let rest = zip(words, heads).map { Array($0[$1...]) }
        let cuts = try cutter.cut(rest, in: verseBoxes)
        let count = 1 + (cuts.first?.count ?? 0)
        return words.indices.map { language in
            [cutter.text(words[language][..<heads[language]], part: .init(index: 1, count: count))]
                + cuts[language].enumerated().map { index, range in
                    cutter.text(rest[language][range], part: .init(index: index + 2, count: count))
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
    /// Each language's code, for the words that bind to the next; empty for no such rule (SPL-5).
    let languages: [String]
    let showVerseNumbers: Bool
    let measurer: any Measurer

    func words(language: Int) -> [Word] {
        unit.verses[language].enumerated().flatMap { verseIndex, verse in
            verse.text.split(whereSeparator: \.isWhitespace).enumerated().map { index, word in
                Word(verse: verse, verseIndex: verseIndex, beginsVerse: index == 0, text: String(word))
            }
        }
    }

    func binds(_ word: Word, language: Int) -> Bool {
        languages.indices.contains(language) && VerseSplitter.binds(word.text, language: languages[language])
    }

    /// Each language's words cut into the same number of parts, as many as the language that
    /// needs most: its own greedy cuts, or, in a language that needs fewer, an even cut when each
    /// of its parts fits, else its own cuts and empty parts at the end. Every cut keeps clear of
    /// a word that binds to the next where it can (`end(of:in:language:)`).
    func cut(_ languages: [[Word]], in boxes: [Box]) throws -> [[Range<Int>]] {
        let own = try languages.indices.map { try greedy(languages[$0], language: $0, in: boxes[$0]) }
        let count = own.map(\.count).max() ?? 0
        return try languages.indices.map { language in
            let words = languages[language], box = boxes[language]
            guard own[language].count < count else { return own[language] }
            var start = 0
            let even = Cutter.even(words.count, into: count).enumerated().map { index, part in
                let end = index == count - 1 ? part.upperBound : self.end(of: start..<part.upperBound, in: words, language: language)
                defer { start = end }
                return start..<end
            }
            return try even.allSatisfy({ try fits(words[$0], in: box) }) ? even
                : own[language] + Array(repeating: words.count..<words.count, count: count - own[language].count)
        }
    }

    /// How many of the words, from the first, fit in the box after `earlier`.
    func head(_ words: [Word], after earlier: BoxText, in box: Box) throws -> Int {
        var count = 0
        while count < words.count,
              try measurer.measure(BoxText(earlier.segments + text(words[...count], part: nil).segments), in: box).fits {
            count += 1
        }
        return count
    }

    /// Each part takes words while the box fits, and always one; a part that a later one follows
    /// then ends where `end(of:in:language:)` says.
    func greedy(_ words: [Word], language: Int, in box: Box) throws -> [Range<Int>] {
        var cuts: [Range<Int>] = []
        var start = 0, end = 1
        while end < words.count {
            if try fits(words[start...end], in: box) {
                end += 1
                continue
            }
            let cut = self.end(of: start..<end, in: words, language: language)
            cuts.append(start..<cut)
            start = cut
            end = cut + 1
        }
        return words.isEmpty ? [] : cuts + [start..<words.count]
    }

    /// Where a part that a later one follows ends: moved back over the words at its end that bind
    /// to the next, as long as it keeps `fewestWordsInAFillPart` words; else where it was.
    func end(of part: Range<Int>, in words: [Word], language: Int) -> Int {
        var end = part.upperBound
        while end - part.lowerBound > VerseSplitter.fewestWordsInAFillPart, binds(words[end - 1], language: language) {
            end -= 1
        }
        return end > part.lowerBound && binds(words[end - 1], language: language) ? part.upperBound : end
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
