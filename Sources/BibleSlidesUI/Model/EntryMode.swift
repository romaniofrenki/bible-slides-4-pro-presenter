import SlidesCore

extension SplitMode {
    /// The modes in the order the pickers and menus list them.
    public static let choices: [SplitMode] = [.joinIfFits, .fillSlides, .onePerVerse, .joinOneLiners]

    /// The choice as a button, a picker item or a menu item names it, in title case.
    public var title: String {
        switch self {
        case .onePerVerse: "One"
        case .joinIfFits: "As Many as Fit"
        case .joinOneLiners: "One-Line Verses Together"
        case .fillSlides: "Fill Slides"
        }
    }
}

/// What the inspector's section for the selected entry shows.
public struct SelectedEntrySettings: Equatable, Sendable {
    public let id: ListEntry.ID
    /// The reference as read (`Иоанна 3:16-17`); the typed text while it gives no slides.
    public let title: String
    /// Its own splitting mode; nil takes the list's.
    public let mode: SplitMode?
    /// Its group in the preview, with the color it shows; nil while it gives no slides.
    public let group: PreviewGroup?
}

/// A splitting mode of one entry (SPL-7): set from the row's menu, the `Entry` menu and the
/// inspector, one undo step each. The mode hangs on the entry, so it stays through fixes of its
/// text and moves; only the list's mode is remembered between launches. Nothing changes while a
/// sheet is open.
extension AppModel {
    /// The entry's own mode; nil gives it the list's again.
    public func setMode(_ mode: SplitMode?, for entry: ListEntry.ID) {
        guard !isShowingSheet else { return }
        change { workspace in
            guard let index = workspace.job.entries.firstIndex(where: { $0.id == entry }) else { return }
            workspace.job.entries[index].mode = mode
        }
    }

    /// The selected entry's section of the inspector; nil while no entry is selected.
    public var selectedEntrySettings: SelectedEntrySettings? {
        guard let selection, let entry = workspace.job.entries.first(where: { $0.id == selection }) else { return nil }
        let group = preview.groups.first { $0.id == entry.id }
        return SelectedEntrySettings(id: entry.id, title: group?.name ?? entry.text, mode: entry.mode, group: group)
    }

    /// The entry's own mode; nil while it has none, or the list doesn't have the entry.
    public func ownMode(of entry: ListEntry.ID) -> SplitMode? {
        workspace.job.entries.first { $0.id == entry }?.mode
    }

    /// The mode choices of the entry are on: the list has it and no sheet is open. The `Entry`
    /// menu asks it for the selected entry.
    public func canSetMode(entry: ListEntry.ID?) -> Bool {
        guard let entry, !isShowingSheet else { return false }
        return workspace.job.entries.contains { $0.id == entry }
    }
}
