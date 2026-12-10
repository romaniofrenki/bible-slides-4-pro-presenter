import Foundation
import SlidesCore

/// Why the store didn't keep a choice or an imported translation. Each says itself in one sentence.
public enum TranslationStoreError: ExplainedError, Equatable {
    /// The file was written by a newer version of the app; it is left as it is.
    case newerFormat
    /// The file couldn't be written; the old one is as it was.
    case writeFailed(String)
    /// The folder now lies inside ProPresenter's folders (PL-2): the refusal's own sentence.
    case refused(String)
    /// An ID that could name another file or leave the folder: only lowercase letters, digits and `-`.
    case badID(String)
    /// `<folder>/imported` is a symbolic link (its path): nothing is written or removed through it.
    case importedIsALink(String)
    /// An imported translation's file couldn't be written; the old one is as it was.
    case keepFailed(file: String, reason: String)
    case removeFailed(file: String, reason: String)

    public func sentence(themeFile: String) -> String {
        switch self {
        case .newerFormat: "the saved translation choices are from a newer version of the app, so they can't be changed here"
        case .writeFailed(let reason): "the translation choices can't be saved: \(reason)"
        case .refused(let sentence): sentence
        case .badID(let id): "the ID \"\(id)\" can't name a file: only lowercase letters, digits and \"-\""
        case .importedIsALink(let folder):
            "refused: the folder for imported translations \"\(folder)\" is a symbolic link, and translations are only kept in a real folder"
        case .keepFailed(let file, let reason): "the imported translation \"\(file)\" can't be saved: \(reason)"
        case .removeFailed(let file, let reason): "the imported translation \"\(file)\" can't be removed: \(reason)"
        }
    }
}

/// The app's own translations folder (`~/Library/Application Support/Bible Slides/Translations/`;
/// tests give a temporary one), never inside ProPresenter's folders. It keeps `choices.json`
/// (`formatVersion` 1): the numbering chosen for each installed Bible and online translation, by
/// ID; and each imported translation as `imported/<id>.json`, the app's own translation file, so no
/// imported ID can name the choices' file. An ID is lowercase letters, digits and `-` only, so none leaves the folder.
/// Like the presets store, it reads the files afresh on every call and writes each whole and
/// atomically; a newer version's choices are never changed. It writes nothing else, and nothing
/// through an `imported` folder that is a symbolic link.
public struct TranslationStore: Sendable {
    public let folder: URL
    public let home: URL

    private static let formatVersion = 1
    private var file: URL { folder.appendingPathComponent("choices.json") }
    private var importedFolder: URL { folder.appendingPathComponent("imported") }

    /// Refuses a folder inside ProPresenter's folders (PL-2), before anything is created. The
    /// folder itself is created on the first write.
    public init(folder: URL, home: URL) throws(OutputLocation.Refusal) {
        try OutputLocation.check(folder, home: home)
        self.folder = folder
        self.home = home
    }

    /// Whether `id` can name an imported file: lowercase ASCII letters, digits and `-`, not empty.
    static func isValidID(_ id: String) -> Bool {
        !id.isEmpty && id.allSatisfy { ("a"..."z").contains($0) || ("0"..."9").contains($0) || $0 == "-" }
    }

    // MARK: - The numbering choices

    /// The numbering chosen for `id`; nil when none was, or the file can't be read.
    public func scheme(for id: String) -> String? {
        read().schemes[id]
    }

    public func setScheme(_ scheme: String, for id: String) throws(TranslationStoreError) {
        var contents = read()
        if contents.isNewer { throw .newerFormat }
        contents.schemes[id] = scheme
        try refuseInsideProPresenter(folder, file: file)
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

    // MARK: - The imported translations

    /// The IDs of the files in `imported/` whose names an ID can make, sorted; none when the folder
    /// is missing or is a symbolic link.
    public func importedIDs() -> [String] {
        guard !isLink(importedFolder) else { return [] }
        let names = (try? FileManager.default.contentsOfDirectory(atPath: importedFolder.path)) ?? []
        return names.filter { $0.hasSuffix(".json") }.map { String($0.dropLast(5)) }.filter(Self.isValidID).sorted()
    }

    /// The imported translation's file, read with the import's checks.
    public func imported(_ id: String) throws(TranslationImportError) -> TranslationData {
        try TranslationImport.translationFile(at: importedFolder.appendingPathComponent("\(id).json"))
    }

    /// Writes `imported/<id>.json` whole and atomically: a new translation, or one whose numbering changed.
    public func keep(_ data: TranslationData) throws(TranslationStoreError) {
        let target = try importedFile(data.info.id)
        let bytes: Data
        do {
            bytes = try data.encoded()
            try FileManager.default.createDirectory(at: importedFolder, withIntermediateDirectories: true)
        } catch {
            throw .keepFailed(file: target.lastPathComponent, reason: error.localizedDescription)
        }
        // Checked again once made: a link put there meanwhile is never written through.
        if isLink(importedFolder) { throw .importedIsALink(importedFolder.path) }
        do {
            try bytes.write(to: target, options: .atomic)
        } catch {
            throw .keepFailed(file: target.lastPathComponent, reason: error.localizedDescription)
        }
    }

    /// Deletes `imported/<id>.json`.
    public func removeImported(_ id: String) throws(TranslationStoreError) {
        let target = try importedFile(id)
        do {
            try FileManager.default.removeItem(at: target)
        } catch {
            throw .removeFailed(file: target.lastPathComponent, reason: error.localizedDescription)
        }
    }

    /// `imported/<id>.json`, after the checks every write and removal makes: the ID, the folders
    /// outside ProPresenter's, and `imported` not a symbolic link.
    private func importedFile(_ id: String) throws(TranslationStoreError) -> URL {
        guard Self.isValidID(id) else { throw .badID(id) }
        let target = importedFolder.appendingPathComponent("\(id).json")
        try refuseInsideProPresenter(folder, file: target)
        if isLink(importedFolder) { throw .importedIsALink(importedFolder.path) }
        try refuseInsideProPresenter(importedFolder, file: target)
        return target
    }

    private func refuseInsideProPresenter(_ folder: URL, file: URL) throws(TranslationStoreError) {
        do {
            try OutputLocation.check(folder, home: home)
        } catch {
            throw .refused(error.sentence(file: file, home: home))
        }
    }

    /// Whether `url` itself is a symbolic link (`lstat`: the link is not followed).
    private func isLink(_ url: URL) -> Bool {
        var info = stat()
        return lstat(url.path, &info) == 0 && info.st_mode & S_IFMT == S_IFLNK
    }

    // MARK: - The choices' file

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
