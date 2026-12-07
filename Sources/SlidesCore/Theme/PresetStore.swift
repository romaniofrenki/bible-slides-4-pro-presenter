import Foundation

/// A named mapping kept by the presets store (TH-4): a `SlotPreset` with an ID of its own, the
/// theme file it was made for and the number of languages it serves.
public struct StoredPreset: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    /// The theme file it was made for, relative to the home folder (`~/Documents/…`) so the
    /// presets file can be carried to another Mac; a file outside the home folder by its path.
    public var themeFile: String
    /// 1 or 2.
    public var languages: Int
    public var preset: SlotPreset
    /// One of the two `Basic theme` presets, which can't be changed or removed. Never written.
    public var isBuiltIn: Bool

    public init(id: UUID, name: String, themeFile: String, languages: Int, preset: SlotPreset, isBuiltIn: Bool = false) {
        self.id = id
        self.name = name
        self.themeFile = themeFile
        self.languages = languages
        self.preset = preset
        self.isBuiltIn = isBuiltIn
    }

    /// The church's theme file, where the app and the command-line tool look by default.
    public static let basicThemeFile = "~/Documents/ProPresenter/Themes/Basic theme/Theme"

    /// `SlotPreset.basicThemeSingle` and `.basicThemeDouble`, with fixed IDs.
    public static let builtIns = [
        StoredPreset(
            id: UUID(uuidString: "0E070007-0000-4000-8000-0000000000B1")!, name: SlotPreset.basicThemeSingle.name,
            themeFile: basicThemeFile, languages: 1, preset: .basicThemeSingle, isBuiltIn: true
        ),
        StoredPreset(
            id: UUID(uuidString: "0E070007-0000-4000-8000-0000000000B2")!, name: SlotPreset.basicThemeDouble.name,
            themeFile: basicThemeFile, languages: 2, preset: .basicThemeDouble, isBuiltIn: true
        ),
    ]

    private enum CodingKeys: String, CodingKey {
        case id, name, themeFile, languages, preset
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        themeFile = try container.decode(String.self, forKey: .themeFile)
        languages = try container.decode(Int.self, forKey: .languages)
        guard languages == 1 || languages == 2 else {
            throw DecodingError.dataCorruptedError(forKey: .languages, in: container, debugDescription: "Not 1 or 2.")
        }
        preset = try container.decode(SlotPreset.self, forKey: .preset)
        isBuiltIn = false
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(themeFile, forKey: .themeFile)
        try container.encode(languages, forKey: .languages)
        try container.encode(preset, forKey: .preset)
    }
}

/// Why the store didn't change a preset. Each says itself in one sentence.
public enum PresetStoreError: ExplainedError, Equatable {
    /// The preset with this name is built in.
    case builtIn(String)
    case notFound(UUID)
    /// Another preset for the same theme file and number of languages has this name.
    case nameInUse(String)
    case emptyName
    /// The file couldn't be written; the old one is as it was.
    case writeFailed(String)
    /// The file was written by a newer version of the app; it is left as it is.
    case newerFormat
    /// A preset serves 1 or 2 languages.
    case unsupportedLanguages(Int)
    /// The folder now lies inside ProPresenter's folders (PL-2): the refusal's own sentence.
    case refused(String)

    public func sentence(themeFile: String) -> String {
        switch self {
        case .newerFormat: "the saved presets are from a newer version of the app, so they can't be changed here"
        case .unsupportedLanguages(let count): "a preset serves 1 or 2 languages, not \(count)"
        case .refused(let sentence): sentence
        case .builtIn(let name): "the preset \"\(name)\" is built in and can't be changed or removed"
        case .notFound: "the preset is no longer saved"
        case .nameInUse(let name): "a preset named \"\(name)\" already exists for this theme"
        case .emptyName: "a preset needs a name"
        case .writeFailed(let reason): "the presets can't be saved: \(reason)"
        }
    }
}

/// The saved presets (TH-4): one JSON file, `presets.json`, in a folder it is given (the app's
/// own; tests give a temporary one), never inside ProPresenter's folders. The two built-in
/// presets come first and are never written. Every call reads the file afresh; every change
/// writes it whole and atomically, so a failed write leaves the old file as it was. A file from a
/// newer version of the app is never changed. Changes aren't coordinated between instances: two
/// stores changing the file at once lose one change, so a process keeps one store.
public struct PresetStore: Sendable {
    public let folder: URL
    /// What `~` in a stored theme file means.
    public let home: URL

    private static let formatVersion = 1
    private var file: URL { folder.appendingPathComponent("presets.json") }
    /// Where a file that couldn't be read is kept when the store next writes over it.
    private var unreadableCopy: URL { folder.appendingPathComponent("presets (unreadable).json") }

    /// Refuses a folder inside ProPresenter's folders (PL-2), before anything is created. The
    /// folder itself is created on the first change.
    public init(folder: URL, home: URL) throws(OutputLocation.Refusal) {
        try OutputLocation.check(folder, home: home)
        self.folder = folder
        self.home = home
    }

    /// The built-in presets, then the saved ones in the file's order. A missing file is no
    /// problem; a file or entries that can't be read are left out and said in one sentence.
    public func load() -> (presets: [StoredPreset], problem: String?) {
        let read = readFile()
        return (StoredPreset.builtIns + read.saved, read.problem)
    }

    /// The presets made for `themeFile` (the same file, however the path is written) and
    /// `languages`, built-ins included.
    public func presets(for themeFile: URL, languages: Int) -> [StoredPreset] {
        load().presets.filter { $0.languages == languages && sameFile(expanded($0.themeFile), themeFile) }
    }

    public func add(_ preset: SlotPreset, name: String, themeFile: URL, languages: Int) throws(PresetStoreError) -> StoredPreset {
        guard languages == 1 || languages == 2 else { throw .unsupportedLanguages(languages) }
        var saved = try readForChange()
        let stored = StoredPreset(
            id: UUID(), name: try checkedName(name, for: nil, among: saved.saved, themeFile: homeRelative(themeFile), languages: languages),
            themeFile: homeRelative(themeFile), languages: languages, preset: preset
        )
        saved.saved.append(stored)
        try write(saved)
        return stored
    }

    public func rename(_ id: UUID, to name: String) throws(PresetStoreError) {
        var saved = try readForChange()
        let index = try indexOfSaved(id, in: saved.saved)
        let current = saved.saved[index]
        saved.saved[index].name = try checkedName(
            name, for: id, among: saved.saved, themeFile: current.themeFile, languages: current.languages
        )
        try write(saved)
    }

    public func replace(_ id: UUID, with preset: SlotPreset) throws(PresetStoreError) {
        var saved = try readForChange()
        saved.saved[try indexOfSaved(id, in: saved.saved)].preset = preset
        try write(saved)
    }

    public func delete(_ id: UUID) throws(PresetStoreError) {
        var saved = try readForChange()
        saved.saved.remove(at: try indexOfSaved(id, in: saved.saved))
        try write(saved)
    }

    // MARK: - Reading and writing the file

    private struct Contents {
        var saved: [StoredPreset]
        var problem: String?
        /// Written by a newer version of the app: never changed.
        var isNewer = false
    }

    private struct FileShape: Codable {
        var formatVersion: Int
        var presets: [StoredPreset]
    }

    private struct LenientShape: Decodable {
        var formatVersion: Int
        var presets: [Lenient]
    }

    /// One entry that is left out, instead of failing the whole file, when it can't be read.
    private struct Lenient: Decodable {
        var preset: StoredPreset?
        init(from decoder: any Decoder) throws {
            preset = try? StoredPreset(from: decoder)
        }
    }

    private struct VersionOnly: Decodable {
        var formatVersion: Int
    }

    private func readFile() -> Contents {
        let unreadable = "the saved presets in \"\(file.lastPathComponent)\" can't be read; only the built-in presets are offered"
        guard FileManager.default.fileExists(atPath: file.path) else { return Contents(saved: []) }
        guard let data = try? Data(contentsOf: file),
              let version = try? JSONDecoder().decode(VersionOnly.self, from: data) else {
            return Contents(saved: [], problem: unreadable)
        }
        guard version.formatVersion <= Self.formatVersion else {
            return Contents(saved: [], problem: "the saved presets in \"\(file.lastPathComponent)\" are from a newer "
                + "version of the app; only the built-in presets are offered", isNewer: true)
        }
        guard let shape = try? JSONDecoder().decode(LenientShape.self, from: data) else {
            return Contents(saved: [], problem: unreadable)
        }

        var saved: [StoredPreset] = []
        var seen = Set(StoredPreset.builtIns.map(\.id))
        for entry in shape.presets {
            guard let preset = entry.preset, seen.insert(preset.id).inserted else { continue }
            saved.append(preset)
        }
        let left = shape.presets.count - saved.count
        let problem = switch left {
        case 0: nil as String?
        case 1: "1 saved preset in \"\(file.lastPathComponent)\" can't be read and is left out"
        default: "\(left) saved presets in \"\(file.lastPathComponent)\" can't be read and are left out"
        }
        return Contents(saved: saved, problem: problem)
    }

    /// The file's presets, to be changed and written back; never a newer version's file.
    private func readForChange() throws(PresetStoreError) -> Contents {
        let contents = readFile()
        if contents.isNewer { throw .newerFormat }
        return contents
    }

    /// Writes the saved presets atomically, after checking the folder again (PL-2): it may have
    /// become a link since the store was made. A file that couldn't be read wholly is first kept
    /// aside, unless an earlier one already is, so the first breakage is never lost.
    private func write(_ contents: Contents) throws(PresetStoreError) {
        do {
            try OutputLocation.check(folder, home: home)
        } catch {
            throw .refused(error.sentence(file: file, home: home))
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        do {
            let data = try encoder.encode(FileShape(formatVersion: Self.formatVersion, presets: contents.saved))
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            if contents.problem != nil, !FileManager.default.fileExists(atPath: unreadableCopy.path) {
                try Data(contentsOf: file).write(to: unreadableCopy, options: .atomic)
            }
            try data.write(to: file, options: .atomic)
        } catch {
            throw .writeFailed(error.localizedDescription)
        }
    }

    // MARK: - Names, IDs and theme files

    private func indexOfSaved(_ id: UUID, in saved: [StoredPreset]) throws(PresetStoreError) -> Int {
        if let builtIn = StoredPreset.builtIns.first(where: { $0.id == id }) { throw .builtIn(builtIn.name) }
        guard let index = saved.firstIndex(where: { $0.id == id }) else { throw .notFound(id) }
        return index
    }

    /// The name trimmed, unless it is empty or another preset for the same theme file and
    /// languages has it (in any letter case).
    private func checkedName(
        _ name: String, for id: UUID?, among saved: [StoredPreset], themeFile: String, languages: Int
    ) throws(PresetStoreError) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw .emptyName }
        let file = expanded(themeFile)
        let clash = (StoredPreset.builtIns + saved).contains { other in
            other.id != id && other.languages == languages
                && other.name.caseInsensitiveCompare(trimmed) == .orderedSame
                && sameFile(expanded(other.themeFile), file)
        }
        if clash { throw .nameInUse(trimmed) }
        return trimmed
    }

    /// `~/…` when the file is in the home folder (as written, or resolved as `OutputLocation`
    /// resolves paths); otherwise its path.
    private func homeRelative(_ url: URL) -> String {
        let path = url.standardizedFileURL.path, homePath = home.standardizedFileURL.path
        let prefix = homePath.hasSuffix("/") ? homePath : homePath + "/"
        if path.hasPrefix(prefix) { return "~/" + path.dropFirst(prefix.count) }
        let resolved = OutputLocation.resolved(url), resolvedHome = OutputLocation.resolved(home)
        if resolved.count > resolvedHome.count, OutputLocation.isInside(resolved, resolvedHome) {
            return "~/" + resolved.dropFirst(resolvedHome.count).joined(separator: "/")
        }
        return path
    }

    private func expanded(_ path: String) -> URL {
        path.hasPrefix("~/") ? home.appendingPathComponent(String(path.dropFirst(2))) : URL(fileURLWithPath: path)
    }

    /// The same file as `OutputLocation` compares paths: `.`, `..` and links resolved, letter
    /// case ignored (the Mac's file system ignores it).
    private func sameFile(_ a: URL, _ b: URL) -> Bool {
        let first = OutputLocation.resolved(a), second = OutputLocation.resolved(b)
        return first.count == second.count && OutputLocation.isInside(first, second)
    }
}
