import AppKit
let data = try! Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
let boxes = try! JSONSerialization.jsonObject(with: data) as! [[String: Any]]
func measure(_ s: NSAttributedString, width: CGFloat) -> CGFloat {
    let storage = NSTextStorage(attributedString: s)
    let lm = NSLayoutManager(); storage.addLayoutManager(lm)
    let tc = NSTextContainer(size: NSSize(width: width, height: .greatestFiniteMagnitude))
    tc.lineFragmentPadding = 0
    lm.addTextContainer(tc); lm.ensureLayout(for: tc)
    return lm.usedRect(for: tc).height
}
for b in boxes {
    let rtf = (b["rtf"] as! String).data(using: .utf8)!
    let s = try! NSAttributedString(data: rtf, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil)
    let w = b["w"] as! Double, h = b["h"] as! Double
    let used = measure(s, width: CGFloat(w))
    let lines = s.string.count
    print(String(format: "%@ | %@ | %@ | box %.0fx%.0f | used h %.1f | %@ | chars %d", b["group"] as! String, b["label"] as! String, b["name"] as! String, w, h, used, used <= h ? "FITS" : "OVERFLOW", lines))
}
