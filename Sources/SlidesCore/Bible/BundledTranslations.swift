import Foundation

/// The public-domain translations that ship in the core's resources, one JSON file each
/// (`Resources/translations/<id>.json`, written by `TranslationData.encoded()`).
public enum BundledTranslations {
    public enum LoadError: Error, Equatable {
        case unknownID(String)
        /// The ID is listed but its file isn't in the resources: a broken build.
        case missingFile(String)
    }

    /// The IDs of the bundled translations.
    public static let ids = ["russyn"]

    /// Reads one bundled translation whole (a few megabytes). The caller keeps it.
    public static func load(_ id: String) throws -> TranslationData {
        guard ids.contains(id) else { throw LoadError.unknownID(id) }
        guard let url = Bundle.module.url(
            forResource: id, withExtension: "json", subdirectory: "Resources/translations"
        ) else { throw LoadError.missingFile(id) }
        return try TranslationData(decoding: Data(contentsOf: url))
    }
}
