import Foundation
import OnlineSources
import SlidesCore

/// Why the catalog didn't load a source or keep a numbering. Each says itself in one sentence.
public enum TranslationCatalogError: ExplainedError, Equatable {
    case unknownID(String)
    /// A bundled translation's numbering comes with it; its name.
    case schemeFixed(String)
    /// Not one of `TranslationCatalog.schemes`.
    case unknownScheme(String)
    /// Only an imported translation can be removed; its name.
    case notImported(String)

    public func sentence(themeFile: String) -> String {
        switch self {
        case .unknownID(let id): "no translation \"\(id)\""
        case .schemeFixed(let name): "the numbering of \"\(name)\" is fixed: it comes with the app"
        case .unknownScheme(let scheme):
            "no numbering \"\(scheme)\"; the numberings: \(TranslationCatalog.schemes.joined(separator: ", "))"
        case .notImported(let name): "\"\(name)\" isn't an imported translation, so it can't be removed"
        }
    }
}

/// The one place the app and the command-line tool ask for translations: every source in its
/// group, its state, loading, the numbering choice, importing and removing. The bundled
/// translations come from the core's bundle; ProPresenter's installed Bibles from the folders it
/// is given, always through `RVBibleReader`'s copies; the imported ones from the store, read with
/// the import's checks; the online ones from the libraries it is given, by their listings. An
/// actor, so the app calls it off the main actor and two calls never race on the store.
public actor TranslationCatalog {
    public struct Entry: Equatable, Sendable {
        public enum Group: Sendable {
            case bundled, proPresenter, imported, online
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
        /// The copyright notice its licence asks to be shown with its text: an online one's.
        public var attribution: String? = nil
    }

    /// The numbering schemes an installed or imported source can take.
    public static let schemes = ["rsc", "eng"]

    private let folders: [URL]
    private let cacheFolder: URL
    private let store: TranslationStore
    private let online: [OnlineLibrary]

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
    /// are read; `online`: a library per online service. Copies left in the cache by a crash are
    /// removed now.
    public init(proPresenterFolders: [URL], cacheFolder: URL, store: TranslationStore, online: [OnlineLibrary] = []) {
        folders = proPresenterFolders
        self.cacheFolder = cacheFolder
        self.store = store
        self.online = online
        RVBibleReader.removeLeftoverCopies(cacheFolder: cacheFolder)
    }

    /// Every source on the Mac: the bundled first, then ProPresenter's, then the imported, each
    /// group by name. Lists the installed Bibles afresh, reading a file again only when it changed,
    /// and reads every imported file afresh. Never waits on the network: the online group is
    /// `onlineEntries()`.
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
                let name = error.bibleName ?? bible.file.deletingPathExtension().lastPathComponent
                return Entry(id: id, name: name, shortName: name, language: "", group: .proPresenter,
                             scheme: store.scheme(for: id) ?? "eng", schemeCanChange: true,
                             state: .unavailable(error.sentence), notes: [])
            }
        }
        let importedEntries = store.importedIDs().map { id in
            switch Result(catching: { () throws(TranslationImportError) in try store.imported(id) }) {
            case .success(let data): Self.importedEntry(id: id, data.info)
            case .failure(let error):
                Entry(id: id, name: id, shortName: id, language: "", group: .imported, scheme: "eng",
                      schemeCanChange: true, state: .unavailable(error.sentence), notes: [])
            }
        }
        return byName(bundledEntries) + byName(installedEntries) + byName(importedEntries)
    }

    /// The online group, and why a library's listing failed, by service ID.
    public struct OnlineEntries: Equatable, Sendable {
        /// Every library's translations, by name; none from a library whose listing failed.
        public var entries: [Entry]
        /// The failure of each library whose listing failed: the app words it and decides from its
        /// case (no key, a key refused, a failure that may pass with time).
        public var problems: [String: OnlineError]
    }

    /// The services the catalog has a library for, in the order given: known at once, without a
    /// listing or the network.
    public nonisolated var onlineServices: [OnlineService] {
        online.map(\.service)
    }

    /// Asks every library for its listing afresh.
    public func onlineEntries() async -> OnlineEntries {
        var listed = OnlineEntries(entries: [], problems: [:])
        for library in online {
            let service = library.service
            do {
                for listing in try await library.translations() {
                    let id = service.translationID(listing.id)
                    listed.entries.append(Entry(
                        id: id, name: listing.name, shortName: listing.abbreviation, language: listing.language,
                        group: .online, scheme: store.scheme(for: id) ?? service.numbering(for: listing).scheme,
                        schemeCanChange: true, state: .available, notes: [], attribution: listing.attribution
                    ))
                }
            } catch let error as OnlineError {
                listed.problems[service.id] = error
            } catch {
                // The library throws only `OnlineError`s, but for a cancelled listing.
                listed.problems[service.id] = .connectionFailed(service: service.name)
            }
        }
        listed.entries = byName(listed.entries)
        return listed
    }

    /// Whether `id` names an online translation of a service the catalog has a library for, by its
    /// form (`youversion:111`): known at once, without a listing or the network.
    public nonisolated func isOnline(_ id: String) -> Bool {
        online.contains { $0.service.translation(in: id) != nil }
    }

    /// The source, numbered by the scheme in use: the whole translation, or, for an online one,
    /// its `OnlineTranslation` (the index now, the text per job). An installed Bible's load that
    /// fails marks the entry unavailable with the error's sentence; an online one's doesn't, as
    /// its failure may pass.
    public func load(_ id: String) async throws -> any VerseSource {
        if BundledTranslations.ids.contains(id) { return try BundledTranslations.load(id) }
        if store.importedIDs().contains(id) { return try imported(id) }
        for library in online {
            if let translation = library.service.translation(in: id) {
                return try await loadOnline(translation, id: id, from: library)
            }
        }
        if installed[id] == nil { await listInstalled() }
        guard let bible = installed[id] else { throw TranslationCatalogError.unknownID(id) }
        do {
            var read = try RVBibleReader.read(installed: bible.file, cacheFolder: cacheFolder)
            if let scheme = store.scheme(for: id) { read.data.info.numbering.scheme = scheme }
            notes[id] = read.notes
            failures[id] = nil
            return read.data
        } catch {
            failures[id] = error.sentence
            throw error
        }
    }

    /// Keeps another numbering for an installed or online source (in the store's choices) or an
    /// imported one (its file is written again); refused for a bundled one.
    public func setScheme(_ scheme: String, for id: String) throws {
        guard Self.schemes.contains(scheme) else { throw TranslationCatalogError.unknownScheme(scheme) }
        if BundledTranslations.ids.contains(id) {
            throw TranslationCatalogError.schemeFixed(BundledTranslations.names[id] ?? id)
        }
        guard store.importedIDs().contains(id) else { return try store.setScheme(scheme, for: id) }
        var data = try imported(id)
        data.info.numbering.scheme = scheme
        try store.keep(data)
    }

    // MARK: - Importing (SRC-5)

    /// Reads a file you supply into a checked draft ([TranslationImport](TranslationImport.swift)).
    public func draft(for file: URL) async throws -> TranslationImport.Draft {
        try TranslationImport.read(file)
    }

    /// Keeps a draft under the info you confirmed, after its rules: an ID used by no bundled or
    /// imported source (an installed Bible's `propresenter:` can't be one).
    public func add(_ draft: TranslationImport.Draft, as info: TranslationInfo) throws -> Entry {
        let data = try TranslationImport.confirm(draft, as: info, usedIDs: Set(BundledTranslations.ids + store.importedIDs()))
        try store.keep(data)
        return Self.importedEntry(id: data.info.id, data.info)
    }

    /// Deletes an imported translation's file.
    public func remove(_ id: String) throws {
        if let name = BundledTranslations.names[id] ?? installed[id].map({ (try? $0.metadata.get())?.name ?? id }) {
            throw TranslationCatalogError.notImported(name)
        }
        guard store.importedIDs().contains(id) else { throw TranslationCatalogError.unknownID(id) }
        try store.removeImported(id)
    }

    /// An imported file, read with the import's checks; its ID is its file's name.
    private func imported(_ id: String) throws -> TranslationData {
        var data = try store.imported(id)
        data.info.id = id
        return data
    }

    private static func importedEntry(id: String, _ info: TranslationInfo) -> Entry {
        Entry(id: id, name: info.name, shortName: info.shortName, language: info.language, group: .imported,
              scheme: info.numbering.scheme, schemeCanChange: true, state: .available, notes: [])
    }

    // MARK: - Online

    /// The online translation through its library, with the numbering chosen for it, if any: the
    /// service's own when it is of the chosen scheme (its corrections kept), else the chosen
    /// scheme's without corrections.
    private func loadOnline(_ translation: String, id: String, from library: OnlineLibrary) async throws -> OnlineTranslation {
        let configured = library.service.numberings[translation]
        let chosen = store.scheme(for: id).map { scheme in
            configured.flatMap { $0.scheme == scheme ? $0 : nil } ?? Numbering(scheme: scheme, corrections: [])
        }
        return try await library.load(translation, numbering: chosen)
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
                metadata = .success(try RVBibleReader.metadata(installed: place.file, cacheFolder: cacheFolder))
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
