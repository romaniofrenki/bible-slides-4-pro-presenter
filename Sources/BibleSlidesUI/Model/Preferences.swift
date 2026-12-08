import Foundation
import SlidesCore

/// The settings remembered between launches, in a preferences store: the translations, the
/// typed-in translation, the list's settings, the chosen presets, the export folder and the chosen theme file. Never
/// the list. A value that is missing, of the wrong type or unknown (an older or broken store)
/// gives its default instead of failing.
struct Preferences {
    let store: any SettingsStore

    /// The keys in the store.
    enum Key {
        static let translationIDs = "translationIDs"
        static let typedInID = "typedInTranslationID"
        static let mode = "splitMode"
        static let referenceMode = "referenceMode"
        static let showVerseNumbers = "showVerseNumbers"
        static let showTranslationName = "showTranslationName"
        static let referenceFollowsText = "referenceFollowsText"
        static let presetID1 = "presetID1"
        static let presetID2 = "presetID2"
        static let exportFolder = "exportFolder"
        static let themeFile = "themeFile"
        static let thumbnailWidth = "thumbnailWidth"
    }

    /// The workspace to start with: an empty list with the remembered settings. Translations are
    /// remembered only as a whole: one or two distinct IDs, else language 1 is `defaultID`. An ID
    /// is kept even when no source is known by it yet: the catalog's listing says (`AppModel`).
    func workspace(named name: String, defaultID: String) -> Workspace {
        var job = Job(name: name, entries: [])
        let defaults = job
        job.mode = text(Key.mode).flatMap(SplitMode.init(rawValue:)) ?? defaults.mode
        job.referenceMode = text(Key.referenceMode).flatMap(ReferenceMode.init(rawValue:))
            ?? defaults.referenceMode
        job.showVerseNumbers = store.object(forKey: Key.showVerseNumbers) as? Bool ?? defaults.showVerseNumbers
        job.showTranslationName = store.object(forKey: Key.showTranslationName) as? Bool ?? defaults.showTranslationName
        job.referenceFollowsText = store.object(forKey: Key.referenceFollowsText) as? Bool ?? defaults.referenceFollowsText

        var ids = [defaultID]
        if let stored = store.object(forKey: Key.translationIDs) as? [String], (1...2).contains(stored.count),
           Set(stored).count == stored.count, !stored.contains("") {
            ids = stored
        }
        let typedIn = text(Key.typedInID).flatMap { ids.contains($0) ? $0 : nil }
        return Workspace(job: job, translationIDs: ids, typedInID: typedIn,
                         presetID1: text(Key.presetID1).flatMap(UUID.init(uuidString:)),
                         presetID2: text(Key.presetID2).flatMap(UUID.init(uuidString:)))
    }

    /// Stores the workspace's settings; its entries are never stored.
    func remember(_ workspace: Workspace) {
        store.set(workspace.translationIDs, forKey: Key.translationIDs)
        store.set(workspace.typedInID, forKey: Key.typedInID)
        store.set(workspace.job.mode.rawValue, forKey: Key.mode)
        store.set(workspace.job.referenceMode.rawValue, forKey: Key.referenceMode)
        store.set(workspace.job.showVerseNumbers, forKey: Key.showVerseNumbers)
        store.set(workspace.job.showTranslationName, forKey: Key.showTranslationName)
        store.set(workspace.job.referenceFollowsText, forKey: Key.referenceFollowsText)
        store.set(workspace.presetID1?.uuidString, forKey: Key.presetID1)
        store.set(workspace.presetID2?.uuidString, forKey: Key.presetID2)
    }

    /// The folder files are exported to; nil when none was chosen.
    var exportFolder: URL? {
        get { location(Key.exportFolder, isDirectory: true) }
        nonmutating set { store.set(newValue?.path, forKey: Key.exportFolder) }
    }

    /// The theme file chosen instead of the default one; nil when none was chosen.
    var themeFile: URL? {
        get { location(Key.themeFile, isDirectory: false) }
        nonmutating set { store.set(newValue?.path, forKey: Key.themeFile) }
    }

    /// The preview's thumbnail width, in points; nil when none was stored (or not as a number).
    var thumbnailWidth: Double? {
        get { (store.object(forKey: Key.thumbnailWidth) as? NSNumber)?.doubleValue }
        nonmutating set { store.set(newValue, forKey: Key.thumbnailWidth) }
    }

    /// A stored string; nil for any other type (`string(forKey:)` would turn a number into text).
    private func text(_ key: String) -> String? {
        store.object(forKey: key) as? String
    }

    /// An absolute path stored as text; anything else counts as none.
    private func location(_ key: String, isDirectory: Bool) -> URL? {
        guard let path = text(key), path.hasPrefix("/") else { return nil }
        return URL(fileURLWithPath: path, isDirectory: isDirectory)
    }
}
