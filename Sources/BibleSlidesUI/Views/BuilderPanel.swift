import SwiftUI

/// The reference builder (IN-10), along the window's bottom while an entry is fixed or added: the
/// reference as it will be read (or what is missing) above three columns, books, chapters and
/// verses, each scrolling on its own. It never takes the keyboard: the entry's field keeps the
/// caret, the builder follows its text, and a click or a drag writes into it through the model.
struct BuilderPanel: View {
    let builder: Builder
    @Environment(AppModel.self) private var model

    /// The books column's width; the two grids share the rest.
    static let booksWidth: CGFloat = 240

    var body: some View {
        VStack(spacing: 0) {
            BuilderLine(line: builder.line)
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .screenRegion("builder.line")
            Look.rule.frame(height: 1)
            HStack(spacing: 0) {
                BooksColumn(rows: builder.books) { model.builderChoose(.book($0)) }
                    .frame(width: Self.booksWidth)
                    .screenRegion("builder.books")
                Look.rule.frame(width: 1)
                NumberGrid(title: "Chapters", cells: builder.chapters) { model.builderChoose(.chapter($0)) }
                    .screenRegion("builder.chapters")
                Look.rule.frame(width: 1)
                NumberGrid(title: "Verses", cells: builder.verses, choose: { model.builderChoose(.verse($0)) },
                           drag: { model.builderDragVerses(from: $0, to: $1) })
                    .screenRegion("builder.verses")
            }
        }
        // A pane of the window, as the Review column: its lines are the pane's own rules.
        .background(Look.pane)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Reference builder")
        .screenRegion("builder")
    }
}

/// The line above the columns: the reference as far as it is read, then what is missing or wrong.
private struct BuilderLine: View {
    let line: Builder.Line

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if let reference = line.reference {
                Text(reference)
                    .font(.headline)
            }
            if let prompt = line.prompt {
                Text(prompt)
            }
        }
        .lineLimit(1)
        .truncationMode(.middle)
        .accessibilityElement(children: .combine)
    }
}

/// The panel's top edge: dragged, it makes the panel taller or shorter within its bounds.
struct BuilderResizeEdge: View {
    @Binding var height: CGFloat
    /// The panel's height when the drag began.
    @State private var start: CGFloat?

    static let heights: ClosedRange<CGFloat> = 160...420
    static let defaultHeight: CGFloat = 240

    var body: some View {
        Divider()
            .overlay {
                // A taller grip than the line, so the edge is easy to catch.
                Color.clear
                    .frame(height: 8)
                    .contentShape(Rectangle())
                    .onHover { inside in
                        if inside { NSCursor.resizeUpDown.push() } else { NSCursor.pop() }
                    }
                    .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
                        .onChanged { drag in
                            let from = start ?? height
                            start = from
                            height = min(max(from - drag.translation.height, Self.heights.lowerBound), Self.heights.upperBound)
                        }
                        .onEnded { _ in start = nil })
            }
            .accessibilityHidden(true)
    }
}
