// Usage: swift spikes/rtf/rtf_spike.swift [--theme theme.txt] [--out DIR] slides.json...
//   slides.json  from spikes/fit/oracle_extract.py (one entry per text box: group, cue, name, w, h, rtf, ...)
//   --theme      a protoc text decode of a COPY of the theme file; adds the "style copied from the theme box" variant
//   --out        writes our RTF next to ProPresenter's for every box whose bytes differ (keep it under local/)
// For every box ProPresenter wrote: read its RTF (A), keep only the plain structure (verse-number runs and text runs),
// rebuild the attributed string from scratch with the recipe below (B), write B as RTF with Cocoa, compare the bytes,
// read our RTF back (C), compare A and C as attributed strings, and measure A and C under the S2 model.
// Prints no verse text: only references, box names, counts and numbers.
import AppKit

let superKey = NSAttributedString.Key(rawValue: "NSSuperScript")

// MARK: - The recipe (what the app's Styler / .pro writer would do)

/// What a box needs from its theme box to style text: font, size, color, alignment.
struct BoxStyle {
    var fontName = "HelveticaNeue"
    var size: CGFloat
    var alignment: NSTextAlignment   // theme ALIGNMENT_LEFT (proto 0, field absent) -> .left; ALIGNMENT_RIGHT (1) -> .right
    var color = NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)

    var attributes: [NSAttributedString.Key: Any] {
        let p = NSMutableParagraphStyle()
        p.alignment = alignment
        p.tabStops = []                       // the default style has 12 tab stops; Cocoa would write \tx560\tx1120...
        p.defaultTabInterval = 84             // theme default_tab_interval 84 -> \pardeftab1680 and \deftab1680
        p.tighteningFactorForTruncation = 0   // -> \partightenfactor0
        return [.font: NSFont(name: fontName, size: size)!, .foregroundColor: color, .paragraphStyle: p]
    }
}

/// One run of a box's text: a verse number (superscript) or plain text.
enum Piece: Equatable { case number(String), text(String) }

/// The attributed string for a box: every run gets the box style; verse numbers add NSSuperScript = 1 at full size.
func build(_ pieces: [Piece], _ base: [NSAttributedString.Key: Any]) -> NSAttributedString {
    let s = NSMutableAttributedString()
    for p in pieces {
        switch p {
        case .number(let n): s.append(NSAttributedString(string: n, attributes: base.merging([superKey: 1]) { $1 }))
        case .text(let t): s.append(NSAttributedString(string: t, attributes: base))
        }
    }
    return s
}

/// Cocoa RTF, no document attributes (with them an EMPTY string gets an extra \deftab line ProPresenter doesn't write).
func rtf(_ s: NSAttributedString) -> String {
    let d = try! s.data(from: NSRange(location: 0, length: s.length), documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf])
    return String(data: d, encoding: .utf8)!
}

// MARK: - Reading and comparing

func read(_ rtf: String) -> NSAttributedString {
    try! NSAttributedString(data: rtf.data(using: .utf8)!, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil)
}

func isSuper(_ s: NSAttributedString, _ i: Int) -> Bool { (s.attribute(superKey, at: i, effectiveRange: nil) as? Int ?? 0) != 0 }

/// The plain structure of a box: runs split only on the superscript flag. Everything else about A is thrown away.
func structure(_ a: NSAttributedString) -> [Piece] {
    var out: [Piece] = []
    a.enumerateAttribute(superKey, in: NSRange(location: 0, length: a.length)) { v, r, _ in
        let t = (a.string as NSString).substring(with: r)
        out.append((v as? Int ?? 0) != 0 ? .number(t) : .text(t))
    }
    return out
}

/// The box style. The size is the element's attributes font.size (the `pt` field of the round-2 oracle_extract.py).
/// The alignment is the one bit read off ProPresenter's own RTF (\qr present or not): the reference files don't carry
/// paragraph_style.alignment in the extract. The app takes alignment from the element's paragraph_style.alignment.
/// Nothing else comes from A: font name, color and the rest of the paragraph style are the recipe's constants.
func style(rtf: String, pt: Double) -> BoxStyle {
    BoxStyle(size: CGFloat(pt), alignment: rtf.contains("\\qr") ? .right : .left)
}

/// Attribute differences between two attributed strings, run by run ("" when equal).
func attributeDiff(_ a: NSAttributedString, _ c: NSAttributedString) -> String {
    if a.string != c.string { return "string differs" }
    var diffs = Set<String>()
    var i = 0
    while i < a.length {
        var ra = NSRange(), rc = NSRange()
        let x = a.attributes(at: i, effectiveRange: &ra), y = c.attributes(at: i, effectiveRange: &rc)
        for k in Set(x.keys).union(y.keys) where !((x[k] as? NSObject)?.isEqual(y[k]) ?? (y[k] == nil)) {
            diffs.insert(k.rawValue)
        }
        if ra != rc { diffs.insert("run boundaries") }
        i = min(NSMaxRange(ra), NSMaxRange(rc))
    }
    return diffs.sorted().joined(separator: ",")
}

/// Which header/body lines differ between ProPresenter's bytes and ours ("" when identical).
func byteDiff(_ pp: String, _ ours: String) -> String {
    if pp == ours { return "" }
    let a = pp.components(separatedBy: "\n"), b = ours.components(separatedBy: "\n")
    var parts: [String] = []
    for i in 0..<max(a.count, b.count) where (i < a.count ? a[i] : nil) != (i < b.count ? b[i] : nil) {
        let line = i < a.count ? a[i] : b[i]
        parts.append(line.hasPrefix("\\f0") || line.hasPrefix("\\cf") || i > 6 ? "body line \(i + 1)" : "header line \(i + 1): \(line.prefix(40)) vs \((i < b.count ? b[i] : "").prefix(40))")
    }
    return parts.joined(separator: "; ")
}

// MARK: - Measuring: the S2 model, copied from spikes/fit/oracle_compare.swift (not a new model)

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

/// Superscript models of S2: as-is (kept), full-size (removed), small at a scale (removed, number at scale x size).
func model(_ src: NSAttributedString, scale: CGFloat?) -> NSAttributedString {
    let s = NSMutableAttributedString(attributedString: src)
    let all = NSRange(location: 0, length: s.length)
    if let scale, scale == 0 { return s }   // 0 = as-is
    if let scale {
        s.enumerateAttribute(superKey, in: all) { v, r, _ in
            guard let n = v as? Int, n != 0, let f = s.attribute(.font, at: r.location, effectiveRange: nil) as? NSFont else { return }
            s.addAttribute(.font, value: NSFont(descriptor: f.fontDescriptor, size: f.pointSize * scale)!, range: r)
        }
    }
    s.removeAttribute(superKey, range: all); s.removeAttribute(.baselineOffset, range: all)
    return s
}
let models: [(name: String, scale: CGFloat?)] = [("as-is", 0), ("full-size", nil), ("small 0.74", 0.74), ("small 0.58", 0.58)]

// MARK: - Theme (optional): style copied from the theme box's own placeholder RTF

/// Unescape a protoc text-format string (\\ \" \' \n \t and octal \NNN bytes).
func unescape(_ s: Substring) -> String {
    var bytes: [UInt8] = [], it = Array(s.utf8), i = 0
    while i < it.count {
        if it[i] == UInt8(ascii: "\\"), i + 1 < it.count {
            let c = it[i + 1]
            if (48...55).contains(c) { bytes.append(UInt8(String(decoding: it[(i + 1)...(i + 3)], as: UTF8.self), radix: 8)!); i += 4; continue }
            bytes.append(c == UInt8(ascii: "n") ? 10 : c == UInt8(ascii: "t") ? 9 : c); i += 2; continue
        }
        bytes.append(it[i]); i += 1
    }
    return String(decoding: bytes, as: UTF8.self)
}

/// rtf_data of every named element of the Bible theme slides, keyed by box name ("" when no --theme).
func themeBoxes(_ path: String) -> [String: String] {
    var out: [String: String] = [:], pending: [(String, String)] = [], name: String?
    for line in try! String(contentsOfFile: path, encoding: .utf8).split(separator: "\n") {
        if line.hasPrefix("        name: \"") { name = String(line.dropFirst(15).dropLast()) }
        if line.hasPrefix("          rtf_data: \""), let n = name { pending.append((n, unescape(line.dropFirst(21).dropLast()))) }
        if line.hasPrefix("  name: \"") {   // a theme slide's name comes after its elements
            if ["\"BibleVerses Regular\"", "\"BibleVerses Double Lang\""].contains(String(line.dropFirst(8))) {
                for (n, r) in pending { out[n] = r }
            }
            pending = []
        }
    }
    return out
}

// MARK: - Run

var args = Array(CommandLine.arguments.dropFirst())
var outDir: String?, themePath: String?
if let i = args.firstIndex(of: "--out") { outDir = args[i + 1]; args.removeSubrange(i...i + 1) }
if let i = args.firstIndex(of: "--theme") { themePath = args[i + 1]; args.removeSubrange(i...i + 1) }
let theme = themePath.map(themeBoxes) ?? [:]
if let outDir { try! FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true) }

/// Groups we generated ourselves in the first reference file (not ProPresenter's own RTF; S1 covers them).
let ours: Set<String> = ["Иоанна 3:16-17", "Псалом 22:1-2"]

struct Tally { var boxes = 0, bytes = 0, readBack = 0, inMemory = 0, height = 0, themeBytes = 0, themeChecked = 0 }
var tallies: [String: Tally] = [:], order: [String] = []
var seen = Set<String>(), keysInA = Set<String>(), diffKinds: [String: Int] = [:], numberCounts: [String: Int] = [:]
print("file | group | slide | box | kind | lang | pt | bytes | read-back | A vs C height (lines) per model")
for path in args {
    let file = URL(fileURLWithPath: path).lastPathComponent
    for e in try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: path))) as! [[String: Any]] {
        let group = e["group"] as! String, name = e["name"] as! String, pp = e["rtf"] as! String
        let key = "\(group)|\(e["cue"]!)|\(name)|\(pp)"
        guard !ours.contains(group), seen.insert(key).inserted else { continue }
        let a = read(pp)
        a.enumerateAttributes(in: NSRange(location: 0, length: a.length)) { at, _, _ in keysInA.formUnion(at.keys.map(\.rawValue)) }
        let kind = a.length == 0 ? "empty" : name.lowercased().contains("reference") ? "reference" : "verse"
        let lang = a.length == 0 ? "-" : a.string.unicodeScalars.contains { (0x400...0x4FF).contains($0.value) } ? "RU" : "EN"
        let pt = e["pt"] as! Double
        let st = style(rtf: pp, pt: pt)
        let pieces = structure(a)
        let b = build(pieces, st.attributes)
        if kind == "verse" {   // coverage: how many verse numbers per box, and their widest number
            let nums = pieces.compactMap { if case .number(let n) = $0 { return n } else { return nil } }
            numberCounts["\(min(nums.count, 3))\(nums.count >= 3 ? "+" : "") numbers", default: 0] += 1
            numberCounts["widest \(nums.map(\.count).max() ?? 0) digits", default: 0] += 1
        }
        let ourRTF = rtf(b)
        let c = read(ourRTF)
        let bd = byteDiff(pp, ourRTF), ad = attributeDiff(a, c)
        var sameHeight = true, cells: [String] = []
        for m in models {
            let ha = layout(model(a, scale: m.scale), width: CGFloat(e["w"] as! Double))
            let hc = layout(model(c, scale: m.scale), width: CGFloat(e["w"] as! Double))
            if ha.height != hc.height || ha.lines != hc.lines { sameHeight = false }
            cells.append(String(format: "%@ %.1f (%d)%@", m.name, ha.height, ha.lines, ha == hc ? "" : String(format: " vs %.1f (%d)", hc.height, hc.lines)))
        }
        let tkey = "\(Int(pt)) pt | \(lang) | \(kind)"
        if tallies[tkey] == nil { order.append(tkey) }
        var t = tallies[tkey] ?? Tally()
        t.boxes += 1; if bd.isEmpty { t.bytes += 1 }; if ad.isEmpty { t.readBack += 1 }; if attributeDiff(a, b).isEmpty { t.inMemory += 1 }; if sameHeight { t.height += 1 }
        if !bd.isEmpty { diffKinds[bd, default: 0] += 1 }
        if let placeholder = theme[name], a.length > 0 {   // variant: copy the style from the theme box's placeholder RTF
            let base = read(placeholder).attributes(at: 0, effectiveRange: nil)
            t.themeChecked += 1
            if rtf(build(structure(a), base)) == pp { t.themeBytes += 1 }
        }
        tallies[tkey] = t
        if let outDir, !bd.isEmpty {
            let stem = "\(outDir)/\(file)-\(e["gi"]!)-\(e["cue"]!)-\(name)"
            try! pp.write(toFile: stem + ".pp.rtf", atomically: true, encoding: .utf8)
            try! ourRTF.write(toFile: stem + ".ours.rtf", atomically: true, encoding: .utf8)
        }
        print("\(file) | \(group) | \(e["label"]!) | \(name) | \(kind) | \(lang) | \(Int(pt)) | \(bd.isEmpty ? "identical" : bd) | \(ad.isEmpty ? "equal" : ad) | \(cells.joined(separator: "; "))")
    }
}

print("\n(pt | lang | kind) | boxes | byte-identical | read-back-equal (A = C) | in-memory equal (A = B) | same height and lines (all models)" + (theme.isEmpty ? "" : " | theme-style byte-identical"))
var total = Tally()
for k in order {
    let t = tallies[k]!
    total.boxes += t.boxes; total.bytes += t.bytes; total.readBack += t.readBack; total.inMemory += t.inMemory; total.height += t.height
    total.themeBytes += t.themeBytes; total.themeChecked += t.themeChecked
    print("\(k) | \(t.boxes) | \(t.bytes) | \(t.readBack) | \(t.inMemory) | \(t.height)" + (theme.isEmpty ? "" : " | \(t.themeBytes)/\(t.themeChecked)"))
}
print("total | \(total.boxes) | \(total.bytes) | \(total.readBack) | \(total.inMemory) | \(total.height)" + (theme.isEmpty ? "" : " | \(total.themeBytes)/\(total.themeChecked)"))
print("byte differences: " + (diffKinds.isEmpty ? "none" : diffKinds.map { "\($0.key) x\($0.value)" }.joined(separator: "; ")))
print("verse boxes by verse numbers: \(numberCounts.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)" }.joined(separator: ", "))")
print("attribute keys in ProPresenter's RTF (A): \(keysInA.sorted().joined(separator: ", "))")

// MARK: - Side checks

/// The body of a one-box RTF: everything after the run's "\cf2 " (or the whole file when there is none).
func body(_ r: String) -> String { r.range(of: "\\cf2 ").map { String(r[$0.upperBound...].dropLast()) } ?? r }
let verse = BoxStyle(size: 75, alignment: .left)

print("\ncharacter | code point | Cocoa writes")
let chars: [(String, String)] = [("em dash", "—"), ("en dash", "–"), ("guillemet left", "«"), ("guillemet right", "»"),
    ("ellipsis", "…"), ("left double quote", "“"), ("right double quote", "”"), ("left single quote", "‘"),
    ("right single quote", "’"), ("low double quote", "„"), ("numero sign", "№"), ("yo", "ё"), ("Yo", "Ё"),
    ("no-break space", "\u{00A0}"), ("apostrophe", "'"), ("hyphen-minus", "-"), ("double hyphen", "--"),
    ("tab", "\t"), ("paragraph break", "\n"), ("line separator", "\u{2028}"), ("backslash", "\\"), ("braces", "{}"),
    ("e acute", "é"), ("emoji", "😀")]
for (label, ch) in chars {
    let b = body(rtf(build([.text("a" + ch + "b")], verse.attributes)))
    let code = ch.unicodeScalars.map { String(format: "U+%04X", $0.value) }.joined(separator: " ")
    print("\(label) | \(code) | \(b.debugDescription)")
}

print("\nempty string, no document attributes:\n" + rtf(NSAttributedString(string: "")))
let withDoc = try! NSAttributedString(string: "").data(from: NSRange(location: 0, length: 0),
    documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf, .defaultTabInterval: 84])
print("empty string, documentAttributes defaultTabInterval 84:\n" + String(data: withDoc, encoding: .utf8)!)
print("one space with the box style:\n" + rtf(build([.text(" ")], verse.attributes)))
print("text with a paragraph break and a line separator (body): " + body(rtf(build([.text("one\ntwo\u{2028}three")], verse.attributes))).debugDescription)
let natural = NSMutableParagraphStyle(); natural.setParagraphStyle(verse.attributes[.paragraphStyle] as! NSParagraphStyle); natural.alignment = .natural
var naturalAttrs = verse.attributes; naturalAttrs[.paragraphStyle] = natural
let naturalRTF = rtf(build([.text("x")], naturalAttrs))
print("alignment .natural writes \\ql: \(naturalRTF.contains("\\ql")); same bytes as .left: \(naturalRTF == rtf(build([.text("x")], verse.attributes))); reads back as raw alignment \((read(naturalRTF).attribute(.paragraphStyle, at: 0, effectiveRange: nil) as! NSParagraphStyle).alignment.rawValue) (natural = \(NSTextAlignment.natural.rawValue))")
for (label, alignment) in [("center", NSTextAlignment.center), ("justified", .justified)] {
    var st = verse; st.alignment = alignment
    let r = rtf(build([.text("x")], st.attributes))
    print("alignment .\(label) writes: \(r.components(separatedBy: "\n").first { $0.hasPrefix("\\pard") } ?? "?")")
}
if !theme.isEmpty {
    print("\ntheme placeholder boxes: attributes at index 0")
    for (n, r) in theme.sorted(by: { $0.key < $1.key }) {
        let a = read(r), p = a.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as! NSParagraphStyle
        print("\(n): keys \(a.attributes(at: 0, effectiveRange: nil).keys.map(\.rawValue).sorted()), alignment \(p.alignment.rawValue), tab stops \(p.tabStops.count), tighten \(p.tighteningFactorForTruncation)")
        // The placeholders are text ProPresenter wrote, some with line breaks: rebuild them with the recipe too.
        let breaks = a.string.unicodeScalars.filter { $0 == "\n" }.count, seps = a.string.unicodeScalars.filter { $0 == "\u{2028}" }.count
        let f = a.attribute(.font, at: 0, effectiveRange: nil) as! NSFont
        let st = BoxStyle(size: f.pointSize, alignment: r.contains("\\qr") ? .right : .left)
        print("   line breaks U+000A: \(breaks), U+2028: \(seps); recipe rebuild byte-identical: \(rtf(build([.text(a.string)], st.attributes)) == r)")
    }
}
