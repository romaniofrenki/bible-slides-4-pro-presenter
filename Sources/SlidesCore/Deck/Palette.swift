/// The colors groups take in turn when their entry has none of its own (OUT-6).
public struct Palette: Equatable, Sendable {
    public var colors: [RGBAColor]

    public init(colors: [RGBAColor]) {
        self.colors = colors
    }

    /// The color for the `index`-th group that takes one, cycling through the colors; nil when
    /// there are none.
    public func color(at index: Int) -> RGBAColor? {
        guard !colors.isEmpty else { return nil }
        return colors[((index % colors.count) + colors.count) % colors.count]
    }

    /// Eight saturated colors in the register ProPresenter draws its group label bars in
    /// (approximations, not ProPresenter's own values), the same in the app and the file:
    /// red, blue, green, purple, orange, teal, magenta, olive. Each takes white text at 4.5:1
    /// or better.
    public static let standard = Palette(colors: [
        0xC62839, 0x2563D9, 0x2E7D32, 0x7B3FC4, 0xB85000, 0x00796B, 0xB0287A, 0x7D6F00,
    ].map(rgb))

    /// An opaque color from its hex value, `0xRRGGBB`.
    private static func rgb(_ hex: Int) -> RGBAColor {
        RGBAColor(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, alpha: 1)
    }
}
