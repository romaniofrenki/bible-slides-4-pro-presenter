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

    /// The app's own eight colors, clearly distinct so that neighbouring groups are told apart
    /// at a glance: blue, orange, green, purple, red, teal, yellow, pink.
    public static let standard = Palette(colors: [
        0x1E88E5, 0xFB8C00, 0x43A047, 0x8E24AA, 0xE53935, 0x00ACC1, 0xFDD835, 0xD81B60,
    ].map(rgb))

    /// An opaque color from its hex value, `0xRRGGBB`.
    private static func rgb(_ hex: Int) -> RGBAColor {
        RGBAColor(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, alpha: 1)
    }
}
