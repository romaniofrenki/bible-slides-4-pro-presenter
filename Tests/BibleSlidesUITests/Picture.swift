import AppKit
import CoreGraphics
import Foundation

/// A picture's pixels as 8-bit RGBA, top row first: enough to tell a region that holds drawn
/// content from one that is a single flat color.
struct Picture {
    let width: Int
    let height: Int
    /// RGBA, row by row from the top.
    private let pixels: [UInt8]

    struct Unreadable: Error {}

    /// Reads a PNG, whatever its own pixel format, by drawing it into an RGBA context.
    init(png data: Data) throws {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { throw Unreadable() }
        try self.init(image: image)
    }

    /// Reads an image, whatever its own pixel format, by drawing it into an RGBA context.
    init(image: CGImage) throws {
        width = image.width
        height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return true
        }
        guard drawn else { throw Unreadable() }
        self.pixels = pixels
    }

    /// A made-up picture: `color` everywhere, then each of `marks` (a rect in pixels, top left
    /// origin) in its own color.
    init(width: Int, height: Int, color: [UInt8], marks: [(CGRect, [UInt8])] = []) {
        self.width = width
        self.height = height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                let point = CGPoint(x: Double(x) + 0.5, y: Double(y) + 0.5)
                let fill = marks.last { $0.0.contains(point) }?.1 ?? color
                pixels.replaceSubrange((y * width + x) * 4 ..< (y * width + x) * 4 + 4, with: fill)
            }
        }
        self.pixels = pixels
    }

    /// The pixel at `x`, `y` (from the top left): red, green, blue, alpha.
    func pixel(_ x: Int, _ y: Int) -> [UInt8] {
        Array(pixels[(y * width + x) * 4 ..< (y * width + x) * 4 + 4])
    }

    /// Whether the picture is drawn in the dark appearance: its average brightness (the mean of
    /// red, green and blue over every pixel) is under 100 of 255. A light window's grounds are
    /// near white, so it is far above; a dark one's light text and colored slides stay far below.
    var isDark: Bool {
        guard width > 0, height > 0 else { return false }
        var total = 0
        for index in stride(from: 0, to: pixels.count, by: 4) {
            total += Int(pixels[index]) + Int(pixels[index + 1]) + Int(pixels[index + 2])
        }
        return Double(total) / Double(width * height * 3) < 100
    }

    /// Whether every pixel of `rect` (in pixels, top left origin; clipped to the picture) is
    /// within `tolerance` of the first one in each channel: one flat color, allowing for
    /// anti-aliasing and dithering. Every pixel is looked at, so a thin line of text counts.
    func isFlat(in rect: CGRect, tolerance: UInt8 = 40) -> Bool {
        let area = rect.integral.intersection(CGRect(x: 0, y: 0, width: width, height: height))
        guard !area.isEmpty else { return true }
        let first = (Int(area.minY) * width + Int(area.minX)) * 4
        for y in Int(area.minY)..<Int(area.maxY) {
            for x in Int(area.minX)..<Int(area.maxX) {
                let index = (y * width + x) * 4
                for channel in 0..<3 where pixels[index + channel].distance(to: pixels[first + channel]).magnitude > tolerance {
                    return false
                }
            }
        }
        return true
    }
}

/// `<name>.regions.json` next to each picture: the window's size and scale, and each named
/// region's frame, in points, origin top left.
struct RegionFile: Decodable {
    var size: [Double]
    var scale: Double
    var regions: [String: [Double]]

    /// A region's frame in points, as the file gives it.
    func points(of name: String) -> CGRect? {
        guard let frame = regions[name], frame.count == 4 else { return nil }
        return CGRect(x: frame[0], y: frame[1], width: frame[2], height: frame[3])
    }

    /// A region's frame in the picture's pixels.
    func pixels(of name: String) -> CGRect? {
        points(of: name).map { CGRect(x: $0.minX * scale, y: $0.minY * scale, width: $0.width * scale, height: $0.height * scale) }
    }
}
