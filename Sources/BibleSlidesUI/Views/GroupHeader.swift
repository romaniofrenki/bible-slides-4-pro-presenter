import AppKit
import SlidesCore
import SwiftUI

/// A group's header, pinned while its slides scroll under it: the color well, the name, the slide
/// count and the counts of its marks.
struct GroupHeader: View {
    let group: PreviewGroup

    var body: some View {
        HStack(spacing: 8) {
            ColorWell(group: group)
            Text(group.name)
                .font(.headline)
            Text(group.slideCount)
                .foregroundStyle(.secondary)
            Spacer(minLength: 12)
            MarkCountsView(counts: group.markCounts)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        // Opaque: the slides scroll under the pinned header.
        .background(Color(nsColor: .textBackgroundColor))
    }
}

/// The group's color as a menu: the palette's eight, `Automatic` (the palette's color for the
/// group's place), and `Other…` (the system's color panel). Each choice is an undo step.
private struct ColorWell: View {
    let group: PreviewGroup
    @Environment(AppModel.self) private var model

    var body: some View {
        Menu {
            ForEach(PreviewModel.colorChoices, id: \.name) { choice in
                Button {
                    model.setColor(choice.color, for: group.id)
                } label: {
                    Label { Text(choice.name) } icon: { Image(nsImage: Self.swatch(choice.color)) }
                }
            }
            Divider()
            Button("Automatic") { model.setColor(nil, for: group.id) }
            Button("Other…") {
                let entry = group.id
                ColorPanel.shared.open(with: group.color) { model.setColor($0, for: entry) }
            }
        } label: {
            Image(nsImage: Self.swatch(group.color))
        }
        .fixedSize()
        .accessibilityLabel("Group color")
        .accessibilityValue(group.colorName)
        .help("Group color")
    }

    /// A filled circle of the color with a thin edge, so a light color shows on a light menu.
    static func swatch(_ color: RGBAColor?) -> NSImage {
        NSImage(size: NSSize(width: 14, height: 14), flipped: false) { rect in
            let circle = NSBezierPath(ovalIn: rect.insetBy(dx: 1, dy: 1))
            if let color {
                NSColor(srgbRed: color.red, green: color.green, blue: color.blue, alpha: color.alpha).setFill()
                circle.fill()
            }
            NSColor.separatorColor.setStroke()
            circle.lineWidth = 1
            circle.stroke()
            return true
        }
    }
}

/// The system's color panel, for `Other…`: the color picked there goes to the last group it was
/// opened for, once the pick ends (not on every move of the pointer, which would be an undo step each).
@MainActor
private final class ColorPanel: NSObject {
    static let shared = ColorPanel()
    private var pick: ((RGBAColor) -> Void)?

    func open(with color: RGBAColor?, pick: @escaping (RGBAColor) -> Void) {
        let panel = NSColorPanel.shared
        // Setting the color below must not reach the previous group.
        self.pick = nil
        panel.isContinuous = false
        panel.showsAlpha = false
        if let color {
            panel.color = NSColor(srgbRed: color.red, green: color.green, blue: color.blue, alpha: color.alpha)
        }
        self.pick = pick
        panel.setTarget(self)
        panel.setAction(#selector(picked(_:)))
        panel.orderFront(nil)
    }

    @objc private func picked(_ panel: NSColorPanel) {
        guard let color = panel.color.usingColorSpace(.sRGB) else { return }
        pick?(RGBAColor(red: color.redComponent, green: color.greenComponent, blue: color.blueComponent, alpha: 1))
    }
}
