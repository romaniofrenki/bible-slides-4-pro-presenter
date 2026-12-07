import Foundation
import SlidesCore

/// The preset for one language and for two (TH-4): which saved mapping the list uses, chosen by
/// ID in the workspace and looked up in the presets store for the theme file in use.
extension AppModel {
    /// Chooses the preset for `languages` (1 or 2) by its `StoredPreset.id`; nil: the built-in
    /// one. One undo step, remembered, and replans.
    public func setPreset(_ id: UUID?, languages: Int) {
        change { workspace in
            if languages == 1 { workspace.presetID1 = id } else { workspace.presetID2 = id }
        }
    }

    /// The presets the store offers for `themeFile` and `languages` (1 or 2), built-ins first
    /// (they belong to `Basic theme`'s file only). Read afresh from the store.
    public func presetsOffered(languages: Int) -> [StoredPreset] {
        presetStore.presets(for: themeFile, languages: languages)
    }

    /// The preset the list uses for `languages` (1 or 2): the chosen one when the store offers it
    /// for the theme file in use, else the built-in one. `fellBack` is true when an ID was chosen
    /// that isn't offered (another Mac, a deleted preset, an undo back to one, a preset made for
    /// another theme file or language count); a built-in chosen by its ID is no fall-back.
    public func presetInUse(languages: Int) -> (preset: StoredPreset, fellBack: Bool) {
        let builtIn = StoredPreset.builtIns[languages == 1 ? 0 : 1]
        guard let id = languages == 1 ? workspace.presetID1 : workspace.presetID2 else { return (builtIn, false) }
        if id == builtIn.id { return (builtIn, false) }
        if let chosen = presetsOffered(languages: languages).first(where: { $0.id == id }) { return (chosen, false) }
        return (builtIn, true)
    }

    /// The presets in use for one language and for two, as a plan takes them.
    var presetsForPlanning: (one: SlotPreset, two: SlotPreset) {
        (presetInUse(languages: 1).preset.preset, presetInUse(languages: 2).preset.preset)
    }

    /// The theme has been read and the preset in use for the chosen languages can't be used on
    /// it: the problem bar is to offer `Edit Mapping…`.
    var presetInUseDoesNotFit: Bool {
        guard let theme else { return false }
        let languages = workspace.translationIDs.count > 1 ? 2 : 1
        return !presetInUse(languages: languages).preset.preset.check(in: theme.theme, languages: languages).isUsable
    }
}

extension AppModel.Dependencies {
    /// A store in a new temporary folder, created only when a preset is saved: the default, so no
    /// test and no screenshot walk reaches the app's own presets.
    static func temporaryPresets() -> PresetStore {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("BibleSlides-presets-" + UUID().uuidString, isDirectory: true)
        // A temporary folder is never inside ProPresenter's folders.
        return try! PresetStore(folder: folder, home: FileManager.default.homeDirectoryForCurrentUser)
    }

    /// The app's own store: `~/Library/Application Support/Bible Slides/presets.json`.
    static func livePresets(home: URL) -> PresetStore? {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? home.appendingPathComponent("Library/Application Support", isDirectory: true)
        return try? PresetStore(folder: support.appendingPathComponent("Bible Slides", isDirectory: true), home: home)
    }
}
