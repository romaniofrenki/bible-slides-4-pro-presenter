import SwiftUI

/// Places its views side by side at their own size, leading, and starts a new row when the next
/// one wouldn't fit: a row of controls that wraps in a narrow window instead of clipping. Its
/// size follows from the width it is offered alone, so it never sends the window's layout round
/// in a loop (as `ViewThatFits` does when the inspector opens beside it).
struct FlowLayout: Layout {
    var spacing: CGFloat = 20
    var rowSpacing: CGFloat = 10

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let rows = self.rows(of: subviews, within: proposal.width ?? .infinity)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + rowSpacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        var y = bounds.minY
        for row in rows(of: subviews, within: bounds.width) {
            var x = bounds.minX
            for (index, size) in zip(row.indices, row.sizes) {
                // Each view centered in its row's height.
                subviews[index].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2),
                                      proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + rowSpacing
        }
    }

    /// The last text baseline is the last row's, so a control beside the flow lines up with it.
    func explicitAlignment(of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize,
                           subviews: Subviews, cache: inout Void) -> CGFloat? {
        guard guide == .lastTextBaseline else { return nil }
        let rows = rows(of: subviews, within: bounds.width)
        guard let last = rows.last, let index = last.indices.first, let size = last.sizes.first else { return nil }
        let top = rows.dropLast().map { $0.height + rowSpacing }.reduce(bounds.minY, +)
        let baseline = subviews[index].dimensions(in: ProposedViewSize(size))[.lastTextBaseline]
        return top + (last.height - size.height) / 2 + baseline
    }

    private struct Row {
        var indices: [Int] = []
        var sizes: [CGSize] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    /// The subviews in rows no wider than `width`; a view wider than that has a row of its own.
    private func rows(of subviews: Subviews, within width: CGFloat) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for (index, subview) in subviews.enumerated() {
            let size = subview.sizeThatFits(.unspecified)
            let widthWithIt = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            if !row.indices.isEmpty && widthWithIt > width {
                rows.append(row)
                row = Row()
            }
            row.width = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.indices.append(index)
            row.sizes.append(size)
        }
        if !row.indices.isEmpty { rows.append(row) }
        return rows
    }
}
