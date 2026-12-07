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
