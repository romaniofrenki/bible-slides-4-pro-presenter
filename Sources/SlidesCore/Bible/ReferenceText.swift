extension Passage {
    /// The reference of the whole passage in one translation: see `referenceText(forUnits:translation:)`.
    public func referenceText(translation index: Int) -> String {
        referenceText(forUnits: units.indices, translation: index)
    }

    /// The reference of a run of units in one translation (by its index in `translations`), in
    /// its own book name and numbers: `Притчи 9:1-6`, `Иоанна 3:16,18`, `Матфея 5:48-6:4`.
    /// A range reaching outside `units` is clamped to them.
    ///
    /// - Consecutive verses collapse into `first-last`; items are joined by a comma.
    /// - A run continues into the next chapter only from that translation's last verse of the
    ///   chapter (`verseCounts`) to verse 1; the next chapter's title between them doesn't break it.
    /// - An item names its chapter unless it and the item before it are both within that one
    ///   chapter; a run across chapters names both ends: `3:16,18,20-22`, `5:3,5:5-6:2,6:4`.
    /// - A title (verse 0) is never shown as a number; titles alone give `Псалом 22`.
    /// - No verse of this translation in the run gives the empty string.
    public func referenceText(forUnits range: Range<Int>, translation index: Int) -> String {
        var runs: [Run] = []
        var firstTitle: VerseLocation?
        for unit in units[range.clamped(to: units.indices)] {
            for location in unit.verses[index].map(\.location) {
                if location.verse == 0 {
                    firstTitle = firstTitle ?? location
                } else if let last = runs.last?.last, follows(last, with: location, counts: verseCounts[index]) {
                    runs[runs.count - 1].last = location
                } else {
                    runs.append(Run(first: location, last: location))
                }
            }
        }

        let name = bookNames[index]
        guard !runs.isEmpty else { return firstTitle.map { "\(name) \($0.chapter)" } ?? "" }
        var previous: Run?
        let items = runs.map { run in
            let withinItsChapter = previous.map { $0.inOneChapter && run.inOneChapter && $0.last.chapter == run.first.chapter } ?? false
            var item = withinItsChapter ? "\(run.first.verse)" : "\(run.first.chapter):\(run.first.verse)"
            if run.last != run.first {
                item += run.inOneChapter ? "-\(run.last.verse)" : "-\(run.last.chapter):\(run.last.verse)"
            }
            previous = run
            return item
        }
        return "\(name) \(items.joined(separator: ","))"
    }

    /// Whether `next` continues a run that ends at `last`: the next verse of its chapter, or verse 1
    /// of the next chapter when `last` is its chapter's last verse.
    private func follows(_ last: VerseLocation, with next: VerseLocation, counts: [Int]) -> Bool {
        guard next.book == last.book else { return false }
        if next.chapter == last.chapter { return next.verse == last.verse + 1 }
        return next.chapter == last.chapter + 1 && next.verse == 1
            && counts.indices.contains(last.chapter - 1) && last.verse == counts[last.chapter - 1]
    }
}

/// Consecutive verses, from `first` to `last`.
private struct Run {
    var first: VerseLocation
    var last: VerseLocation

    var inOneChapter: Bool { first.chapter == last.chapter }
}
