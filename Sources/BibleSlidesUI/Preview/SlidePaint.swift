import CoreGraphics

/// The few colors and sizes a slide's picture is drawn with, in one place so they can move into
/// the app's design tokens (`DESIGN.md`) as they are.
enum SlidePaint {
    /// What ProPresenter shows behind a transparent slide.
    static let background = CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
    /// The outline of a box whose text overflows: the system's red, not ProPresenter's yellow.
    static let overflowOutline = CGColor(srgbRed: 1, green: 0.231, blue: 0.188, alpha: 1)
    /// The outline's width, in points of the picture (not of the slide), so it reads at any size.
    static let overflowOutlineWidth: CGFloat = 2
    /// How strongly the lines that won't show are drawn, as an opacity: dimmed, never left out.
    static let hiddenTextOpacity: CGFloat = 0.4
}
