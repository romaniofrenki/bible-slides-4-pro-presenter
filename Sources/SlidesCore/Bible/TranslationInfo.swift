/// How a translation numbers its verses: a scheme of the versification tables (`rsc`, `eng`)
/// plus this edition's own corrections, where it differs from the scheme's table.
public struct Numbering: Equatable, Sendable, Codable {
    /// One correction, in the tables' notation: the edition's verses (`PRO 13:15-26`) and the
    /// scheme's verses they are (`PRO 13:14-25`), or nil when they have no counterpart. Targets in
    /// several places are a comma list (`REV 12:18,REV 13:1`); a range stays within one chapter.
    public struct Correction: Equatable, Sendable, Codable {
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
}

/// What a translation is: its ID (`russyn`), its name, the short name shown on slides,
/// its language (`ru`) and its numbering.
public struct TranslationInfo: Equatable, Sendable, Codable {
    public var id: String
    public var name: String
    public var shortName: String
    public var language: String
    public var numbering: Numbering

    public init(id: String, name: String, shortName: String, language: String, numbering: Numbering) {
        self.id = id
        self.name = name
        self.shortName = shortName
        self.language = language
        self.numbering = numbering
    }
}
