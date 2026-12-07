import Foundation

/// The public-domain translations that ship in the core's resources, one JSON file each
/// (`Resources/translations/<id>.json`, written by `TranslationData.encoded()`).
public enum BundledTranslations {
    public enum LoadError: ExplainedError, Equatable {
        case unknownID(String)
        /// The ID is listed but its file isn't in the resources: a broken build.
        case missingFile(String)
        /// No place holds the core's resource bundle (`name`), for example a tool copied
        /// without the bundle that sits next to it; `lookedIn` are the folders tried.
        case noResourceBundle(name: String, lookedIn: [String])

        public func sentence(themeFile: String) -> String {
            switch self {
            case .unknownID(let id):
                "no bundled translation \"\(id)\"; the bundled ones: \(BundledTranslations.ids.joined(separator: ", "))"
            case .missingFile(let id):
                "the bundled translation \"\(id)\" is missing from the tool's resources"
            case .noResourceBundle(let name, let places):
                "the tool's resources are missing: no \(name) in \(Explanation.alternatives(places))"
            }
        }
    }

    /// The IDs of the bundled translations.
    public static let ids = ["russyn", "kjv"]

    /// Each bundled translation's name, by ID: the file's own (a test checks), known without
    /// loading the file.
    public static let names = ["russyn": "Синодальный перевод", "kjv": "King James Version"]

    /// Reads one bundled translation whole (a few megabytes). The caller keeps it.
    public static func load(_ id: String) throws -> TranslationData {
        guard ids.contains(id) else { throw LoadError.unknownID(id) }
        guard let bundle = ResourceBundle.bundle else {
            throw LoadError.noResourceBundle(name: ResourceBundle.name, lookedIn: ResourceBundle.places.map(\.path))
        }
        guard let url = bundle.url(forResource: id, withExtension: "json", subdirectory: "Resources/translations") else {
            throw LoadError.missingFile(id)
        }
        return try TranslationData(decoding: Data(contentsOf: url))
    }
}
