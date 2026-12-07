import AppKit
let data = try! Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
let boxes = try! JSONSerialization.jsonObject(with: data) as! [[String: Any]]
func h(_ s: NSAttributedString, _ w: CGFloat) -> CGFloat {
    let st = NSTextStorage(attributedString: s); let lm = NSLayoutManager(); st.addLayoutManager(lm)
    let tc = NSTextContainer(size: NSSize(width: w, height: .greatestFiniteMagnitude)); tc.lineFragmentPadding = 0
    lm.addTextContainer(tc); lm.ensureLayout(for: tc); return lm.usedRect(for: tc).height }
let a = try! NSAttributedString(data: (boxes[0]["rtf"] as! String).data(using: .utf8)!, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil)
let b = try! NSAttributedString(data: (boxes[1]["rtf"] as! String).data(using: .utf8)!, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil)
let words = b.string.split(separator: " ")
let w = CGFloat(boxes[0]["w"] as! Double)
for n in 0...3 {
    let m = NSMutableAttributedString(attributedString: a)
    if n > 0 { m.append(NSAttributedString(string: " " + words[0..<n].joined(separator: " "), attributes: a.attributes(at: a.length-1, effectiveRange: nil))) }
    m.removeAttribute(NSAttributedString.Key(rawValue: "NSSuperScript"), range: NSRange(location: 0, length: m.length))
    print("slide1 + \(n) words of slide2: height", h(m, w), "box", boxes[0]["h"]!)
}
