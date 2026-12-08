import Foundation

/// Finds the book for a name or short form in Russian, Ukrainian or English.
///
/// Matching is exact after normalizing, which happens inside: case, `ё`/`е`, stress marks, apostrophes,
/// dots, the ordinal of a numbered book (`1-е`, `1я`, `1st`, `I` all become `1`) and every space.
/// A name listed for several books is decided by the fixed table of usual meanings, or else gives
/// its candidates. The table can take in a loaded translation's own book names.
public struct BookNames: Sendable {
    public enum Match: Equatable, Sendable {
        case book(Book)
        /// The candidates, in canon order.
        case ambiguous([Book])
        case notFound
    }

    /// Each normalized name and its books.
    private(set) var index: [String: Set<Book>] = [:]
    /// `index`'s keys in the order of their UTF-8 bytes, so the keys that begin with a prefix
    /// are one run, found by a binary search.
    private var sortedKeys: [String] = []
    /// `index`'s keys split for the suggestions' edit search, by their leading number and then
    /// by the count of their letters.
    private(set) var searchKeys: [Substring: [Int: [SearchKey]]] = [:]
    private let preferred: [String: Book]

    /// `books`: every name and short form of each book. `preferred`: the usual meaning of a name
    /// that is listed for several books; each entry is also a name of its book.
    public init(books: [Book: [String]], preferred: [String: Book]) {
        var normalizedPreferred: [String: Book] = [:]
        for (name, book) in preferred {
            normalizedPreferred[Self.normalize(name)] = book
        }
        self.preferred = normalizedPreferred
        for (book, names) in books {
            for name in names { insert(name, for: book) }
        }
        for (name, book) in preferred { insert(name, for: book) }
        sortKeys()
    }

    /// The table in the core's resources (`book-names.json`).
    public static let standard: BookNames = {
        struct File: Decodable {
            var books: [String: [String]]
            var preferred: [String: String]
        }
        // A missing bundle is reported by `BundledTranslations.load`, which a caller runs first;
        // here it can only be a broken build.
        guard let bundle = ResourceBundle.bundle else {
            fatalError("No \(ResourceBundle.name) in \(ResourceBundle.places.map(\.path).joined(separator: " or ")).")
        }
        guard let url = bundle.url(forResource: "book-names", withExtension: "json", subdirectory: "Resources"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(File.self, from: data)
        else { fatalError("The bundled book-names.json is missing or unreadable.") }
        func book(_ code: String) -> Book {
            guard let book = Book(code: code) else { fatalError("book-names.json names an unknown book \(code).") }
            return book
        }
        return BookNames(
            books: Dictionary(uniqueKeysWithValues: file.books.map { (book($0.key), $0.value) }),
            preferred: file.preferred.mapValues(book)
        )
    }()

    public func match(_ text: String) -> Match {
        match(key: Self.normalize(text))
    }

    func match(key: String) -> Match {
        guard let books = index[key], !books.isEmpty else { return .notFound }
        if books.count == 1 { return .book(books.first!) }
        if let book = preferred[key] { return .book(book) }
        return .ambiguous(books.sorted())
    }

    /// A loaded translation's own book names. They match like the others and win no ties:
    /// a name another book already has becomes ambiguous unless the fixed table decides it.
    public func adding(_ names: [Book: String]) -> BookNames {
        var result = self
        for (book, name) in names { result.insert(name, for: book) }
        result.sortKeys()
        return result
    }

    /// Every book name of a loaded translation, added as `adding(_ names:)` adds them.
    public func adding(_ source: any VerseSource) -> BookNames {
        adding(Dictionary(uniqueKeysWithValues: Book.all.compactMap { book in source.bookName(book).map { (book, $0) } }))
    }

    /// The books that have a name beginning with `prefix`, normalized like every name, each once,
    /// best first: the book `match` gives for `prefix` itself, then by the length of the book's
    /// shortest such name, then in canon order. A number alone is the start of a numbered book's
    /// name (`1`, the start of `1 Кор`): the numbered books (`1SA` … `3JN`) with a name of that
    /// number and a letter after it, so not Genesis for its Ukrainian `1 книга Мойсеева`. Empty
    /// text gives none.
    public func books(withNamePrefix prefix: String) -> [Book] {
        let key = Self.normalize(prefix)
        guard !key.isEmpty else { return [] }
        let isNumber = key.allSatisfy(\.isWholeNumber)
        var shortest: [Book: Int] = [:]
        for name in names(withPrefix: key) where !isNumber || name.dropFirst(key.count).first?.isLetter == true {
            for book in index[name, default: []] where !isNumber || book.code.first?.isNumber == true {
                shortest[book] = min(shortest[book] ?? .max, name.count)
            }
        }
        let exact: Book? = if case .book(let book) = match(key: key) { book } else { nil }
        return shortest.keys.sorted { a, b in
            (a == exact ? 0 : 1, shortest[a]!, a.number) < (b == exact ? 0 : 1, shortest[b]!, b.number)
        }
    }

    /// The normalized names that begin with `key`, found by a binary search over `sortedKeys`.
    func names(withPrefix key: String) -> ArraySlice<String> {
        let bytes = Array(key.utf8)
        var (low, high) = (0, sortedKeys.count)
        while low < high {
            let middle = (low + high) / 2
            if sortedKeys[middle].utf8.lexicographicallyPrecedes(bytes) { low = middle + 1 } else { high = middle }
        }
        var end = low
        while end < sortedKeys.count, sortedKeys[end].utf8.starts(with: bytes) { end += 1 }
        return sortedKeys[low..<end]
    }

    private mutating func sortKeys() {
        sortedKeys = index.keys.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
        searchKeys = [:]
        for key in sortedKeys.map(SearchKey.init) {
            searchKeys[key.number, default: [:]][key.letters.count, default: []].append(key)
        }
    }

    // MARK: - List markers

    /// The ways a name can be read: as typed, and without a leading list marker pasted from a
    /// numbered list (`1.`, `12)`, `(3)`) when it has one. `1 Ин` has no marker.
    static func readings(of name: String) -> [String] {
        guard let marker = name.prefixMatch(of: listMarker) else { return [name] }
        return [name, String(name[marker.range.upperBound...])]
    }

    /// `1.`, `12)`, `(3)` and the spaces after it.
    nonisolated(unsafe) private static let listMarker = #/^(?:[0-9]+[.)]|\([0-9]+\))\s*/#

    private mutating func insert(_ name: String, for book: Book) {
        let key = Self.normalize(name)
        guard !key.isEmpty else { return }
        index[key, default: []].insert(book)
    }

    // MARK: - Normalizing

    /// Combining stress marks (grave, acute and their tone-mark twins); `й` and `ї` keep theirs.
    private static let stressMarks: Set<Unicode.Scalar> = ["\u{300}", "\u{301}", "\u{340}", "\u{341}"]
    private static let apostrophes: Set<Character> = ["\u{2019}", "\u{2BC}", "\u{2018}", "`", "\u{2B9}"]
    /// `1-е `, `1я `, `1st `, `II `, `І ` (Cyrillic): a number or a Roman numeral, any ending, then a space.
    nonisolated(unsafe) private static let spacedOrdinal =
        #/^(\d+|[iі]{1,3}|[iі]v)(?:-?(?:ое|ая|ой|ше|ге|тє|е|я|й|а|st|nd|rd|th))?\s+/#.ignoresCase()
    /// `1-яЦарств`, `1яЦарств`, `1stJohn`: an ending glued to a capitalized name. Only a lower-case
    /// ending before a capital counts, so the `Е` of `1Ездры` and the `th` of `1thess` stay letters.
    nonisolated(unsafe) private static let gluedOrdinal = #/^(\d+)-?(?:ое|ая|ой|ше|ге|тє|е|я|й|а|st|nd|rd|th)(?=\p{Lu})/#
    /// `1-Кор`: a hyphen straight after the number.
    nonisolated(unsafe) private static let hyphenedNumber = #/^(\d+)-(?=\p{L})/#

    /// The same for table entries and for input, so they meet in one dictionary key.
    static func normalize(_ text: String) -> String {
        var scalars = String.UnicodeScalarView()
        for scalar in text.decomposedStringWithCanonicalMapping.unicodeScalars
        where !stressMarks.contains(scalar) {
            scalars.append(scalar)
        }
        var result = String(String(scalars).precomposedStringWithCanonicalMapping.compactMap { character -> Character? in
            switch character {
            case "ё": "е"
            case "Ё": "Е"
            case ".": nil
            case _ where apostrophes.contains(character): "'"
            default: character
            }
        })
        result = result.trimmingCharacters(in: .whitespacesAndNewlines)
        // A leading ordinal becomes its number. Case still matters here (see `gluedOrdinal`).
        for pattern in [spacedOrdinal, gluedOrdinal, hyphenedNumber] {
            if let ordinal = result.prefixMatch(of: pattern) {
                result = number(String(ordinal.output.1)) + result[ordinal.range.upperBound...]
                break
            }
        }
        return String(result.lowercased().filter { !$0.isWhitespace })
    }

    /// `12` stays; a Roman numeral, in Latin or Cyrillic letters, becomes its digit.
    private static func number(_ text: String) -> String {
        let latin = text.lowercased().replacingOccurrences(of: "і", with: "i")
        return ["i": "1", "ii": "2", "iii": "3", "iv": "4"][latin] ?? text
    }
}
