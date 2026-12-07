import CoreGraphics

/// The few colors and sizes a slide's picture and the marks on it are drawn with, in one place so
/// they can move into the app's design tokens (`DESIGN.md`) as they are.
enum SlidePaint {
    /// What ProPresenter shows behind a transparent slide.
    static let background = CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
    /// The outline of a box whose text overflows: the system's red, not ProPresenter's yellow.
    static let overflowOutline = CGColor(srgbRed: 1, green: 0.231, blue: 0.188, alpha: 1)
    /// The outline's width, in points of the picture (not of the slide), so it reads at any size.
    static let overflowOutlineWidth: CGFloat = 2
    /// How strongly the lines that won't show are drawn, as an opacity: dimmed, never left out.
    static let hiddenTextOpacity: CGFloat = 0.4
    /// A mark's badge on the slide (a part's `2/3`, a missing counterpart): light on dark, so it
    /// reads over the black slide and over white text alike.
    static let badgeBackground = CGColor(srgbRed: 0.22, green: 0.22, blue: 0.24, alpha: 0.92)
    static let badgeText = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
    /// The selection ring's width and its distance from the slide, in points.
    static let selectionRingWidth: CGFloat = 3
    static let selectionRingGap: CGFloat = 3
}
