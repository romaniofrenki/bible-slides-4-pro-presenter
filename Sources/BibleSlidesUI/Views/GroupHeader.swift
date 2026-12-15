import AppKit
import SlidesCore
import SwiftUI

/// A group's header, pinned while its slides scroll under it: a capsule tinted in the group's
/// color (`Look.groupFill`, edged with `Look.groupEdge`) holding the color well as a 10 pt square,
/// the reference as typed in white semibold, then the reading and the slide count (`detail`);
/// when its slides have marks, a line under the capsule says each kind in words, with its icon.
/// Nothing for an item without slides (that is a strip).
struct GroupHeader: View {
    let item: SlideGridItem

    var body: some View {
        if let group = item.group {
            header(group)
        }
    }

    private func header(_ group: PreviewGroup) -> some View {
        let color = group.color.map(Color.init(rgba:)) ?? Look.control
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                ColorWell(group: group, inHeader: true)
                Text(item.text)
                    .fontWeight(.semibold)
                    .foregroundStyle(Look.onColor)
                    .lineLimit(1)
                    .fixedSize()
                    .accessibilityAddTraits(.isHeader)
                Text(item.detail)
                    .font(.callout)
                    .foregroundStyle(Look.onColorSecondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 0)
            }
            .padding(.leading, 6)
            .padding(.trailing, 12)
            .frame(minHeight: 28)
            .background(Capsule().fill(Look.groupFill(color)))
            .overlay(Capsule().strokeBorder(Look.groupEdge(color), lineWidth: 1))
            if !group.markCounts.shown.isEmpty {
                FlowLayout(spacing: 20, rowSpacing: 4) {
                    ForEach(group.markCounts.shown, id: \.kind) { item in
                        HStack(spacing: 6) {
                            MarkIcon(kind: item.kind)
                                .accessibilityHidden(true)
                            Text(item.label)
                        }
                    }
                }
                .font(.callout)
                .padding(.horizontal, 12)
            }
        }
        // 8 above, under the toolbar or the item before (with the stack's 8: 16 between groups);
        // the stack's 8 below, to its slides.
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Opaque: the slides scroll under the pinned header.
        .background(Look.ground)
    }
}

/// The group's color as a menu: the palette's eight, `Automatic` (the palette's color for the
/// group's place), and `Other…` (the system's color panel). Each choice is an undo step. In a
/// group's header (`inHeader`) its button is the color as a 10 pt square with 2 pt corners and no
/// bezel; in the inspector, the system's pop-up button with a round swatch.
struct ColorWell: View {
    let group: PreviewGroup
    var inHeader = false
    @Environment(AppModel.self) private var model

    var body: some View {
        if inHeader {
            menu {
                RoundedRectangle(cornerRadius: 2)
                    .fill(group.color.map(Color.init(rgba:)) ?? Look.control)
                    .frame(width: 10, height: 10)
                    // A larger target than the square.
                    .padding(6)
                    .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
        } else {
            menu { Image(nsImage: Self.swatch(group.color)) }
        }
    }

    private func menu(@ViewBuilder label: () -> some View) -> some View {
        Menu {
            ForEach(PreviewModel.colorChoices, id: \.name) { choice in
                // A toggle, for the check mark on the group's own choice.
                Toggle(isOn: Binding(get: { group.colorName == choice.name },
                                     set: { _ in model.setColor(choice.color, for: group.id) })) {
                    Label { Text(choice.name) } icon: { Image(nsImage: Self.swatch(choice.color)) }
                }
            }
            Divider()
            Toggle("Automatic", isOn: Binding(get: { group.colorName == "Automatic" },
                                              set: { _ in model.setColor(nil, for: group.id) }))
            Button("Other…") {
                let entry = group.id
                ColorPanel.shared.open(with: group.color) { model.setColor($0, for: entry) }
            }
        } label: {
            label()
        }
        .fixedSize()
        .accessibilityLabel("Group color")
        .accessibilityValue(group.colorName)
        .help("Change the group's color")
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
