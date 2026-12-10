import Foundation

/// Converts the file-format artifacts of one source's verse text, and nothing else (SRC-8):
/// a set of rules for the whole text, then a short list of fixes for slips at single places.
/// A cleaner belongs to one source: a rule that is right for one file (a spaced hyphen is a
/// dash) would edit another text.
public struct TextCleaner: Sendable {
    /// A slip of the file at one verse, where the printed word is not in doubt. It is matched in
    /// the text the rules produced, and must occur there exactly once.
    public struct Fix: Equatable, Sendable {
        public var at: VerseLocation
        public var from: String
        public var to: String

        public init(at: VerseLocation, from: String, to: String) {
            self.at = at
            self.from = from
            self.to = to
        }
    }

    /// A fix whose `from` doesn't occur exactly once in its verse: the source changed, and the
    /// fix must be looked at again.
    public struct FixError: Error, Equatable {
        public var fix: Fix
        public var occurrences: Int
    }

    /// Applied in the order given. A hyphen with a letter on both sides (`что-нибудь`) and the
    /// quotation marks are never touched.
    public enum Rule: Sendable, CaseIterable {
        /// `свет - день` → `свет — день`: a hyphen with spaces around it, between two non-spaces.
        case spacedHyphenIsDash
        /// `сказал,- и` → `сказал, — и`: a hyphen right after `, ; : . ! ? ”` and before a space
        /// or the end. The mark stays.
        case hyphenAfterPunctuationIsDash
        /// `сказал, -` → `сказал, —` at the very end of the verse.
        case verseFinalHyphenIsDash
        /// Every run of whitespace becomes one space; none at the ends.
        case collapseWhitespace
        /// `¶ And God said` → `And God said`: the paragraph mark of the 1769 KJV, with the spaces
        /// after it. It is the printed page's layout, like its line breaks (a decision that
        /// stretches SRC-8: docs/designs/references-and-verses.md).
        case removeParagraphMark
        /// `^^Псалом.^^ Слово` → `Псалом. Слово`: the marks around a Psalm's title in ProPresenter's
        /// RST, left where the reader didn't split the title off (an unpaired mark, a whole-verse title).
        case removeTitleMarks
        /// `слово--слово` → `слово — слово`: ProPresenter's RST types a dash as `--`. Where it joins a
        /// particle to its word it is a hyphen: the whole word right after it is `нибудь`, `либо`,
        /// `то`, `ка` or `таки` with a letter right before it (`кто--то`), or the whole word right
        /// before it is `кое` with a letter right after it (`кое--что`). `--тот` and `--кафедра` are dashes.
        /// The dash is spaced on both sides; `collapseWhitespace` after it evens out the spaces.
        case doubleHyphenIsDash
        /// `` `слово' `` → `“слово”`: ProPresenter's RST types its quotation marks in ASCII.
        case asciiQuotesAreCurly
    }

    public let rules: [Rule]
    public let fixes: [Fix]

    public init(rules: [Rule], fixes: [Fix]) {
        self.rules = rules
        self.fixes = fixes
    }

    public func clean(_ text: String, at location: VerseLocation) throws(FixError) -> String {
        var result = rules.reduce(text) { $1.apply(to: $0) }
        for fix in fixes where fix.at == location {
            let ranges = result.ranges(of: fix.from)
            guard ranges.count == 1, let range = ranges.first else {
                throw FixError(fix: fix, occurrences: ranges.count)
            }
            result.replaceSubrange(range, with: fix.to)
        }
        return result
    }

    /// eBible.org's `russyn` USFM files: the rules and slips of docs/research/2026-12-07-synodal-data.md,
    /// and the 25 Latin look-alike letters found after it (docs/system/translations.md).
    public static let ebibleSynodal = TextCleaner(
        rules: [.spacedHyphenIsDash, .hyphenAfterPunctuationIsDash, .verseFinalHyphenIsDash, .collapseWhitespace],
        fixes: [
            // `се- мейств`: a typesetting line break left inside the word.
            Fix(at: location("NUM", 7, 2), from: "- ", to: ""),
            // `перемëр`: a Latin ë (U+00EB) typed for the Cyrillic ё.
            Fix(at: location("JOS", 5, 6), from: "\u{EB}", to: "\u{451}"),
            // A Latin letter typed for the Cyrillic one that looks the same, here and below.
            // `лицoм` with a Latin o (U+006F → о U+043E).
            Fix(at: location("JDG", 6, 22), from: "\u{6F}", to: "\u{43E}"),
            Fix(at: location("JDG", 11, 11), from: "\u{6F}", to: "\u{43E}"),
            Fix(at: location("JDG", 13, 20), from: "\u{6F}", to: "\u{43E}"),
            // `своими- Афарсахеями`: a dash typed as `word-`.
            Fix(at: location("EZR", 5, 6), from: "- ", to: " — "),
            // `отсечëтся`: a Latin ë typed for ё.
            Fix(at: location("PRO", 10, 31), from: "\u{EB}", to: "\u{451}"),
            // `лицoм` again.
            Fix(at: location("PRO", 17, 24), from: "\u{6F}", to: "\u{43E}"),
            Fix(at: location("LAM", 2, 19), from: "\u{6F}", to: "\u{43E}"),
            Fix(at: location("LAM", 3, 35), from: "\u{6F}", to: "\u{43E}"),
            Fix(at: location("EZK", 1, 12), from: "\u{6F}", to: "\u{43E}"),
            Fix(at: location("EZK", 2, 4), from: "\u{6F}", to: "\u{43E}"),
            Fix(at: location("EZK", 3, 9), from: "\u{6F}", to: "\u{43E}"),
            Fix(at: location("ZEP", 1, 7), from: "\u{6F}", to: "\u{43E}"),
            Fix(at: location("MAL", 3, 14), from: "\u{6F}", to: "\u{43E}"),
            Fix(at: location("MAL", 3, 16), from: "\u{6F}", to: "\u{43E}"),
            // `cтоишь`: a Latin c (U+0063 → с U+0441).
            Fix(at: location("ACT", 7, 33), from: "\u{63}", to: "\u{441}"),
            // `Cтефана`: a Latin C (U+0043 → С U+0421).
            Fix(at: location("ACT", 8, 2), from: "\u{43}", to: "\u{421}"),
            // `c жезлом`: the preposition с as a Latin c.
            Fix(at: location("1CO", 4, 21), from: "\u{63}", to: "\u{441}"),
            // `kоторого`: a Latin k (U+006B → к U+043A).
            Fix(at: location("1CO", 6, 19), from: "\u{6B}", to: "\u{43A}"),
            // `B осуждение`: the preposition В as a Latin B (U+0042 → В U+0412).
            Fix(at: location("1CO", 11, 29), from: "\u{42}", to: "\u{412}"),
            // `преимуществeнной`: a Latin e (U+0065 → е U+0435).
            Fix(at: location("2CO", 3, 10), from: "\u{65}", to: "\u{435}"),
            // `вo век`: a Latin o.
            Fix(at: location("2CO", 9, 9), from: "\u{6F}", to: "\u{43E}"),
            // `cубботу`: a Latin c.
            Fix(at: location("COL", 2, 16), from: "\u{63}", to: "\u{441}"),
            // `Eто`: a Latin E where the printed word is `Это` (U+0045 → Э U+042D).
            Fix(at: location("COL", 2, 17), from: "\u{45}", to: "\u{42D}"),
            // `кo другу`: a Latin o.
            Fix(at: location("COL", 3, 13), from: "\u{6F}", to: "\u{43E}"),
            // `Господь- мститель`: a dash typed as `word-`.
            Fix(at: location("1TH", 4, 6), from: "- ", to: " — "),
            // `всe`, `познаeм`, `узнаeм`: a Latin e.
            Fix(at: location("1JN", 2, 16), from: "\u{65}", to: "\u{435}"),
            Fix(at: location("1JN", 2, 18), from: "\u{65}", to: "\u{435}"),
            Fix(at: location("1JN", 3, 19), from: "\u{65}", to: "\u{435}"),
        ]
    )

    /// eBible.org's `eng-kjv2006` USFM files: the paragraph mark, then the spaces the markup
    /// left (a second space after an opening `\wj`, `\add`, `\+add` or `\nd`; a note between two spaces).
    /// No slips were found.
    public static let ebibleKJV = TextCleaner(rules: [.removeParagraphMark, .collapseWhitespace], fixes: [])

    /// An online service's text, its markup already removed by its provider: whitespace collapsed,
    /// nothing else (SRC-8).
    public static let online = TextCleaner(rules: [.collapseWhitespace], fixes: [])

    private static func location(_ code: String, _ chapter: Int, _ verse: Int) -> VerseLocation {
        VerseLocation(book: Book(code: code)!, chapter: chapter, verse: verse)
    }
}

extension TextCleaner.Rule {
    // Swift's Regex has no lookbehind here, so the character before a hyphen is captured and put back.
    nonisolated(unsafe) private static let spacedHyphen = #/(\S)\s+-\s+(?=\S)/#
    nonisolated(unsafe) private static let hyphenAfterPunctuation = #/([,;:.!?”])-(\s+|\z)/#
    nonisolated(unsafe) private static let verseFinalHyphen = #/\s+-\s*\z/#
    nonisolated(unsafe) private static let whitespace = #/\s+/#
    nonisolated(unsafe) private static let paragraphMark = #/¶\s*/#

    func apply(to text: String) -> String {
        switch self {
        case .spacedHyphenIsDash:
            text.replacing(Self.spacedHyphen) { "\($0.1) — " }
        case .hyphenAfterPunctuationIsDash:
            text.replacing(Self.hyphenAfterPunctuation) { "\($0.1) —" + ($0.2.isEmpty ? "" : " ") }
        case .verseFinalHyphenIsDash:
            text.replacing(Self.verseFinalHyphen, with: " —")
        case .collapseWhitespace:
            text.replacing(Self.whitespace, with: " ").trimmingCharacters(in: .whitespaces)
        case .removeParagraphMark:
            text.replacing(Self.paragraphMark, with: "")
        case .removeTitleMarks:
            text.replacing("^^", with: "")
        case .doubleHyphenIsDash:
            Self.dashesAndParticleHyphens(in: text)
        case .asciiQuotesAreCurly:
            text.replacing("`", with: "“").replacing("'", with: "”")
        }
    }

    private static let particles: Set<String> = ["нибудь", "либо", "то", "ка", "таки"]

    private static func dashesAndParticleHyphens(in text: String) -> String {
        let characters = Array(text)
        var result = ""
        var index = 0
        while index < characters.count {
            guard characters[index] == "-", index + 1 < characters.count, characters[index + 1] == "-" else {
                result.append(characters[index])
                index += 1
                continue
            }
            // The whole words touching the `--` on either side (empty when a non-letter touches it).
            var after = index + 2
            while after < characters.count, characters[after].isLetter { after += 1 }
            var before = index
            while before > 0, characters[before - 1].isLetter { before -= 1 }
            let wordAfter = String(characters[(index + 2)..<after]).lowercased()
            let wordBefore = String(characters[before..<index]).lowercased()
            let joinsParticle = (!wordBefore.isEmpty && particles.contains(wordAfter))
                || (wordBefore == "кое" && !wordAfter.isEmpty)
            result += joinsParticle ? "-" : " — "
            index += 2
        }
        return result
    }
}
