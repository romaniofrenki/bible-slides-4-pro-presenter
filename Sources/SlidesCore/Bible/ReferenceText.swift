extension Passage {
    /// The reference of the whole passage in one translation: see `referenceText(forUnits:translation:)`.
    public func referenceText(translation index: Int) -> String {
        referenceText(forUnits: units.indices, translation: index)
    }

    /// The reference of a run of units in one translation (by its index in `translations`), in
    /// its own book name and numbers: `Притчи 9:1-6`, `Иоанна 3:16,18`, `Матфея 5:48-6:4`.
    ///
    /// - Consecutive verses collapse into `first-last`; runs are joined by a comma. A run names its
    ///   chapter only when it starts in another chapter than the one named last: `5:3,5-6:2,4`.
    /// - A run continues into the next chapter's verse 1 unless a unit between them lacks a
    ///   verse in this translation.
    /// - A title (verse 0) is never shown as a number; titles alone give `Псалом 22`.
    /// - No verse of this translation in the run gives the empty string.
    public func referenceText(forUnits range: Range<Int>, translation index: Int) -> String {
        var runs: [(first: VerseLocation, last: VerseLocation)] = []
        var firstTitle: VerseLocation?
        var missing = false  // a unit without a verse since the last numbered one
        for unit in units[range] {
            let verses = unit.verses[index]
            if verses.isEmpty { missing = true }
            for location in verses.map(\.location) {
                if location.verse == 0 {
                    firstTitle = firstTitle ?? location
                } else if let last = runs.last?.last, Self.follows(last, with: location, across: !missing) {
                    runs[runs.count - 1].last = location
                } else {
                    runs.append((location, location))
                }
                missing = false
            }
        }

        let name = bookNames[index]
        guard !runs.isEmpty else { return firstTitle.map { "\(name) \($0.chapter)" } ?? "" }
        var chapter: Int?
        let pieces = runs.map { run in
            var piece = run.first.chapter == chapter ? "\(run.first.verse)" : "\(run.first.chapter):\(run.first.verse)"
            if run.last != run.first {
                piece += run.last.chapter == run.first.chapter
                    ? "-\(run.last.verse)" : "-\(run.last.chapter):\(run.last.verse)"
            }
            chapter = run.last.chapter
            return piece
        }
        return "\(name) \(pieces.joined(separator: ","))"
    }

    /// Whether `next` continues a run that ends at `last`: the next verse of its chapter, or, when
    /// nothing is missing between them, verse 1 of the next chapter.
    private static func follows(_ last: VerseLocation, with next: VerseLocation, across chapterEnd: Bool) -> Bool {
        guard next.book == last.book else { return false }
        if next.chapter == last.chapter { return next.verse == last.verse + 1 }
        return chapterEnd && next.chapter == last.chapter + 1 && next.verse == 1
    }
}
