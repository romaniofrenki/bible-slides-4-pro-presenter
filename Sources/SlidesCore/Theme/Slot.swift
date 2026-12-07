/// A place for text on a slide: the verse or the reference, in language 1 or 2.
public struct Slot: Hashable, Sendable, Codable {
    public enum Role: String, Codable, Sendable {
        case verse, reference
    }

    public enum Language: Int, Codable, Sendable {
        case first = 1, second = 2
    }

    public var role: Role
    public var language: Language

    public init(role: Role, language: Language) {
        self.role = role
        self.language = language
    }
}

extension Slot: Comparable {
    /// Language 1 before language 2; within a language, the verse before the reference.
    public static func < (lhs: Slot, rhs: Slot) -> Bool {
        (lhs.language.rawValue, lhs.role.rank) < (rhs.language.rawValue, rhs.role.rank)
    }
}

private extension Slot.Role {
    var rank: Int {
        switch self {
        case .verse: 0
        case .reference: 1
        }
    }
}
