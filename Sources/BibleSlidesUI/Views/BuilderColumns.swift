import SlidesCore
import SwiftUI

/// The builder's books: a list of the translation's names. The keys' item has the selection's
/// look, the chosen book a check mark, each book an ambiguous name could be a question mark; a
/// book the translation lacks is dimmed and can't be clicked. The keys' item, else the chosen
/// book, is kept in view. Rows are plain buttons, never the focus: the field keeps the caret.
struct BooksColumn: View {
    let rows: [Builder.BookRow]
    let choose: (Book) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ColumnTitle(text: "Books")
            ScrollViewReader { scroller in
                ScrollView {
                    // 66 rows at most: not lazy, so a row scrolled to is always laid out.
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(rows) { row in
                            BookRowView(row: row) { choose(row.book) }
                                .id(row.book)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                }
                // A turn later: the rows shown may not be laid out yet. Also when the rows change
                // around the same target (the filter gives way to every book once numbers follow).
                .onAppear { DispatchQueue.main.async { scroll(scroller) } }
                .onChange(of: rows.map(\.book)) { DispatchQueue.main.async { scroll(scroller) } }
                .onChange(of: target) { DispatchQueue.main.async { scroll(scroller) } }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Books")
    }

    /// The row to keep in view.
    private var target: Book? {
        (rows.first(where: \.isHighlighted) ?? rows.first(where: \.isChosen))?.book
    }

    private func scroll(_ scroller: ScrollViewProxy) {
        if let target { scroller.scrollTo(target, anchor: .center) }
    }
}

private struct BookRowView: View {
    let row: Builder.BookRow
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            HStack(spacing: 6) {
                mark
                    .frame(width: WarningMark.width)
                Text(row.name)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 3)
            .foregroundStyle(row.isHighlighted ? AnyShapeStyle(Color(nsColor: .alternateSelectedControlTextColor))
                             : row.isAvailable ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary))
            .background {
                if row.isHighlighted {
                    RoundedRectangle(cornerRadius: 5)
                        .fill(Color(nsColor: .selectedContentBackgroundColor))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .disabled(!row.isAvailable)
        .accessibilityLabel(row.name)
        .accessibilityAddTraits(row.isChosen ? .isSelected : [])
    }

    @ViewBuilder private var mark: some View {
        if row.isChosen {
            Image(systemName: "checkmark")
                .accessibilityLabel("Chosen")
        } else if row.isCandidate {
            Image(systemName: "questionmark.circle")
                .accessibilityLabel("Could be this book")
        } else {
            Color.clear.frame(height: 1)
        }
    }
}

/// A grid of chapter or verse numbers, scrolling on its own. A click chooses a number; with
/// `drag`, a drag across numbers chooses the range from its ends, lit while it is dragged. The
/// selected numbers are filled with the accent color, the keys' item is ringed and kept in view.
/// The cells are no controls: the field keeps the caret.
struct NumberGrid: View {
    let title: String
    let cells: [Builder.NumberCell]
    let choose: (Int) -> Void
    var drag: ((Int, Int) -> Void)?

    /// A cell's size and the gap between cells: at least 28 × 24, as the design asks.
    static let cell = CGSize(width: 36, height: 26)
    static let gap: CGFloat = 4
    static let inset: CGFloat = 8

    /// The numbers under a drag still running: its first and its current one.
    @State private var dragging: (from: Int, to: Int)?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ColumnTitle(text: title)
            GeometryReader { geometry in
                let columns = max(1, Int((geometry.size.width - 2 * Self.inset + Self.gap) / (Self.cell.width + Self.gap)))
                ScrollViewReader { scroller in
                    ScrollView {
                        LazyVGrid(columns: Array(repeating: GridItem(.fixed(Self.cell.width), spacing: Self.gap), count: columns),
                                  alignment: .leading, spacing: Self.gap) {
                            ForEach(cells) { cell in
                                NumberCellView(cell: cell, isLit: cell.isSelected || isDragged(cell.number))
                                    .id(cell.number)
                                    .accessibilityAction { choose(cell.number) }
                            }
                        }
                        .contentShape(Rectangle())
                        .gesture(gesture(columns: columns))
                        // Room for the keys' ring around the first row.
                        .padding(.horizontal, Self.inset)
                        .padding(.vertical, 4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .onAppear { DispatchQueue.main.async { scroll(scroller) } }
                    .onChange(of: highlighted) { scroll(scroller) }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private var highlighted: Int? {
        cells.first(where: \.isHighlighted)?.number
    }

    private func scroll(_ scroller: ScrollViewProxy) {
        if let highlighted { scroller.scrollTo(highlighted) }
    }

    private func isDragged(_ number: Int) -> Bool {
        guard let dragging else { return false }
        return (min(dragging.from, dragging.to)...max(dragging.from, dragging.to)).contains(number)
    }

    /// A press and release on one cell is a click; across cells, with `drag`, a range.
    private func gesture(columns: Int) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard let from = number(at: value.startLocation, columns: columns),
                      let to = number(at: value.location, columns: columns) else { return }
                dragging = drag == nil ? nil : (from, to)
            }
            .onEnded { value in
                dragging = nil
                guard let from = number(at: value.startLocation, columns: columns),
                      let to = number(at: value.location, columns: columns) else { return }
                if from == to { choose(from) } else { drag?(from, to) }
            }
    }

    /// The number of the cell under `point`, in the grid's own space; nil in a gap or past the end.
    private func number(at point: CGPoint, columns: Int) -> Int? {
        let step = CGSize(width: Self.cell.width + Self.gap, height: Self.cell.height + Self.gap)
        guard point.x >= 0, point.y >= 0 else { return nil }
        let column = Int(point.x / step.width), row = Int(point.y / step.height)
        guard column < columns, point.x - CGFloat(column) * step.width <= Self.cell.width,
              point.y - CGFloat(row) * step.height <= Self.cell.height else { return nil }
        let index = row * columns + column
        return cells.indices.contains(index) ? cells[index].number : nil
    }
}

private struct NumberCellView: View {
    let cell: Builder.NumberCell
    /// Selected, or inside a drag still running.
    let isLit: Bool

    var body: some View {
        Text("\(cell.number)")
            .monospacedDigit()
            .foregroundStyle(isLit ? AnyShapeStyle(Color(nsColor: .alternateSelectedControlTextColor)) : AnyShapeStyle(.primary))
            .frame(width: NumberGrid.cell.width, height: NumberGrid.cell.height)
            .background {
                RoundedRectangle(cornerRadius: 5)
                    .fill(isLit ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Look.control))
            }
            .overlay {
                // Just outside the cell, in the gap, so it shows on a lit cell too.
                if cell.isHighlighted {
                    RoundedRectangle(cornerRadius: 7)
                        .strokeBorder(Color(nsColor: .keyboardFocusIndicatorColor), lineWidth: 2)
                        .padding(-2)
                }
            }
            .accessibilityElement()
            .accessibilityLabel(cell.label)
            .accessibilityAddTraits(cell.isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

/// A column's name over it, a hairline under it: a row scrolled under the name is cut by a line,
/// not by the name's own edge.
private struct ColumnTitle: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(text)
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.top, 8)
            Look.rule.frame(height: 1)
        }
        .accessibilityHidden(true)
    }
}
