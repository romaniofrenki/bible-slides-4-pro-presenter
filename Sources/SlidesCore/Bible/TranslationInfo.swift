import Foundation

/// How a translation numbers its verses: a scheme of the versification tables (`rsc`, `eng`)
/// plus this edition's own corrections, where it differs from the scheme's table.
public struct Numbering: Hashable, Sendable, Codable {
    /// One correction, in the tables' notation: the edition's verses (`PRO 13:15-26`) and the
    /// scheme's verses they are (`PRO 13:14-25`), or nil when they have no counterpart. Targets in
    /// several places are a comma list (`REV 12:18,REV 13:1`); a range stays within one chapter.
    public struct Correction: Hashable, Sendable, Codable {
        public var from: String
        public var to: String?

        public init(from: String, to: String?) {
            self.from = from
            self.to = to
        }

        // Written out even when nil, so the data file says "no counterpart" in so many words.
        public func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(from, forKey: .from)
            try container.encode(to, forKey: .to)
        }
    }

    public var scheme: String
    public var corrections: [Correction]

    public init(scheme: String, corrections: [Correction]) {
        self.scheme = scheme
        self.corrections = corrections
    }

    /// The guess for a translation whose numbering isn't given (imported, online): `rsc` for
    /// Russian and Ukrainian (`ru`, `uk`), `eng` for any other, with no corrections.
    public static func guessed(language: String) -> Numbering {
        Numbering(scheme: ["ru", "uk"].contains(language) ? "rsc" : "eng", corrections: [])
    }
}

/// What a translation is: its ID (`russyn`), its name, the short name shown on slides,
/// its language (`ru`), its numbering and, when its licence asks for one, its copyright notice.
public struct TranslationInfo: Equatable, Sendable, Codable {
    public var id: String
    public var name: String
    public var shortName: String
    public var language: String
    public var numbering: Numbering
    /// The copyright notice its licence asks to be shown with its text; nil for none. A nil isn't
    /// written, so the bundled data files' bytes don't change.
    public var attribution: String?

    public init(id: String, name: String, shortName: String, language: String, numbering: Numbering,
                attribution: String? = nil) {
        self.id = id
        self.name = name
        self.shortName = shortName
        self.language = language
        self.numbering = numbering
        self.attribution = attribution
    }
}

extension TranslationInfo {
    /// What follows a reference when the translation is named (OUT-13): a space and `shortName`
    /// in brackets, ` (KJV)`. A short name that already is in brackets (one balanced pair around
    /// the whole of it: `(KJV)`, not `(A) (B)`) keeps its own; an empty one (spaces only, too)
    /// gives the empty string, so nothing is appended.
    var nameAfterReference: String {
        let name = shortName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return "" }
        return Self.isBracketedWhole(name) ? " \(name)" : " (\(name))"
    }

    /// `text` opens with `(` whose matching `)` is its last character.
    private static func isBracketedWhole(_ text: String) -> Bool {
        guard text.first == "(" else { return false }
        var depth = 0
        for (index, character) in zip(text.indices, text) {
            if character == "(" { depth += 1 }
            if character == ")" { depth -= 1 }
            if depth == 0 { return index == text.index(before: text.endIndex) }
        }
        return false
    }
}
