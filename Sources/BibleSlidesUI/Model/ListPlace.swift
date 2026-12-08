import SlidesCore

/// A place in the list that a link goes to: an entry, or one of its slides. `Next Issue` and the
/// Export sheet's "Before you save" items both go to one.
public enum ListPlace: Hashable, Sendable {
    /// An entry, selected in the list.
    case entry(ListEntry.ID)
    /// A slide: its entry, and its place in the entry's group (from 0).
    case slide(entry: ListEntry.ID, index: Int)
    /// The inspector's Translations: where a language is chosen.
    case translations
}

extension AppModel {
    /// Goes to the place: an entry is selected (the preview follows it to its first slide); a
    /// slide is selected with its entry, and the preview scrolls to it; the Translations are the
    /// inspector, opened.
    func reveal(_ place: ListPlace) {
        switch place {
        case .entry(let entry): selection = entry
        case .slide(let entry, let index): preview.reveal(PreviewSlide.ID(entry: entry, index: index))
        case .translations: inspectorIsOpen = true
        }
    }
}
