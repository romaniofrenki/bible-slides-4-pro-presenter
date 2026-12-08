import Foundation
import SlidesCore

/// Why the catalog didn't load a source or keep a numbering. Each says itself in one sentence.
public enum TranslationCatalogError: ExplainedError, Equatable {
    case unknownID(String)
    /// A bundled translation's numbering comes with it; its name.
    case schemeFixed(String)
    /// Not one of `TranslationCatalog.schemes`.
    case unknownScheme(String)

    public func sentence(themeFile: String) -> String {
        switch self {
        case .unknownID(let id): "no translation \"\(id)\""
        case .schemeFixed(let name): "the numbering of \"\(name)\" is fixed: it comes with the app"
        case .unknownScheme(let scheme):
            "no numbering \"\(scheme)\"; the numberings: \(TranslationCatalog.schemes.joined(separator: ", "))"
        }
    }
}

/// The one place the app and the command-line tool ask for translations: every source in its
/// group, its state, loading, and the numbering choice. The bundled translations come from the
/// core's bundle; ProPresenter's installed Bibles from the folders it is given, always through
/// `RVBibleReader`'s copies. (The imported group, SRC-5, is not built yet.) An actor, so the app
/// calls it off the main actor and two calls never race on the store.
public actor TranslationCatalog {
    public struct Entry: Equatable, Sendable {
        public enum Group: Sendable {
            case bundled, proPresenter, imported
        }

        public enum State: Equatable, Sendable {
            case available
            /// Why it can't be used, in one sentence.
            case unavailable(String)
        }

        public var id: String
        public var name: String
        public var shortName: String
        public var language: String
        public var group: Group
        /// The numbering in use: `rsc` or `eng`.
        public var scheme: String
        /// False for a bundled translation, whose numbering comes with it.
        public var schemeCanChange: Bool
        public var state: State
        /// What was read as a gap or left out, and why; empty until the source has been loaded.
        public var notes: [String]
    }

    /// The numbering schemes an installed or imported source can take.
    public static let schemes = ["rsc", "eng"]

    private let folders: [URL]
    private let cacheFolder: URL
    private let store: TranslationStore

    /// The bundled translations' info, read once.
    private var bundled: [String: Result<TranslationInfo, any Error>] = [:]
    /// The installed Bibles found by the last listing, by ID.
    private var installed: [String: Installed] = [:]
    /// The sentence of a load that failed, by ID: the entry is unavailable from then on.
    private var failures: [String: String] = [:]
    /// The notes of a loaded source, by ID.
    private var notes: [String: [String]] = [:]

    private struct Installed {
        var file: URL
        /// The file's modification date and size when it was listed: a changed file is listed again.
        var stamp: [FileAttributeKey: AnyHashable]
        var metadata: Result<RVBibleMetadata, RVBibleError>
    }

    /// `proPresenterFolders`: the two Bible folders, the user's first; `cacheFolder`: where copies
    /// are read. Copies left in the cache by a crash are removed now.
    public init(proPresenterFolders: [URL], cacheFolder: URL, store: TranslationStore) {
        folders = proPresenterFolders
        self.cacheFolder = cacheFolder
        self.store = store
        RVBibleReader.removeLeftoverCopies(cacheFolder: cacheFolder)
    }

    /// Every source: the bundled first, then ProPresenter's, each group by name. Lists the
    /// installed Bibles afresh, reading a file again only when it changed.
    public func entries() async -> [Entry] {
        await listInstalled()
        let bundledEntries = BundledTranslations.ids.map { id in
            let name = BundledTranslations.names[id] ?? id
            switch bundledInfo(id) {
            case .success(let info):
                return Entry(id: id, name: info.name, shortName: info.shortName, language: info.language, group: .bundled,
                             scheme: info.numbering.scheme, schemeCanChange: false, state: .available, notes: [])
            case .failure(let error):
                return Entry(id: id, name: name, shortName: id, language: "", group: .bundled, scheme: "",
                             schemeCanChange: false, state: .unavailable(Explanation.sentence(of: error, themeFile: "")), notes: [])
            }
        }
        let installedEntries = installed.map { id, bible in
            switch bible.metadata {
            case .success(let metadata):
                return Entry(id: id, name: metadata.name, shortName: metadata.shortName, language: metadata.language,
                             group: .proPresenter, scheme: store.scheme(for: id) ?? metadata.scheme, schemeCanChange: true,
                             state: failures[id].map(Entry.State.unavailable) ?? .available, notes: notes[id] ?? [])
            case .failure(let error):
                let name = bible.file.deletingPathExtension().lastPathComponent
                return Entry(id: id, name: name, shortName: name, language: "", group: .proPresenter,
                             scheme: store.scheme(for: id) ?? "eng", schemeCanChange: true,
                             state: .unavailable(error.sentence), notes: [])
            }
        }
        return byName(bundledEntries) + byName(installedEntries)
    }

    /// The source's data, numbered by the scheme in use. A load that fails marks the entry
    /// unavailable with the error's sentence.
    public func load(_ id: String) async throws -> TranslationData {
        if BundledTranslations.ids.contains(id) { return try BundledTranslations.load(id) }
        if installed[id] == nil { await listInstalled() }
        guard let bible = installed[id] else { throw TranslationCatalogError.unknownID(id) }
        do {
            var read = try await RVBibleReader.read(installed: bible.file, cacheFolder: cacheFolder)
            if let scheme = store.scheme(for: id) { read.data.info.numbering.scheme = scheme }
            notes[id] = read.notes
            failures[id] = nil
            return read.data
        } catch {
            failures[id] = error.sentence
            throw error
        }
    }

    /// Keeps another numbering for an installed source; refused for a bundled one.
    public func setScheme(_ scheme: String, for id: String) throws {
        guard Self.schemes.contains(scheme) else { throw TranslationCatalogError.unknownScheme(scheme) }
        if BundledTranslations.ids.contains(id) {
            throw TranslationCatalogError.schemeFixed(BundledTranslations.names[id] ?? id)
        }
        try store.setScheme(scheme, for: id)
    }

    // MARK: - Listing

    private func bundledInfo(_ id: String) -> Result<TranslationInfo, any Error> {
        if let known = bundled[id] { return known }
        let info = Result { try BundledTranslations.load(id).info }
        bundled[id] = info
        return info
    }

    /// The `*.rvbible` files of the folders, a name in two folders once, from the first.
    private func listInstalled() async {
        var found: [String: (file: URL, stamp: [FileAttributeKey: AnyHashable])] = [:]
        for folder in folders {
            let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
            for name in names.sorted() where name.lowercased().hasSuffix(".rvbible") {
                let file = folder.appendingPathComponent(name)
                let id = "propresenter:" + file.deletingPathExtension().lastPathComponent
                guard found[id] == nil else { continue }
                found[id] = (file, Self.stamp(of: file))
            }
        }
        var listed: [String: Installed] = [:]
        for (id, place) in found {
            if let known = installed[id], known.file == place.file, known.stamp == place.stamp {
                listed[id] = known
                continue
            }
            failures[id] = nil
            notes[id] = nil
            let metadata: Result<RVBibleMetadata, RVBibleError>
            do {
                metadata = .success(try await RVBibleReader.metadata(installed: place.file, cacheFolder: cacheFolder))
            } catch {
                metadata = .failure(error)
            }
            listed[id] = Installed(file: place.file, stamp: place.stamp, metadata: metadata)
        }
        installed = listed
    }

    private static func stamp(of file: URL) -> [FileAttributeKey: AnyHashable] {
        let attributes = (try? FileManager.default.attributesOfItem(atPath: file.path)) ?? [:]
        return [FileAttributeKey.modificationDate, .size].reduce(into: [:]) { stamp, key in
            stamp[key] = attributes[key] as? AnyHashable
        }
    }

    private func byName(_ entries: [Entry]) -> [Entry] {
        entries.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}

extension RVBibleReader {
    /// Removes every folder left in `<cacheFolder>/bibles/` (by a crash): no read is under way
    /// when the catalog starts. Nothing is removed from a cache folder inside ProPresenter's folders.
    static func removeLeftoverCopies(cacheFolder: URL) {
        guard (try? OutputLocation.check(cacheFolder)) != nil else { return }
        let folder = copiesFolder(in: cacheFolder)
        for name in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
        }
    }
}
