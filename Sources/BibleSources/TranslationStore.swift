import Foundation
import SlidesCore

/// Why the store didn't keep a choice. Each says itself in one sentence.
public enum TranslationStoreError: ExplainedError, Equatable {
    /// The file was written by a newer version of the app; it is left as it is.
    case newerFormat
    /// The file couldn't be written; the old one is as it was.
    case writeFailed(String)
    /// The folder now lies inside ProPresenter's folders (PL-2): the refusal's own sentence.
    case refused(String)

    public func sentence(themeFile: String) -> String {
        switch self {
        case .newerFormat: "the saved translation choices are from a newer version of the app, so they can't be changed here"
        case .writeFailed(let reason): "the translation choices can't be saved: \(reason)"
        case .refused(let sentence): sentence
        }
    }
}

/// The app's own translations folder (`~/Library/Application Support/Bible Slides/Translations/`;
/// tests give a temporary one), never inside ProPresenter's folders. It keeps `choices.json`
/// (`formatVersion` 1): the numbering chosen for each installed Bible, by ID. The imported
/// translations will live beside it in `imported/` (SRC-5, not built yet), so no imported ID can
/// name the choices' file. Like the presets store, it reads the file afresh on every call and
/// writes it whole and atomically; a newer version's file is never changed.
public struct TranslationStore: Sendable {
    public let folder: URL
    public let home: URL

    private static let formatVersion = 1
    private var file: URL { folder.appendingPathComponent("choices.json") }

    /// Refuses a folder inside ProPresenter's folders (PL-2), before anything is created. The
    /// folder itself is created on the first write.
    public init(folder: URL, home: URL) throws(OutputLocation.Refusal) {
        try OutputLocation.check(folder, home: home)
        self.folder = folder
        self.home = home
    }

    /// The numbering chosen for `id`; nil when none was, or the file can't be read.
    public func scheme(for id: String) -> String? {
        read().schemes[id]
    }

    public func setScheme(_ scheme: String, for id: String) throws(TranslationStoreError) {
        var contents = read()
        if contents.isNewer { throw .newerFormat }
        contents.schemes[id] = scheme
        do {
            try OutputLocation.check(folder, home: home)
        } catch {
            throw .refused(error.sentence(file: file, home: home))
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        do {
            let data = try encoder.encode(Shape(formatVersion: Self.formatVersion, schemes: contents.schemes))
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: file, options: .atomic)
        } catch {
            throw .writeFailed(error.localizedDescription)
        }
    }

    private struct Shape: Codable {
        var formatVersion: Int
        var schemes: [String: String]
    }

    private struct VersionOnly: Decodable {
        var formatVersion: Int
    }

    /// A missing or unreadable file has no choices; a newer version's is not read; a scheme not in
    /// `TranslationCatalog.schemes` is left out.
    private func read() -> (schemes: [String: String], isNewer: Bool) {
        guard let data = try? Data(contentsOf: file),
              let version = try? JSONDecoder().decode(VersionOnly.self, from: data) else { return ([:], false) }
        guard version.formatVersion <= Self.formatVersion else { return ([:], true) }
        // A hand-edited value the app has no numbering table for is dropped.
        let schemes = (try? JSONDecoder().decode(Shape.self, from: data))?.schemes ?? [:]
        return (schemes.filter { TranslationCatalog.schemes.contains($0.value) }, false)
    }
}
