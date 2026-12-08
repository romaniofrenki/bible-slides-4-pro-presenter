import CoreGraphics

/// A verse's line rects as the outline of the cursor: one shape, not a box a line. Lines one under
/// another make one rectilinear polygon with a step where the width changes; a verse in two boxes
/// (two languages) makes one polygon a box. Fractions of the slide in, fractions out.
enum VerseOutline {
    /// The polygons, each clockwise from the top right, its corners only. `growing`: how far the
    /// left and right edges move out (the top and the bottom stay).
    static func polygons(of rects: [CGRect], growingBy growing: CGFloat) -> [[CGPoint]] {
        var groups: [[CGRect]] = []
        for rect in rects {
            if let last = groups.last?.last, continues(rect, after: last) {
                groups[groups.count - 1].append(rect)
            } else {
                groups.append([rect])
            }
        }
        return groups.map { polygon(of: $0, growingBy: growing) }
    }

    /// The box round a polygon's corners.
    static func bounds(of polygon: [CGPoint]) -> CGRect {
        let xs = polygon.map(\.x), ys = polygon.map(\.y)
        guard let minX = xs.min(), let maxX = xs.max(), let minY = ys.min(), let maxY = ys.max() else { return .zero }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    /// `rect` is the next line of the box `last` is in: under it, the gap no more than a line's
    /// height (line spacing), and sharing some width.
    private static func continues(_ rect: CGRect, after last: CGRect) -> Bool {
        let gap = rect.minY - last.maxY
        return gap > -last.height * 0.1 && gap <= last.height * 0.5 && rect.minX < last.maxX && last.minX < rect.maxX
    }

    private static func polygon(of lines: [CGRect], growingBy growing: CGFloat) -> [CGPoint] {
        // Where each line's band starts and ends: neighbours meet in the middle of the gap between them.
        let tops = lines.indices.map { $0 == 0 ? lines[0].minY : (lines[$0 - 1].maxY + lines[$0].minY) / 2 }
        let bottoms = lines.indices.map { $0 == lines.count - 1 ? lines[$0].maxY : tops[$0 + 1] }
        var points: [CGPoint] = []
        for index in lines.indices {
            points.append(CGPoint(x: lines[index].maxX + growing, y: tops[index]))
            points.append(CGPoint(x: lines[index].maxX + growing, y: bottoms[index]))
        }
        for index in lines.indices.reversed() {
            points.append(CGPoint(x: lines[index].minX - growing, y: bottoms[index]))
            points.append(CGPoint(x: lines[index].minX - growing, y: tops[index]))
        }
        return corners(of: points)
    }

    /// Without repeated points and without points in the middle of a straight run.
    private static func corners(of points: [CGPoint]) -> [CGPoint] {
        func close(_ a: CGFloat, _ b: CGFloat) -> Bool { abs(a - b) < 1e-9 }
        func same(_ a: CGPoint, _ b: CGPoint) -> Bool { close(a.x, b.x) && close(a.y, b.y) }
        var distinct: [CGPoint] = []
        for point in points where distinct.last.map({ !same($0, point) }) ?? true { distinct.append(point) }
        if distinct.count > 1, same(distinct[0], distinct[distinct.count - 1]) { distinct.removeLast() }
        return distinct.indices.compactMap { index in
            let before = distinct[(index + distinct.count - 1) % distinct.count]
            let after = distinct[(index + 1) % distinct.count]
            let point = distinct[index]
            let straight = (close(before.x, point.x) && close(point.x, after.x)) || (close(before.y, point.y) && close(point.y, after.y))
            return straight ? nil : point
        }
    }
}
