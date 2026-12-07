import AppKit
import SlidesCore

/// Draws a slide as ProPresenter will show it, from the deck and the theme alone (PRV-1): on
/// black, every box the slide has text for in its frame (the deck's moved frame when set), its
/// text laid out once at full size by the measurer (`TextKitMeasurer.layout`, the layout the fit
/// was measured on) and drawn scaled. It never lays text out itself, so the lines break where the
/// fit check says they break, at any size.
///
/// An overflowing box is outlined in red, and its lines that won't show are drawn dimmed. The
/// other marks are the view's overlays (`SlideMarks`).
///
/// Pure and safe to call from any thread: pictures are drawn off the main actor, and cached by
/// all they depend on (the slide, the layout, the size in pixels).
final class SlideRenderer: @unchecked Sendable {
    let measurer: TextKitMeasurer
    // `NSCache` is thread-safe; it is the only state.
    private let cache = NSCache<PictureKey, CGImage>()

    /// `measurer`: the planner's, so the picture is laid out as the fit was measured.
    init(measurer: TextKitMeasurer) {
        self.measurer = measurer
        cache.totalCostLimit = 256 << 20
    }

    /// The slide drawn at `size` points of `scale` pixels each; the same image for equal input
    /// while it is cached. Nil only for an empty size.
    func picture(of slide: DeckSlide, layout: Layout, size: CGSize, scale: CGFloat) -> CGImage? {
        let width = Int((size.width * scale).rounded()), height = Int((size.height * scale).rounded())
        guard width > 0, height > 0 else { return nil }
        let key = PictureKey(slide: slide, layout: layout, width: width, height: height, scale: scale)
        if let cached = cache.object(forKey: key) { return cached }

        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        // Points of `size`, origin at the top left, y down.
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: CGFloat(width) / size.width, y: -CGFloat(height) / size.height)
        drawing(of: slide, layout: layout, size: size).draw(in: context)
        guard let image = context.makeImage() else { return nil }
        cache.setObject(image, forKey: key, cost: image.bytesPerRow * height)
        return image
    }

    /// What `picture` draws: each box with the measurer's layout of its text, at full size.
    func drawing(of slide: DeckSlide, layout: Layout, size: CGSize) -> SlideDrawing {
        SlideDrawing(canvas: layout.size, size: size, boxes: layout.boxes.compactMap { drawn($0, on: slide) })
    }

    /// One box of the layout as the slide draws it; nil when the slide has no text for it.
    func drawn(_ themeBox: Box, on slide: DeckSlide) -> SlideDrawing.Box? {
        guard let deckBox = slide.boxes[themeBox.id] else { return nil }
        let box = themeBox.placed(deckBox)
        // A font that isn't installed stops the build before there is a slide to draw.
        guard let text = try? measurer.layout(deckBox.text, in: box) else { return nil }
        let overflows = slide.issues.contains { $0.kind == .overflow && $0.boxID == box.id }
        return SlideDrawing.Box(box: box, text: text, overflows: overflows)
    }
}

/// One slide ready to draw: its boxes, each with its text laid out at full size.
struct SlideDrawing {
    struct Box {
        /// The box as the slide shows it, in the slide's points.
        let box: SlidesCore.Box
        let text: TextLayout
        let overflows: Bool

        /// The lines that won't show whole, dimmed when drawn and counted by the overflow's mark:
        /// only in a box that overflows.
        var hiddenLines: [Int] {
            guard overflows else { return [] }
            return text.lines.indices.filter { !box.shows(lineFrom: text.lines[$0].rect.minY, to: text.lines[$0].rect.maxY) }
        }
    }

    /// The slide's size, in its points.
    let canvas: CGSize
    /// The size drawn at, in points.
    let size: CGSize
    let boxes: [Box]

    /// Draws into `context`, whose user space is `size` points, origin top left, y down.
    func draw(in context: CGContext) {
        context.setFillColor(SlidePaint.background)
        context.fill(CGRect(origin: .zero, size: size))
        let scaleX = size.width / canvas.width, scaleY = size.height / canvas.height
        for box in boxes {
            context.saveGState()
            context.scaleBy(x: scaleX, y: scaleY)
            context.translateBy(x: box.box.frame.minX, y: box.box.frame.minY)
            box.drawText(in: context)
            context.restoreGState()
            if box.overflows {
                let frame = box.box.frame.applying(CGAffineTransform(scaleX: scaleX, y: scaleY))
                let width = SlidePaint.overflowOutlineWidth
                context.setStrokeColor(SlidePaint.overflowOutline)
                context.setLineWidth(width)
                // Around the box, not on it, so the text at the box's edge stays readable; but on
                // the slide, so a box at the slide's edge keeps its outline there.
                let outline = frame.insetBy(dx: -width / 2, dy: -width / 2)
                    .intersection(CGRect(origin: .zero, size: size).insetBy(dx: width / 2, dy: width / 2))
                if !outline.isNull { context.stroke(outline) }
            }
        }
    }
}

extension SlideDrawing.Box {
    /// The text in the box's coordinates: the lines that show as laid out, the hidden ones (above
    /// and below them) dimmed, never left out.
    func drawText(in context: CGContext) {
        let hidden = hiddenLines
        guard !hidden.isEmpty else { return text.draw(in: context) }
        let middle = (box.style.margins.top + box.frame.height - box.style.margins.bottom) / 2
        let rects = hidden.map { text.lines[$0].rect }
        let far: CGFloat = 1e6
        let top = rects.filter { $0.midY < middle }.map(\.maxY).max() ?? -far
        let bottom = rects.filter { $0.midY >= middle }.map(\.minY).min() ?? far

        context.saveGState()
        context.clip(to: CGRect(x: -far, y: top, width: 2 * far, height: bottom - top))
        text.draw(in: context)
        context.restoreGState()

        context.saveGState()
        context.clip(to: [CGRect(x: -far, y: -far, width: 2 * far, height: top + far),
                          CGRect(x: -far, y: bottom, width: 2 * far, height: far)])
        context.setAlpha(SlidePaint.hiddenTextOpacity)
        text.draw(in: context)
        context.restoreGState()
    }
}

/// A picture's cache key: everything the picture depends on, compared whole.
private final class PictureKey: NSObject {
    let slide: DeckSlide
    let layout: Layout
    let width: Int
    let height: Int
    /// The same pixels at another scale differ: the outline is drawn in points.
    let scale: CGFloat

    init(slide: DeckSlide, layout: Layout, width: Int, height: Int, scale: CGFloat) {
        self.slide = slide
        self.layout = layout
        self.width = width
        self.height = height
        self.scale = scale
    }

    override var hash: Int {
        var hasher = Hasher()
        hasher.combine(layout.id)
        hasher.combine(width)
        hasher.combine(height)
        hasher.combine(scale)
        hasher.combine(slide.label)
        for id in slide.boxes.keys.sorted() {
            hasher.combine(id)
            for segment in slide.boxes[id]!.text.segments { hasher.combine(segment.text) }
        }
        return hasher.finalize()
    }

    override func isEqual(_ object: Any?) -> Bool {
        guard let other = object as? PictureKey else { return false }
        return width == other.width && height == other.height && scale == other.scale
            && slide == other.slide && layout == other.layout
    }
}
