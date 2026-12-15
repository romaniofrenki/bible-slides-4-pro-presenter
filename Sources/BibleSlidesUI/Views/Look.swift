import SwiftUI

/// The new look's named colors (E13), the one place a view takes a color from: no view writes a
/// literal one. The app is dark always, so each is one value. Text keeps the system's label
/// colors (`.primary`, `.secondary`, `.tertiary`), and the accent is the system's.
enum Look {
    /// Behind the slide grid's thumbnails: the darkest surface.
    static let ground = Color(hex: 0x121214)
    /// The Review column, the right column, the status bar.
    static let pane = Color(hex: 0x1A1A1D)
    /// The toolbar's band, a sheet's groups.
    static let raised = Color(hex: 0x232327)
    /// A capsule's or a pop-up's fill where the system draws none.
    static let control = Color(hex: 0x34343A)
    /// A line between parts of a pane; between panes the system's divider.
    static let rule = Color.white.opacity(0.08)
    /// The issue color: the warning mark, the issue capsule, an issue row's words.
    static let amber = Color(hex: 0xFFC04D)
    /// An issue row's and the issue capsule's tint.
    static let amberFill = amber.opacity(0.10)
    /// The edge around `amberFill`.
    static let amberEdge = amber.opacity(0.40)
}

private extension Color {
    /// An opaque sRGB color from its hex value, `0xRRGGBB`.
    init(hex: Int) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: 1)
    }
}
