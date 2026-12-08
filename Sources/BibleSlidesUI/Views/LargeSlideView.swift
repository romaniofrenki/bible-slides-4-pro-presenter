import SlidesCore
import SwiftUI

/// The selected slide as large as the pane allows, in place of the grid; under it its label, its
/// place in its group, each of its marks in words, and the line naming the plain keys. ← and →
/// move on; Space, Esc, a double click or `Show All Slides` go back.
///
/// Breaks by hand (PRV-3): over the picture a thin mark at each place where one verse ends and
/// the next begins (a click starts a new slide there), the verse under the cursor outlined, a pin
/// beside each verse with a decision of its own (dimmed when it changes nothing), and on each
/// verse a context menu with the four choices. Every place comes from the model, read from the
/// core's layout. Above the slide, the note when it holds a part of a verse cut by the box.
struct LargeSlideView: View {
    let slide: PreviewSlide
    /// `Slide 2 of 3`.
    let position: String
    /// The preview takes the keys: a click on the slide gives them to it.
    let takeFocus: () -> Void
    let hasFocus: Bool
    let close: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 12) {
            if let note = model.cutByBoxNote {
                HStack(spacing: 6) {
                    MarkIcon(kind: .split)
                        .accessibilityHidden(true)
                    Text(note)
                }
                .font(.callout)
                .accessibilityElement(children: .combine)
                .screenRegion("preview.large.note")
            }
            GeometryReader { room in
                let size = slide.size(fitting: room.size)
                SlidePicture(slide: slide, size: size, region: "preview.large")
                    .accessibilityHidden(true)
                    .overlay {
                        BreaksOverlay(slide: slide, size: size, hasFocus: hasFocus, takeFocus: takeFocus)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            VStack(spacing: 4) {
                HStack(spacing: 8) {
                    Text(slide.label)
                    Text(position)
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                ForEach(Array(slide.marks.marks.enumerated()), id: \.offset) { _, mark in
                    HStack(spacing: 6) {
                        MarkIcon(kind: mark.issue)
                            .accessibilityHidden(true)
                        Text(mark.label)
                    }
                    .font(.callout)
                }
            }
            .accessibilityElement(children: .combine)
            // The plain keys, always named; they act while the large view has the focus. The
            // `Slide` menu has the same four.
            Text(BreakChoice.keysLine)
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .screenRegion("preview.large.keys")
                .accessibilityLabel(BreakChoice.spokenKeysLine)
        }
        .padding(20)
        .contentShape(Rectangle())
        .onTapGesture(count: 2, perform: close)
    }
}

/// The marks, the cursor's outline, the pins and each verse's context menu, over the picture
/// `size` points large. Positions are the model's fractions of the slide.
private struct BreaksOverlay: View {
    let slide: PreviewSlide
    let size: CGSize
    let hasFocus: Bool
    let takeFocus: () -> Void
    @Environment(AppModel.self) private var model

    /// A mark's hit area: never less than this high, whatever the slide's size.
    private static let markHitHeight: CGFloat = 24
    private static let markHitWidth: CGFloat = 16
    private static let pinSize: CGFloat = 18

    var body: some View {
        let verses = model.preview.verses(of: slide.id)
        let cursor = model.preview.verseCursor
        let pins = model.pins(for: slide.id)
        ZStack(alignment: .topLeading) {
            ForEach(verses?.verses ?? [], id: \.unit) { verse in
                VerseRegion(slide: slide, verse: verse, size: size,
                            pin: pins.first { $0.unit == verse.unit }, takeFocus: takeFocus)
            }
            if let cursor, let verse = verses?.verses.first(where: { $0.unit == cursor }) {
                ForEach(Array(verse.rects.enumerated()), id: \.offset) { index, rect in
                    let frame = scaled(rect).insetBy(dx: -3, dy: 0)
                    RoundedRectangle(cornerRadius: 3)
                        .strokeBorder(hasFocus ? Color.accentColor : Color(nsColor: .systemGray), lineWidth: 2)
                        .frame(width: frame.width, height: frame.height)
                        .allowsHitTesting(false)
                        .screenRegion(index == 0 ? "preview.large.cursor" : "preview.large.cursor.\(index + 1)")
                        .position(x: frame.midX, y: frame.midY)
                }
            }
            ForEach(Array((verses?.marks ?? []).enumerated()), id: \.element.unit) { index, mark in
                let frame = scaled(mark.frame)
                let height = max(frame.height, Self.markHitHeight)
                Button {
                    takeFocus()
                    model.setDecision(.newSlide, unit: mark.unit, entry: slide.id.entry)
                } label: {
                    Rectangle()
                        .fill(Color(nsColor: .systemGray))
                        .frame(width: 2, height: frame.height)
                        .frame(width: Self.markHitWidth, height: height)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(model.markLabel(mark.unit))
                .accessibilityLabel(model.markLabel(mark.unit))
                .screenRegion("preview.large.mark.\(index + 1)")
                .position(x: frame.minX, y: frame.midY)
            }
            ForEach(Array(pins.enumerated()), id: \.element.unit) { index, pin in
                if let start = verses?.verses.first(where: { $0.unit == pin.unit })?.start {
                    let frame = scaled(start)
                    // A white pin on a filled circle reads over the text and over the black alike:
                    // the accent color, or gray when the decision changes nothing.
                    Image(systemName: "pin.circle.fill")
                        .resizable()
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, pin.changesNothing ? Color(nsColor: .systemGray) : Color.accentColor)
                        .frame(width: Self.pinSize, height: Self.pinSize)
                        .help(pin.label)
                        .accessibilityHidden(true)
                        .screenRegion("preview.large.pin.\(index + 1)")
                        // At the verse's start, a little over its line's top edge, clear of its number.
                        .position(x: frame.minX, y: frame.minY - Self.pinSize / 4)
                }
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    private func scaled(_ fraction: CGRect) -> CGRect {
        CGRect(x: fraction.minX * size.width, y: fraction.minY * size.height,
               width: fraction.width * size.width, height: fraction.height * size.height)
    }
}

/// One verse's lines: a click puts the cursor on it, a secondary click opens the four choices.
/// One element for VoiceOver, its name the verse and its pin, its actions the choices.
private struct VerseRegion: View {
    let slide: PreviewSlide
    let verse: SlideVerses.Verse
    let size: CGSize
    let pin: BreakPin?
    let takeFocus: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        Color.clear
            .frame(width: size.width, height: size.height)
            .contentShape(VerseShape(rects: verse.rects))
        .simultaneousGesture(TapGesture().onEnded {
            takeFocus()
            model.preview.setVerseCursor(verse.unit)
        })
        .contextMenu {
            ForEach(BreakChoice.allCases, id: \.self) { choice in
                Button(choice.title) { choose(choice) }
                    .disabled(choice == .join && !model.canJoin(verse.unit, on: slide.id))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.verseLabel(verse.unit))
        .accessibilityValue(pin?.label ?? "")
        .accessibilityActions {
            ForEach(BreakChoice.allCases, id: \.self) { choice in
                if choice != .join || model.canJoin(verse.unit, on: slide.id) {
                    Button(choice.title) { choose(choice) }
                }
            }
        }
    }

    private func choose(_ choice: BreakChoice) {
        takeFocus()
        model.setDecision(choice.decision, unit: verse.unit, entry: slide.id.entry)
    }
}

/// A verse's lines as one shape, in fractions of the frame it fills: only they take a click.
private struct VerseShape: Shape {
    let rects: [CGRect]

    func path(in frame: CGRect) -> Path {
        Path { path in
            for rect in rects {
                path.addRect(CGRect(x: frame.minX + rect.minX * frame.width, y: frame.minY + rect.minY * frame.height,
                                    width: rect.width * frame.width, height: rect.height * frame.height))
            }
        }
    }
}
