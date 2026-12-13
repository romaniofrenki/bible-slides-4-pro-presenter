import BibleSources
import Foundation
import OnlineSources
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

/// One section of the language pickers: `Bundled`, `ProPresenter`, `Imported` or `Online`, with
/// its choices by name.
public struct TranslationGroup: Identifiable, Equatable, Sendable {
    public let title: String
    public let choices: [TranslationChoice]
    public var id: String { title }

    public init(title: String, choices: [TranslationChoice]) {
        self.title = title
        self.choices = choices
    }
}

extension TranslationCatalog.Entry.Group {
    /// The section's title in the pickers and on the Translations sheet.
    var title: String {
        switch self {
        case .bundled: "Bundled"
        case .proPresenter: "ProPresenter"
        case .imported: "Imported"
        case .online: "Online"
        }
    }
}

extension AppModel {
    /// Language 1 when none is remembered, and when a remembered one isn't found: the first
    /// bundled translation.
    nonisolated static let defaultTranslationID = BundledTranslations.ids[0]

    /// The default translation's name, as the sentences that name it give it.
    nonisolated static let defaultTranslationName = BundledTranslations.names[defaultTranslationID] ?? defaultTranslationID

    /// `"a"`, `"a" and "b"`, `"a", "b" and "c"`: names in straight quotes, as a sentence lists them.
    nonisolated static func quotedList(_ names: [String]) -> String {
        let quoted = names.map { "\"\($0)\"" }
        guard let last = quoted.last, quoted.count > 1 else { return quoted.first ?? "" }
        return quoted.dropLast().joined(separator: ", ") + " and " + last
    }

    /// The pickers' sections, in order, each by name; a section with no choice is left out.
    /// Until the first listing ends only the bundled translations are offered; then every
    /// available source of the catalog, the online group last once its listing ends. A chosen
    /// translation is always offered, in its group: by its ID until the listing names it
    /// (`propresenter:rst-ru`, `youversion:111`), and by its name when it is listed but can't be
    /// used (`problem` says why).
    public var translationGroups: [TranslationGroup] {
        typealias Group = TranslationCatalog.Entry.Group
        let order: [Group] = [.bundled, .proPresenter, .imported, .online]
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
            choices[entry?.group ?? group(ofUnlisted: id), default: []].append(TranslationChoice(id: id, name: entry?.name ?? id))
        }
        // The online group as the Translations sheet lists it: by language, then by name.
        let languages = Dictionary((onlineListing?.entries ?? []).map { ($0.id, Self.languageName($0.language)) }) { first, _ in first }
        return order.compactMap { group in
            guard let found = choices[group], !found.isEmpty else { return nil }
            return TranslationGroup(title: group.title, choices: found.sorted {
                let (left, right) = (languages[$0.id] ?? "", languages[$1.id] ?? "")
                if left != right { return left.localizedStandardCompare(right) == .orderedAscending }
                return $0.name.localizedStandardCompare($1.name) == .orderedAscending
            })
        }
    }

    /// A language code's name in English (`ru`: `Russian`), as the Translations sheet's online
    /// headings name it; the code itself when it has none.
    nonisolated static func languageName(_ code: String) -> String {
        Locale(identifier: "en").localizedString(forLanguageCode: code) ?? code
    }

    /// The group of an ID no listing has named yet, by its form: ProPresenter's are `propresenter:…`,
    /// an online service's `<service>:…` (`TranslationCatalog.isOnline`).
    private func group(ofUnlisted id: String) -> TranslationCatalog.Entry.Group {
        if BundledTranslations.ids.contains(id) { return .bundled }
        if catalog.isOnline(id) { return .online }
        return id.hasPrefix("propresenter:") ? .proPresenter : .imported
    }

    /// Lists the catalog's sources off the main actor, the online group apart
    /// (`listOnlineTranslations()`), so the sources on the Mac never wait on the network. When the
    /// listing ends the pickers offer them. When it is the first, a chosen translation it doesn't find falls back, with the
    /// others chosen, to the default, as a correction (no undo step) that `fallbackNotice` names;
    /// one it finds changes nothing, so nothing is planned again. A source the planner keeps as
    /// failed that the listing shows available again (its file changed since) is forgotten, and
    /// the list is planned again when it uses it: the choice comes back as soon as it loads. The
    /// catalog lists a source unavailable once its load failed, so each change of a file is tried
    /// once. Listings may overlap; only the newest is kept. The task ends when the listing has been
    /// applied or dropped.
    @discardableResult
    func listTranslations() -> Task<Void, Never> {
        listOnlineTranslations()
        listingGeneration += 1
        let number = listingGeneration
        let catalog = catalog
        isListingTranslations = true
        let listing = Task {
            let entries = await catalog.entries()
            listings[number] = nil
            guard number == listingGeneration else { return }
            let isFirstListing = localListing == nil
            localListing = entries
            isListingTranslations = false
            let available = Set(entries.filter { $0.state == .available }.map(\.id))
            let retried = planner.forgetFailures(where: available.contains).contains { listUses($0) }
            // Only the first listing corrects the remembered choices: a later one (after an
            // import, or a failed load) never takes a chosen translation away.
            let next = isFirstListing ? fallingBack(workspace) : workspace
            if next != workspace { show(next) } else if retried { replan() }
        }
        listings[number] = listing
        return listing
    }

    /// Lists the online group off the main actor (`onlineListing`): each library's translations,
    /// or its sentence. Online listings may overlap; only the newest is kept. Nothing else follows
    /// from it: an online translation isn't available or missing by the listing (its load says).
    func listOnlineTranslations() {
        onlineListingGeneration += 1
        let number = onlineListingGeneration
        let catalog = catalog
        isListingOnline = true
        onlineListings[number] = Task {
            let listed = await catalog.onlineEntries()
            onlineListings[number] = nil
            guard number == onlineListingGeneration else { return }
            onlineListing = listed
            isListingOnline = false
            translationsSheet?.onlineListingEnded()
        }
    }

    /// The planner tries the online translations again: it forgets their loads, failed or still
    /// running (asked under the old key), the online group is listed again, and the list is
    /// planned again when it uses one. For when a service's key was saved or removed: a failure
    /// that may pass isn't remembered anyway, but a lasting one (`notAvailable` to the old key)
    /// may change with the key.
    func retryOnline() {
        let catalog = catalog
        planner.forgetLoads(where: catalog.isOnline)
        listOnlineTranslations()
        if workspace.translationIDs.contains(where: catalog.isOnline) { replan() }
    }

    /// `next`, or, when it chooses a translation the newest listing doesn't name, the default
    /// alone, which `fallbackNotice` names: for the remembered choices at start and for a step
    /// undone or redone after its translation was removed. `next` until the first listing ends.
    /// The notice always describes the workspace returned: one that falls back no more has none.
    func fallingBack(_ next: Workspace) -> Workspace {
        fallbackNotice = nil
        guard let listed = listedTranslations else { return next }
        let found = Set(listed.map(\.id))
        // An online translation is never missing: offline, or with no key, its group lists none,
        // and a plan falls back from it as from one that can't be loaded.
        let missing = next.translationIDs.filter { !found.contains($0) && !catalog.isOnline($0) }
        guard !missing.isEmpty else { return next }
        var corrected = next
        corrected.translationIDs = [Self.defaultTranslationID]
        corrected.typedInID = nil
        fallbackNotice = Self.notice(missing: missing)
        return corrected
    }

    /// `Can't find the translation "propresenter:gone": using "Синодальный перевод" instead`; with
    /// several, `Can't find the translations "a" and "b": …`. The ID is all that is known of it.
    private static func notice(missing: [String]) -> String {
        "Can't find the translation\(missing.count == 1 ? "" : "s") \(quotedList(missing)): using \"\(defaultTranslationName)\" instead"
    }

    /// A load of `id` failed and the newest listing may not show it as unavailable yet: it lists
    /// it as available, or the first listing hasn't ended. A source listed unavailable, or not
    /// listed at all, is shown as it will stay, so a list that keeps using it lists nothing again.
    /// Never for an online translation: its failed load or fetch doesn't make it unavailable.
    func listingIsStale(about id: String) -> Bool {
        guard !catalog.isOnline(id) else { return false }
        guard let listed = listedTranslations else { return true }
        return listed.first { $0.id == id }?.state == .available
    }

    /// The list uses `id`: it is chosen for a language or as the translation the list is typed in.
    func listUses(_ id: String) -> Bool {
        workspace.translationIDs.contains(id) || workspace.typedInID == id
    }

    /// Drops the planner's memory of `id`: the next plan loads it from its file again.
    func forgetTranslation(_ id: String) {
        planner.forget(id)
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
    /// folders are empty ones there), the store and the cache in it, and the `online` libraries
    /// given. For the screenshot walk.
    static func temporaryCatalog(in folder: URL, online: [OnlineLibrary] = []) -> TranslationCatalog {
        TranslationCatalog(proPresenterFolders: temporaryBibleFolders(in: folder),
                           cacheFolder: folder.appendingPathComponent("Bibles", isDirectory: true),
                           store: temporaryTranslationStore(in: folder.appendingPathComponent("Translations", isDirectory: true)),
                           online: online)
    }

    /// The ProPresenter folders of `temporaryCatalog(in:)`.
    static func temporaryBibleFolders(in folder: URL) -> [URL] {
        [folder.appendingPathComponent("RVBibles", isDirectory: true)]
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
