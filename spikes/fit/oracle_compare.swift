// Usage: swift spikes/fit/oracle_compare.swift slides.json [superscript-scale, default 0.74] [verbose]   (slides.json from oracle_extract.py, or boxes.json)
// ProPresenter is the oracle: wherever its slide n+1 starts mid-verse (no superscript at index 0), slide n must fit
// its box and slide n + the next word must overflow. Also checks that every ProPresenter slide fits.
// Runs each check under several superscript models and prints one row per split point.
import AppKit

let entries = try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))) as! [[String: Any]]
let scale = CommandLine.arguments.count > 2 ? CGFloat(Double(CommandLine.arguments[2])!) : 0.74
let verbose = CommandLine.arguments.count > 3
let superKey = NSAttributedString.Key(rawValue: "NSSuperScript")

func read(_ rtf: String) -> NSAttributedString {
    try! NSAttributedString(data: rtf.data(using: .utf8)!, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil)
}

func layout(_ s: NSAttributedString, width: CGFloat) -> (height: CGFloat, lines: Int) {
    let storage = NSTextStorage(attributedString: s)
    let lm = NSLayoutManager(); storage.addLayoutManager(lm)
    let tc = NSTextContainer(size: NSSize(width: width, height: .greatestFiniteMagnitude))
    tc.lineFragmentPadding = 0
    lm.addTextContainer(tc); lm.ensureLayout(for: tc)
    var lines = 0, idx = 0
    while idx < lm.numberOfGlyphs { var r = NSRange(); lm.lineFragmentRect(forGlyphAt: idx, effectiveRange: &r); idx = NSMaxRange(r); lines += 1 }
    return (lm.usedRect(for: tc).height, lines)
}

/// Superscript models. Every model keeps the RTF's font, size and paragraph style (line_height_multiple 1, no spacing).
enum Model: String, CaseIterable {
    case asIs = "as-is"      // NSSuperScript kept: AppKit raises the baseline (taller first line), number at full size
    case plain = "full-size" // NSSuperScript removed: number inline at full size (the model in the format note)
    case small = "small"     // NSSuperScript removed: number inline at `scale` x the font size, baseline not raised
}

func apply(_ m: Model, _ src: NSAttributedString) -> NSAttributedString {
    let s = NSMutableAttributedString(attributedString: src)
    let all = NSRange(location: 0, length: s.length)
    switch m {
    case .asIs: break
    case .plain: s.removeAttribute(superKey, range: all); s.removeAttribute(.baselineOffset, range: all)
    case .small:
        s.enumerateAttribute(superKey, in: all) { v, r, _ in
            guard let n = v as? Int, n != 0, let f = s.attribute(.font, at: r.location, effectiveRange: nil) as? NSFont else { return }
            s.addAttribute(.font, value: NSFont(descriptor: f.fontDescriptor, size: f.pointSize * scale)!, range: r)
        }
        s.removeAttribute(superKey, range: all); s.removeAttribute(.baselineOffset, range: all)
    }
    return s
}

func plus(_ s: NSAttributedString, _ word: String) -> NSAttributedString {
    let m = NSMutableAttributedString(attributedString: s)
    var attrs = s.attributes(at: s.length - 1, effectiveRange: nil); attrs[superKey] = nil
    let trimmed = m.string.reversed().prefix { $0 == " " }.count
    m.deleteCharacters(in: NSRange(location: m.length - trimmed, length: trimmed))
    m.append(NSAttributedString(string: " " + word, attributes: attrs))
    return m
}

// Sequences of slides per (group, box name), in file order.
var seqs: [(key: String, items: [[String: Any]])] = []
for e in entries {
    let key = "\(e["group"] as! String) | \(e["name"] as! String)"
    if let i = seqs.firstIndex(where: { $0.key == key }) { seqs[i].items.append(e) } else { seqs.append((key, [e])) }
}

var fail: [Model: Int] = [:], overflowSlides: [Model: Int] = [:], splits = 0, slides = 0
print("box | slide n | box h | " + Model.allCases.map { "\($0.rawValue): n (lines) / n+word (lines)" }.joined(separator: " | ") + " | next word")
for (key, items) in seqs where key.lowercased().contains("verse") {
    let texts = items.map { read($0["rtf"] as! String) }
    var tightest: CGFloat = 0
    for (i, t) in texts.enumerated() {
        let w = CGFloat(items[i]["w"] as! Double), h = CGFloat(items[i]["h"] as! Double)
        slides += 1
        tightest = max(tightest, layout(apply(.small, t), width: w).height)
        for m in Model.allCases where layout(apply(m, t), width: w).height > h {
            overflowSlides[m, default: 0] += 1
            if verbose { print("OVERFLOW \(m.rawValue): \(key) slide \(i + 1)") }
        }
        guard i + 1 < texts.count, texts[i + 1].length > 0,
              (texts[i + 1].attribute(superKey, at: 0, effectiveRange: nil) as? Int ?? 0) == 0 else { continue }
        let word = String(texts[i + 1].string.split(separator: " ").first ?? "")
        splits += 1
        var cells: [String] = []
        for m in Model.allCases {
            let a = layout(apply(m, t), width: w), b = layout(apply(m, plus(t, word)), width: w)
            let ok = a.height <= h && b.height > h
            if !ok { fail[m, default: 0] += 1 }
            cells.append(String(format: "%.1f (%d) / %.1f (%d) %@", a.height, a.lines, b.height, b.lines, ok ? "ok" : "MISMATCH"))
        }
        print(String(format: "%@ | %d | %.1f | ", key, i + 1, h) + cells.joined(separator: " | ") + " | \(word)")
    }
    let f = texts.last!.attribute(.font, at: max(texts.last!.length - 1, 0), effectiveRange: nil) as? NSFont
    print(String(format: "  %@: %d slides, %.0f pt, box h %.1f, tallest slide (small) %.1f", key, texts.count, f?.pointSize ?? 0, items[0]["h"] as! Double, tightest))
}
print("\nsplit points: \(splits); verse-box slides checked: \(slides)")
for m in Model.allCases {
    print("\(m.rawValue): split mismatches \(fail[m] ?? 0)/\(splits); ProPresenter slides the model calls overflowing \(overflowSlides[m] ?? 0)/\(slides)")
}
