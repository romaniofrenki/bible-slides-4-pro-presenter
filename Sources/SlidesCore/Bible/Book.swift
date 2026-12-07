/// One of the 66 books of the Protestant canon, by its number (1–66) and its USFM code.
/// Display names are never part of it: they belong to a translation, or to `BookNames`.
public struct Book: Hashable, Sendable, Comparable {
    /// 1...66, in Protestant order: GEN = 1, MAL = 39, MAT = 40, REV = 66.
    public let number: Int

    public init?(number: Int) {
        guard Self.codes.indices.contains(number - 1) else { return nil }
        self.number = number
    }

    /// The exact upper-case USFM code (`GEN`, `1SA`, `REV`).
    public init?(code: String) {
        guard let index = Self.codes.firstIndex(of: code) else { return nil }
        self.number = index + 1
    }

    /// The USFM code: `GEN` … `REV`.
    public var code: String { Self.codes[number - 1] }

    /// Obadiah, Philemon, 2 John, 3 John and Jude: `Иуд 3` is then verse 3.
    public var hasOneChapter: Bool { Self.oneChapter.contains(code) }

    /// The 66 books in order.
    public static let all: [Book] = (1...66).map { Book(number: $0)! }

    public static func < (lhs: Book, rhs: Book) -> Bool { lhs.number < rhs.number }

    private static let codes = [
        "GEN", "EXO", "LEV", "NUM", "DEU", "JOS", "JDG", "RUT", "1SA", "2SA",
        "1KI", "2KI", "1CH", "2CH", "EZR", "NEH", "EST", "JOB", "PSA", "PRO",
        "ECC", "SNG", "ISA", "JER", "LAM", "EZK", "DAN", "HOS", "JOL", "AMO",
        "OBA", "JON", "MIC", "NAM", "HAB", "ZEP", "HAG", "ZEC", "MAL",
        "MAT", "MRK", "LUK", "JHN", "ACT", "ROM", "1CO", "2CO", "GAL", "EPH",
        "PHP", "COL", "1TH", "2TH", "1TI", "2TI", "TIT", "PHM", "HEB", "JAS",
        "1PE", "2PE", "1JN", "2JN", "3JN", "JUD", "REV",
    ]

    private static let oneChapter: Set = ["OBA", "PHM", "2JN", "3JN", "JUD"]
}

/// Stored as its code (`"JHN"`), so data files stay readable.
extension Book: Codable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let code = try container.decode(String.self)
        guard let book = Book(code: code) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "No book has the code \(code).")
        }
        self = book
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(code)
    }
}
