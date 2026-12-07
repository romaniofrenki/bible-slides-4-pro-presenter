/// How a box's text sits in its box (SPL-6).
public struct Fit: Equatable, Sendable {
    /// The height the text takes, in points (the fake measurer gives lines instead).
    public var height: Double
    /// The number of lines the text wraps to.
    public var lines: Int
    /// True when ProPresenter would show all of the text.
    public var fits: Bool
    /// True when it fits only just: its fit rests on the measurer's last few points of width,
    /// so the slide is worth checking in ProPresenter (PRV-2).
    public var tight: Bool

    public init(height: Double, lines: Int, fits: Bool, tight: Bool) {
        self.height = height
        self.lines = lines
        self.fits = fits
        self.tight = tight
    }
}

/// Says whether a box's content fits its box the way ProPresenter would wrap it. Adapters:
/// `TextKitMeasurer` for the app, a fake in `TestSupport` for tests that need no fonts.
public protocol Measurer: Sendable {
    /// Throws the styler's error when the box's font isn't installed.
    func measure(_ text: BoxText, in box: Box) throws(StylerError) -> Fit
}
