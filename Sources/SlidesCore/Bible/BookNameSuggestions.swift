/// Suggestions for a name the table doesn't know (IN-5): the books that were probably meant.
extension BookNames {
    /// Up to three books for a name the table doesn't know, best first; none for a name it knows
    /// (in either reading of a list marker), and none for empty or digits-only text. It only
    /// suggests: `match` never reads a name as a suggested book.
    ///
    /// Three sources, in this order, each over the table's normalized keys:
    /// 1. a name that begins with the typed text (`Иоа`: `Иоанна`), or that the typed text begins with;
    /// 2. a name a few edits away (a letter wrong, missing, extra, or two neighbours swapped): one
    ///    edit for four to seven letters, two from eight, none under four;
    /// 3. the same keys typed on the other keyboard layout, Russian ЙЦУКЕН or US QWERTY (`By`:
    ///    `Ин`), matched exactly. Only letter keys are swapped, so a name with a letter on a
    ///    punctuation key of the other layout (`б`, `ж`, `х`, `ъ`, `э`, `ю`) can't be found this way.
    ///
    /// A leading number is never changed: a name is only compared with names of the same number,
    /// and letters are counted after it. Within a source, the smaller difference in length comes
    /// first, then canon order; a book is listed once. A name with a list marker (`1. Иоа`) is
    /// searched in both readings.
    public func suggestions(for name: String) -> [Book] {
        let keys = Self.readings(of: name).map(Self.normalize)
        guard keys.allSatisfy({ index[$0] == nil }) else { return [] }
        let typed = keys.filter { !$0.allSatisfy(\.isWholeNumber) }.map(SearchKey.init)
        var found: [Book] = []
        for source in [prefixed, edited, otherLayout] {
            var difference: [Book: Int] = [:]
            for key in typed {
                for (book, by) in source(key) { difference[book] = min(difference[book] ?? .max, by) }
            }
            let ranked = difference.keys.sorted { (difference[$0]!, $0.number) < (difference[$1]!, $1.number) }
            found += ranked.filter { !found.contains($0) }
        }
        return Array(found.prefix(3))
    }

    /// The books of names that begin with the key, or that the key begins with (past its number),
    /// with the difference in length.
    private func prefixed(_ key: SearchKey) -> [(Book, Int)] {
        var found: [(Book, Int)] = []
        for name in names(withPrefix: key.text) {
            for book in index[name, default: []] { found.append((book, name.count - key.text.count)) }
        }
        var start = key.text.startIndex
        for _ in 0..<key.number.count { start = key.text.index(after: start) }
        var end = start
        while end < key.text.endIndex {
            end = key.text.index(after: end)
            guard end < key.text.endIndex else { break }
            for book in index[String(key.text[..<end]), default: []] {
                found.append((book, key.text.distance(from: end, to: key.text.endIndex)))
            }
        }
        return found
    }

    /// The books of names within the edit limit of the key, with the difference in length.
    private func edited(_ key: SearchKey) -> [(Book, Int)] {
        let limit = key.letters.count >= 8 ? 2 : key.letters.count >= 4 ? 1 : 0
        guard limit > 0 else { return [] }
        let lengths = searchKeys[key.number, default: [:]]
        let rows = UnsafeMutablePointer<Int>.allocate(capacity: 3 * (key.letters.count + limit + 1))
        defer { rows.deallocate() }
        var found: [(Book, Int)] = []
        key.letters.withUnsafeBufferPointer { typed in
            for length in (key.letters.count - limit)...(key.letters.count + limit) {
                for name in lengths[length, default: []]
                where (name.letterSet & ~key.letterSet).nonzeroBitCount <= limit
                    && (key.letterSet & ~name.letterSet).nonzeroBitCount <= limit
                    && name.letters.withUnsafeBufferPointer({ Self.isWithin(limit, edits: typed, $0, rows: rows) }) {
                    for book in index[name.text, default: []] { found.append((book, abs(length - key.letters.count))) }
                }
            }
        }
        return found
    }

    /// Whether `b` is at most `limit` edits from `a` (a letter replaced, removed, added, or two
    /// neighbours swapped), for `a` and `b` whose lengths differ by `limit` at most. Only the cells
    /// within `limit` of the diagonal are worked out, and it stops as soon as a row is past
    /// `limit`. `rows` is room for three rows of `b.count + 1`.
    private static func isWithin(_ limit: Int, edits a: UnsafeBufferPointer<UInt32>, _ b: UnsafeBufferPointer<UInt32>,
                                 rows: UnsafeMutablePointer<Int>) -> Bool {
        let (n, m, past) = (a.count, b.count, limit + 1)
        var (before, previous, row) = (rows, rows + (m + 1), rows + 2 * (m + 1))
        for j in 0...m { previous[j] = j }
        for i in 1...n {
            let (low, high) = (max(1, i - limit), min(m, i + limit))
            row[low - 1] = low == 1 ? i : past  // the cells just outside the band
            if high < m { row[high + 1] = past }
            var smallest = past
            for j in low...high {
                var best = min(previous[j] + 1, row[j - 1] + 1, previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
                if i > 1, j > 1, a[i - 1] == b[j - 2], a[i - 2] == b[j - 1] { best = min(best, before[j - 2] + 1) }
                row[j] = best
                smallest = min(smallest, best)
            }
            if smallest > limit { return false }
            (before, previous, row) = (previous, row, before)
        }
        return previous[m] <= limit
    }

    /// The books of the key typed on the other layout.
    private func otherLayout(_ key: SearchKey) -> [(Book, Int)] {
        let swapped = String(key.text.map { Self.otherLayout[$0] ?? $0 })
        guard swapped != key.text else { return [] }
        return index[swapped, default: []].map { ($0, 0) }
    }

    /// QWERTY letter keys and the ЙЦУКЕН letters on them, both ways.
    private static let otherLayout: [Character: Character] = {
        let latin = Array("qwertyuiopasdfghjklzxcvbnm")
        let cyrillic = Array("йцукенгшщзфывапролдячсмить")
        var table: [Character: Character] = [:]
        for (l, c) in zip(latin, cyrillic) { (table[l], table[c]) = (c, l) }
        return table
    }()
}

extension BookNames {
    /// A normalized name split for the edit search: its leading number and the letters after it.
    struct SearchKey: Sendable {
        let text: String
        let number: Substring
        /// The Unicode scalars after the number: normalized names are precomposed, one per letter.
        let letters: [UInt32]
        /// The letters as a set of 64 bits, one per letter modulo 64. Each edit adds at most one
        /// letter to the set and takes at most one away, so two names `k` edits apart differ by at
        /// most `k` bits each way: a quick way to skip most names before counting edits.
        let letterSet: UInt64

        init(_ text: String) {
            self.text = text
            number = text.prefix(while: \.isWholeNumber)
            letters = text.dropFirst(number.count).unicodeScalars.map(\.value)
            letterSet = letters.reduce(0) { $0 | 1 << ($1 % 64) }
        }
    }
}
