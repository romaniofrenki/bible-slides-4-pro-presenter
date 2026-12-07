import CoreGraphics
import SlidesCore

/// Themes from plain values for the listing, the guess and the check. Frames are on a
/// 1920×1080 canvas, y growing downwards, as ProPresenter's are.
enum MappingThemes {
    static let verse1 = Slot(role: .verse, language: .first)
    static let reference1 = Slot(role: .reference, language: .first)
    static let verse2 = Slot(role: .verse, language: .second)
    static let reference2 = Slot(role: .reference, language: .second)

    static func layout(_ id: String, _ name: String, _ boxes: [Box]) -> Layout {
        Layout(id: id, name: name, size: CGSize(width: 1920, height: 1080), boxes: boxes)
    }

    static func box(
        _ id: String, _ name: String,
        x: Double = 40, y: Double, width: Double = 1840, height: Double,
        vertical: BoxStyle.VerticalAlignment = .top, shrinks: Bool = false
    ) -> Box {
        Box(
            id: id, name: name,
            frame: CGRect(x: x, y: y, width: width, height: height),
            style: BoxStyle(fontName: "HelveticaNeue", fontSize: 80, verticalAlignment: vertical, shrinksTextToFit: shrinks)
        )
    }

    /// The `Basic theme` look-alike: a lyrics layout first, then the two Bible layouts, their
    /// boxes not in slot order.
    static func basic() -> Theme {
        Theme(layouts: [
            layout("L-LYRICS", "Lyrics Regular", [box("B-LYRICS", "MainLang", y: 40, height: 1000)]),
            layout("L-REGULAR", "BibleVerses Regular", [
                box("B-REF", "Reference", y: 695.7, height: 143.67, vertical: .middle),
                box("B-VERSE", "bibleVerse", y: 54.8, height: 676.33),
            ]),
            layout("L-DOUBLE", "BibleVerses Double Lang", [
                box("B-VERSE-MAIN", "bibleVerse_main", y: 22.4, height: 457.56),
                box("B-REF-MAIN", "reference_main", y: 459.5, height: 102.31, vertical: .middle),
                box("B-VERSE-DE", "bibleVerse_de", y: 540, height: 457.56),
                box("B-REF-DE", "reference_de", y: 977.1, height: 102.31, vertical: .middle),
            ]),
        ])
    }

    /// The preset without its UUIDs: what a name-only preset such as a built-in one looks like.
    static func withoutIDs(_ preset: SlotPreset) -> SlotPreset {
        SlotPreset(
            name: preset.name,
            layout: .init(name: preset.layout.name),
            boxes: preset.boxes.mapValues { .init(name: $0.name) }
        )
    }
}
