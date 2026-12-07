import AppKit
let data = try! Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
let boxes = try! JSONSerialization.jsonObject(with: data) as! [[String: Any]]
func layout(_ s: NSAttributedString, width: CGFloat) -> (CGFloat, Int) {
    let storage = NSTextStorage(attributedString: s)
    let lm = NSLayoutManager(); storage.addLayoutManager(lm)
    let tc = NSTextContainer(size: NSSize(width: width, height: .greatestFiniteMagnitude))
    tc.lineFragmentPadding = 0
    lm.addTextContainer(tc); lm.ensureLayout(for: tc)
    var lines = 0; var idx = 0
    while idx < lm.numberOfGlyphs { var r = NSRange(); lm.lineFragmentRect(forGlyphAt: idx, effectiveRange: &r); idx = NSMaxRange(r); lines += 1 }
    return (lm.usedRect(for: tc).height, lines)
}
for b in boxes.prefix(4) {
    let rtf = (b["rtf"] as! String).data(using: .utf8)!
    let s = try! NSAttributedString(data: rtf, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil)
    let plain = NSMutableAttributedString(attributedString: s)
    plain.removeAttribute(NSAttributedString.Key(rawValue: "NSSuperScript"), range: NSRange(location: 0, length: plain.length))
    plain.removeAttribute(.baselineOffset, range: NSRange(location: 0, length: plain.length))
    let w = CGFloat(b["w"] as! Double), h = b["h"] as! Double
    let (u1, l1) = layout(s, width: w); let (u2, l2) = layout(plain, width: w)
    let font = s.attribute(.font, at: s.length-1, effectiveRange: nil) as! NSFont
    let lm = NSLayoutManager()
    print(String(format: "%@ box h %.0f | with super: %.1f (%d lines) | no super: %.1f (%d lines) | font %@ %.0f defaultLineHeight %.1f", b["label"] as! String, h, u1, l1, u2, l2, font.fontName, font.pointSize, lm.defaultLineHeight(for: font)))
}
