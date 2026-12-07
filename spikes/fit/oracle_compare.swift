// Usage: swift spikes/fit/oracle_compare.swift [--scale 0.58] [--dw 0] [--verbose] slides.json...
//   --dw adds that many pt to every container width (a robustness check, not part of the model)
//   (each slides.json from oracle_extract.py, or boxes.json; identical sequences in later files are skipped)
// ProPresenter is the oracle. Two kinds of split point, both "slide n fits, slide n + the next word overflows":
//   mid    slide n+1 starts mid-verse (no superscript at index 0): the rule of round 1.
//   verse  `Break on New Verse` off (n and n+1 carry the same passage label) and n+1 starts with a verse number:
//          the next word is the verse number plus its first word. Reported apart from `mid`.
// Also checks that every ProPresenter slide fits, scans the superscript scale 0.30...1.00 over all points, and prints
// line metrics per font size. Prints no verse text: only references, verse numbers, word indexes and numbers.
import AppKit

var args = Array(CommandLine.arguments.dropFirst())
var scale: CGFloat = 0.58, verbose = false, dw: CGFloat = 0
if let i = args.firstIndex(of: "--dw") { dw = CGFloat(Double(args[i + 1])!); args.removeSubrange(i...i + 1) }
if let i = args.firstIndex(of: "--scale") { scale = CGFloat(Double(args[i + 1])!); args.removeSubrange(i...i + 1) }
if let i = args.firstIndex(of: "--verbose") { verbose = true; args.remove(at: i) }
let superKey = NSAttributedString.Key(rawValue: "NSSuperScript")

// MARK: measuring

func read(_ rtf: String) -> NSAttributedString {
    try! NSAttributedString(data: rtf.data(using: .utf8)!, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil)
}

func layout(_ s: NSAttributedString, width: CGFloat) -> (height: CGFloat, lines: Int) {
    let storage = NSTextStorage(attributedString: s)
    let lm = NSLayoutManager(); storage.addLayoutManager(lm)
    let tc = NSTextContainer(size: NSSize(width: width + dw, height: .greatestFiniteMagnitude))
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

func apply(_ m: Model, _ src: NSAttributedString, scale: CGFloat) -> NSAttributedString {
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

func isSuper(_ s: NSAttributedString, _ i: Int) -> Bool { (s.attribute(superKey, at: i, effectiveRange: nil) as? Int ?? 0) != 0 }

/// The first word of `next` (with a leading verse number, if any) as an attributed string.
func firstWord(_ next: NSAttributedString) -> NSAttributedString {
    let ns = next.string as NSString
    var i = 0
    while i < ns.length, isSuper(next, i) { i += 1 }
    while i < ns.length, !CharacterSet.whitespacesAndNewlines.contains(Unicode.Scalar(ns.character(at: i))!) { i += 1 }
    return next.attributedSubstring(from: NSRange(location: 0, length: i))
}

/// Slide n plus one space plus the next word, the way ProPresenter would have set them had the word stayed.
func plus(_ s: NSAttributedString, _ word: NSAttributedString) -> NSAttributedString {
    let m = NSMutableAttributedString(attributedString: s)
    let trimmed = m.string.reversed().prefix { $0 == " " || $0 == "\n" }.count
    m.deleteCharacters(in: NSRange(location: m.length - trimmed, length: trimmed))
    var attrs = s.attributes(at: max(s.length - 1, 0), effectiveRange: nil); attrs[superKey] = nil
    m.append(NSAttributedString(string: " ", attributes: attrs))
    m.append(word)
    return m
}

/// Verse numbers on a slide, and the plain words (verse-number runs removed) in order, each tagged with its verse.
func verses(_ s: NSAttributedString, carry: Int?) -> (numbers: [Int], words: [Int?]) {
    var numbers: [Int] = [], words: [Int?] = [], cur = carry, word = false
    let ns = s.string as NSString
    var i = 0
    while i < ns.length {
        if isSuper(s, i) {
            var r = NSRange(); _ = s.attribute(superKey, at: i, longestEffectiveRange: &r, in: NSRange(location: i, length: ns.length - i))
            if let n = Int(ns.substring(with: r).trimmingCharacters(in: .whitespaces)) { numbers.append(n); cur = n }
            i = NSMaxRange(r); word = false; continue
        }
        let space = CharacterSet.whitespacesAndNewlines.contains(Unicode.Scalar(ns.character(at: i))!)
        if !space && !word { words.append(cur) }
        word = !space; i += 1
    }
    return (numbers, words)
}

func font(_ s: NSAttributedString) -> NSFont? { s.length > 0 ? s.attribute(.font, at: s.length - 1, effectiveRange: nil) as? NSFont : nil }

/// TextKit's height of one line in `f`, measured the way the boxes are measured.
func lineHeight(_ f: NSFont, _ sample: String) -> CGFloat { layout(NSAttributedString(string: sample, attributes: [.font: f]), width: 10_000).height }

// MARK: data

/// `w` and `h` are the text area: the box size minus its margins (boxes.json has no margins: 0).
struct Box { let file, group, label, name: String; let w, h: CGFloat; let text: NSAttributedString }
func margin(_ e: [String: Any], _ side: String) -> CGFloat { CGFloat((e["margins"] as? [String: Double])?[side] ?? 0) }
struct Sequence { let file, group, name: String; let boxes: [Box]; var lang = "", pt: CGFloat = 0 }

var sequences: [Sequence] = []
var seen: [String: String] = [:]
for path in args {
    let file = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent.replacingOccurrences(of: ".slides", with: "")
    let entries = try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: path))) as! [[String: Any]]
    var order: [String] = [], byKey: [String: [[String: Any]]] = [:]
    for e in entries where (e["name"] as! String).lowercased().contains("verse") {
        let key = "\(e["gi"] as? Int ?? -1)|\(e["group"] as! String)|\(e["name"] as! String)"
        if byKey[key] == nil { order.append(key) }
        byKey[key, default: []].append(e)
    }
    for key in order {
        let items = byKey[key]!
        let content = items.map { "\($0["name"]!)\($0["rtf"]!)" }.joined()
        if let first = seen[content] { print("skip \(file): \(items[0]["group"]!) | \(items[0]["name"]!) (same as \(first))"); continue }
        seen[content] = file
        let boxes = items.map { Box(file: file, group: $0["group"] as! String, label: $0["label"] as? String ?? "", name: $0["name"] as! String,
                                    w: CGFloat($0["w"] as! Double) - margin($0, "left") - margin($0, "right"),
                                    h: CGFloat($0["h"] as! Double) - margin($0, "top") - margin($0, "bottom"), text: read($0["rtf"] as! String)) }
        var seq = Sequence(file: file, group: boxes[0].group, name: boxes[0].name, boxes: boxes)
        let all = boxes.map(\.text.string).joined()
        seq.lang = all.unicodeScalars.contains { (0x400...0x4FF).contains($0.value) } ? "RU" : "EN"
        seq.pt = boxes.compactMap { font($0.text)?.pointSize }.max() ?? 0
        sequences.append(seq)
    }
}

// MARK: split points

struct Point {
    let seq: Sequence; let index: Int; let kind: String
    let numbers: [Int]; let nextVerse: Int?; let nextWordIndex: Int
    let n, nPlus: NSAttributedString; let w, h: CGFloat
}

var points: [Point] = []
for seq in sequences {
    var carry: Int? = nil, wordsInVerse = 0
    for (i, b) in seq.boxes.enumerated() {
        let v = verses(b.text, carry: carry)
        // words of the verse open at the end of slide n, counted from that verse's start (across slides)
        let last = v.words.last ?? carry
        let tail = v.words.reversed().prefix { $0 == last }.count
        wordsInVerse = (v.numbers.isEmpty && last == carry) ? wordsInVerse + tail : tail
        carry = last
        guard i + 1 < seq.boxes.count else { continue }
        let next = seq.boxes[i + 1].text
        guard next.length > 0 else { continue }
        let kind: String
        if !isSuper(next, 0) { kind = "mid" }
        else if seq.boxes[i + 1].label == b.label { kind = "verse" }
        else { continue }
        let nextVerse = kind == "mid" ? carry : verses(next, carry: nil).numbers.first
        points.append(Point(seq: seq, index: i, kind: kind, numbers: v.numbers, nextVerse: nextVerse,
                            nextWordIndex: kind == "mid" ? wordsInVerse + 1 : 1,
                            n: b.text, nPlus: plus(b.text, firstWord(next)), w: b.w, h: b.h))
        if kind == "verse" { wordsInVerse = 0 }
    }
}

// MARK: line metrics

var lineH: [CGFloat: CGFloat] = [:]
print("\n== line metrics (TextKit, HelveticaNeue)")
print("pt | line h (Latin / Cyrillic) | box | w | h | lines that fit | slack below | slack above")
var metricRows = Set<String>()
for seq in sequences {
    guard let f = font(seq.boxes[0].text) ?? font(seq.boxes[1].text) else { continue }
    let plainFont = NSFont(descriptor: f.fontDescriptor, size: seq.pt)!
    let lat = lineHeight(plainFont, "Xg"), cyr = lineHeight(plainFont, "Жу")
    lineH[seq.pt] = lat
    let b = seq.boxes[0], fit = Int((b.h / lat).rounded(.down))
    let row = String(format: "%.0f | %.1f / %.1f | %@ | %.1f | %.1f | %d (%.1f) | %.1f | %.1f", seq.pt, lat, cyr, seq.name, b.w, b.h, fit,
                     CGFloat(fit) * lat, b.h - CGFloat(fit) * lat, CGFloat(fit + 1) * lat - b.h)
    if metricRows.insert(row).inserted { print(row) }
}

/// Why a model got a check wrong: `wrap` if its line count is on the wrong side of the lines that fit, else `height`.
func cause(lines: Int, pt: CGFloat, h: CGFloat, shouldFit: Bool) -> String {
    let fit = Int((h / lineH[pt]!).rounded(.down))
    return (shouldFit ? lines > fit : lines <= fit) ? "wrap" : "height"
}

// MARK: report

func rangeText(_ ns: [Int]) -> String { ns.isEmpty ? "-" : ns.map(String.init).joined(separator: ",") }

print("\n== split points (scale \(scale)). heights in pt, lines in brackets")
print("# | file | group | box | pt | lang | kind | slide n | verses on n | next word (verse:word#) | box h | "
      + Model.allCases.map { "\($0.rawValue): n / n+word" }.joined(separator: " | "))
struct Tally { var points = 0, slides = 0; var fail: [Model: Int] = [:], over: [Model: Int] = [:], causes: [Model: [String]] = [:] }
var tally: [String: Tally] = [:]
func tkey(_ s: Sequence) -> String { s.pt == 0 ? "\(s.file) | empty boxes" : "\(s.file) | \(Int(s.pt)) pt | \(s.lang)" }
for (k, p) in points.enumerated() {
    var cells: [String] = []
    for m in Model.allCases {
        let a = layout(apply(m, p.n, scale: scale), width: p.w), b = layout(apply(m, p.nPlus, scale: scale), width: p.w)
        var verdict = "ok"
        if a.height > p.h { verdict = "MISMATCH n " + cause(lines: a.lines, pt: p.seq.pt, h: p.h, shouldFit: true) }
        else if b.height <= p.h { verdict = "MISMATCH n+word " + cause(lines: b.lines, pt: p.seq.pt, h: p.h, shouldFit: false) }
        if verdict != "ok", p.kind == "mid" {
            tally[tkey(p.seq), default: Tally()].fail[m, default: 0] += 1
            tally[tkey(p.seq), default: Tally()].causes[m, default: []].append("#\(k + 1) \(verdict.split(separator: " ").last!)")
        }
        cells.append(String(format: "%.1f (%d) / %.1f (%d) %@", a.height, a.lines, b.height, b.lines, verdict))
    }
    if p.kind == "mid" { tally[tkey(p.seq), default: Tally()].points += 1 }
    print("\(k + 1) | \(p.seq.file) | \(p.seq.group) | \(p.seq.name) | \(Int(p.seq.pt)) | \(p.seq.lang) | \(p.kind) | \(p.index + 1) | \(rangeText(p.numbers)) | "
          + "\(p.nextVerse.map(String.init) ?? "?"):\(p.nextWordIndex) | " + String(format: "%.1f", p.h) + " | " + cells.joined(separator: " | "))
}

print("\n== every ProPresenter slide: overflow calls (scale \(scale))")
for seq in sequences {
    for (i, b) in seq.boxes.enumerated() {
        tally[tkey(seq), default: Tally()].slides += 1
        for m in Model.allCases {
            let r = layout(apply(m, b.text, scale: scale), width: b.w)
            guard r.height > b.h else { continue }
            tally[tkey(seq), default: Tally()].over[m, default: 0] += 1
            if verbose || m == .small {
                print(String(format: "OVERFLOW %@: %@ | %@ | %@ | slide %d (%@) | %.1f (%d lines) > %.1f", m.rawValue, seq.file, seq.group, seq.name, i + 1, b.label, r.height, r.lines, b.h))
            }
        }
    }
}

print("\n== per (file, pt, language): mid-verse split points; mismatches; slides called overflowing")
for (key, t) in tally.sorted(by: { $0.key < $1.key }) {
    print("\(key): points \(t.points), slides \(t.slides); " + Model.allCases.map {
        "\($0.rawValue) \(t.fail[$0] ?? 0) mismatch\((t.causes[$0] ?? []).isEmpty ? "" : " [" + t.causes[$0]!.joined(separator: ", ") + "]"), \(t.over[$0] ?? 0) overflow"
    }.joined(separator: "; "))
}

/// Mismatches of the `small` model at scale `s`, for one kind of point.
func mismatches(_ s: CGFloat, kind: String) -> [Int] {
    points.enumerated().compactMap { k, p in
        guard p.kind == kind else { return nil }
        let a = layout(apply(.small, p.n, scale: s), width: p.w).height, b = layout(apply(.small, p.nPlus, scale: s), width: p.w).height
        return a <= p.h && b > p.h ? nil : k + 1
    }
}

print("\n== superscript scale scan (small model), pooled over all points")
let mids = points.filter { $0.kind == "mid" }.count, verseKind = points.count - mids
print("scale | mid mismatches (of \(mids)) | verse-boundary mismatches (of \(verseKind))")
for step in 0...35 {
    let s = 0.30 + CGFloat(step) * 0.02
    let a = mismatches(s, kind: "mid"), b = mismatches(s, kind: "verse")
    print(String(format: "%.2f | %d %@ | %d %@", s, a.count, a.isEmpty ? "" : "#" + rangeText(a), b.count, b.isEmpty ? "" : "#" + rangeText(b)))
}

print("\n== per point: scales that match (small model, step 0.01), and digits of verse numbers on slide n")
for (k, p) in points.enumerated() {
    let ok = (30...100).map { CGFloat($0) / 100 }.filter { s in
        layout(apply(.small, p.n, scale: s), width: p.w).height <= p.h && layout(apply(.small, p.nPlus, scale: s), width: p.w).height > p.h
    }
    // runs of consecutive matching scales
    var runs: [(CGFloat, CGFloat)] = []
    for s in ok { if let l = runs.last, abs(s - l.1 - 0.01) < 0.001 { runs[runs.count - 1].1 = s } else { runs.append((s, s)) } }
    let digits = p.numbers.map { String($0).count }.reduce(0, +)
    print("#\(k + 1) \(p.seq.lang) \(p.kind) digits \(digits): " + (runs.isEmpty ? "none" : runs.map { String(format: "%.2f-%.2f", $0.0, $0.1) }.joined(separator: ", ")))
}
