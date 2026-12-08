import BibleSources
import Foundation
import SlidesCore

/// A translation as the language pickers offer it: known before its text is loaded.
public struct TranslationChoice: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

/// One section of the language pickers: `Bundled`, `ProPresenter` or `Imported`, with its choices
/// by name.
public struct TranslationGroup: Identifiable, Equatable, Sendable {
    public let title: String
    public let choices: [TranslationChoice]
    public var id: String { title }

    public init(title: String, choices: [TranslationChoice]) {
        self.title = title
        self.choices = choices
    }
}

extension AppModel {
    /// Language 1 when none is remembered, and when a remembered one isn't found: the first
    /// bundled translation.
    nonisolated static let defaultTranslationID = BundledTranslations.ids[0]

    /// The pickers' sections, in order, each by name; a section with no choice is left out.
    /// Until the first listing ends only the bundled translations are offered; then every
    /// available source of the catalog. A chosen translation is always offered, in its group:
    /// by its ID until the listing names it (`propresenter:rst-ru`), and by its name when it is
    /// listed but can't be used (`problem` says why).
    public var translationGroups: [TranslationGroup] {
        typealias Group = TranslationCatalog.Entry.Group
        let order: [(group: Group, title: String)] = [(.bundled, "Bundled"), (.proPresenter, "ProPresenter"), (.imported, "Imported")]
        var choices: [Group: [TranslationChoice]] = [:]
        if let listed = listedTranslations {
            for entry in listed where entry.state == .available {
                choices[entry.group, default: []].append(TranslationChoice(id: entry.id, name: entry.name))
            }
        } else {
            choices[.bundled] = BundledTranslations.ids.map { TranslationChoice(id: $0, name: BundledTranslations.names[$0] ?? $0) }
        }
        let offered = Set(choices.values.joined().map(\.id))
        for id in workspace.translationIDs where !offered.contains(id) {
            let entry = listedTranslations?.first { $0.id == id }
            choices[entry?.group ?? Self.group(ofUnlisted: id), default: []].append(TranslationChoice(id: id, name: entry?.name ?? id))
        }
        return order.compactMap { group, title in
            guard let found = choices[group], !found.isEmpty else { return nil }
            return TranslationGroup(title: title, choices: found.sorted {
                $0.name.localizedStandardCompare($1.name) == .orderedAscending
            })
        }
    }

    /// The group of an ID no listing has named yet, by its form: ProPresenter's are `propresenter:…`.
    private static func group(ofUnlisted id: String) -> TranslationCatalog.Entry.Group {
        if BundledTranslations.ids.contains(id) { return .bundled }
        return id.hasPrefix("propresenter:") ? .proPresenter : .imported
    }

    /// Lists the catalog's sources off the main actor. When the listing ends the pickers offer
    /// them; a chosen translation it doesn't find falls back, with the others chosen, to the
    /// default, as a correction (no undo step); one it finds changes nothing, so nothing is
    /// planned again. Listings may overlap; only the newest is kept.
    func listTranslations() {
        listingGeneration += 1
        let number = listingGeneration
        let catalog = catalog
        isListingTranslations = true
        listings[number] = Task {
            let entries = await catalog.entries()
            listings[number] = nil
            guard number == listingGeneration else { return }
            listedTranslations = entries
            isListingTranslations = false
            let found = Set(entries.map(\.id))
            guard !workspace.translationIDs.allSatisfy(found.contains) else { return }
            var next = workspace
            next.translationIDs = [Self.defaultTranslationID]
            next.typedInID = nil
            show(next)
        }
    }
}

extension AppModel.Dependencies {
    /// ProPresenter's two Bible folders, the user's first: the catalog only reads them, through copies.
    static func proPresenterBibleFolders(home: URL) -> [URL] {
        let place = "Library/Application Support/RenewedVision/RVBibles/v2"
        return [home.appendingPathComponent(place, isDirectory: true),
                URL(fileURLWithPath: "/" + place, isDirectory: true)]
    }

    /// A catalog that reads and writes only under `folder`: no installed Bible (its ProPresenter
    /// folders are empty ones there), the store and the cache in it. For the screenshot walk.
    static func temporaryCatalog(in folder: URL) -> TranslationCatalog {
        TranslationCatalog(proPresenterFolders: [folder.appendingPathComponent("RVBibles", isDirectory: true)],
                           cacheFolder: folder.appendingPathComponent("Bibles", isDirectory: true),
                           store: temporaryTranslationStore(in: folder.appendingPathComponent("Translations", isDirectory: true)))
    }

    /// The app's own store, `~/Library/Application Support/Bible Slides/Translations/`; when the
    /// folder is refused (inside ProPresenter's folders), a temporary store and the refusal's
    /// sentence, capitalized as the screens show sentences.
    static func liveTranslationStore(home: URL) -> (store: TranslationStore, problem: String?) {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? home.appendingPathComponent("Library/Application Support", isDirectory: true)
        let folder = support.appendingPathComponent("Bible Slides/Translations", isDirectory: true)
        do {
            return (try TranslationStore(folder: folder, home: home), nil)
        } catch {
            let temporary = FileManager.default.temporaryDirectory
                .appendingPathComponent("BibleSlides-translations-" + UUID().uuidString, isDirectory: true)
            return (temporaryTranslationStore(in: temporary), error.sentence(file: folder, home: home).capitalizedSentence)
        }
    }

    private static func temporaryTranslationStore(in folder: URL) -> TranslationStore {
        // A temporary folder is never inside ProPresenter's folders.
        try! TranslationStore(folder: folder, home: FileManager.default.homeDirectoryForCurrentUser)
    }
}
