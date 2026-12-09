import AppKit

// Draws the app icon (docs/system/app.md, "The app icon"): three slides fanned on a light rounded
// square, the front one black with white text lines and the orange group bar under it, as the
// app's preview shows a slide. Every size is drawn from the vectors, not scaled down from 1024;
// 16 and 32 pixels get two thicker text lines, which stay legible there.
//
// Usage: swift Scripts/icon/draw-icon.swift <folder.iconset>    (Scripts/make-icon.sh runs it)

let srgb = CGColorSpace(name: CGColorSpace.sRGB)!

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255, alpha: alpha)
}

func roundedRect(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

/// The macOS icon shape: a superellipse, close to the system's continuous-corner square.
func squircle(_ rect: CGRect) -> CGPath {
    let path = CGMutablePath()
    let steps = 1440
    for i in 0...steps {
        let t = CGFloat(i) / CGFloat(steps) * 2 * .pi
        let c = cos(t), s = sin(t)
        let point = CGPoint(x: rect.midX + rect.width / 2 * (c < 0 ? -1 : 1) * pow(abs(c), 0.4),
                            y: rect.midY + rect.height / 2 * (s < 0 ? -1 : 1) * pow(abs(s), 0.4))
        i == 0 ? path.move(to: point) : path.addLine(to: point)
    }
    path.closeSubpath()
    return path
}

/// The icon at `pixels` × `pixels`, drawn on the 1024 grid (the 824 square at a 100 inset).
func icon(pixels: Int) -> CGImage {
    let k = CGFloat(pixels) / 1024
    let small = pixels <= 32
    let c = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: srgb,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    // y down, in grid units. Shadows aren't scaled by the transform, so their sizes are times k.
    c.translateBy(x: 0, y: CGFloat(pixels)); c.scaleBy(x: k, y: -k)

    func fill(_ path: CGPath, _ color: CGColor) { c.addPath(path); c.setFillColor(color); c.fillPath() }
    func shadow(_ y: CGFloat, _ blur: CGFloat, _ alpha: CGFloat) {
        c.setShadow(offset: CGSize(width: 0, height: -y * k), blur: blur * k, color: rgb(0x000000, alpha))
    }

    let tile = squircle(CGRect(x: 100, y: 100, width: 824, height: 824))
    c.saveGState(); shadow(10, 24, 0.3); fill(tile, rgb(0xFFFFFF)); c.restoreGState()
    c.saveGState(); c.addPath(tile); c.clip()
    c.drawLinearGradient(CGGradient(colorsSpace: srgb, colors: [rgb(0xFFFFFF), rgb(0xDCDFE6)] as CFArray, locations: nil)!,
                         start: CGPoint(x: 0, y: 100), end: CGPoint(x: 0, y: 924), options: [])

    func slide(center: CGPoint, degrees: CGFloat, body: CGColor, front: Bool) {
        c.saveGState()
        c.translateBy(x: center.x, y: center.y); c.rotate(by: degrees * .pi / 180)
        c.saveGState(); shadow(8, 20, 0.25)
        fill(roundedRect(CGRect(x: -270, y: -152, width: 540, height: 304), 22), body)
        c.restoreGState()
        if front {
            fill(roundedRect(CGRect(x: -270, y: 168, width: 540, height: small ? 30 : 20), small ? 15 : 10), rgb(0xFF9F0A))
            let lines: [CGFloat] = small ? [380, 260] : [360, 420, 250]
            let height: CGFloat = small ? 46 : 28, gap: CGFloat = small ? 92 : 58
            let top = -(CGFloat(lines.count - 1) * gap + height) / 2
            for (i, width) in lines.enumerated() {
                fill(roundedRect(CGRect(x: -width / 2, y: top + CGFloat(i) * gap, width: width, height: height), height / 2), rgb(0xFFFFFF))
            }
        }
        c.restoreGState()
    }
    slide(center: CGPoint(x: 470, y: 360), degrees: -9, body: rgb(0x8A909C), front: false)
    slide(center: CGPoint(x: 500, y: 440), degrees: -4, body: rgb(0x454A55), front: false)
    slide(center: CGPoint(x: 530, y: 530), degrees: 0, body: rgb(0x0B0B0F), front: true)
    c.restoreGState()
    return c.makeImage()!
}

let folder = CommandLine.arguments.count == 2 ? CommandLine.arguments[1] : ""
guard folder.hasSuffix(".iconset") else {
    FileHandle.standardError.write("usage: swift Scripts/icon/draw-icon.swift <folder.iconset>\n".data(using: .utf8)!)
    exit(2)
}
try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = scale == 1 ? "icon_\(points)x\(points).png" : "icon_\(points)x\(points)@2x.png"
        let data = NSBitmapImageRep(cgImage: icon(pixels: points * scale)).representation(using: .png, properties: [:])!
        try data.write(to: URL(fileURLWithPath: folder).appendingPathComponent(name))
    }
}
