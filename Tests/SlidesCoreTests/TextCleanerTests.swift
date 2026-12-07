import Testing
@testable import SlidesCore

private func at(_ code: String, _ chapter: Int, _ verse: Int) -> VerseLocation {
    VerseLocation(book: Book(code: code)!, chapter: chapter, verse: verse)
}

private let somewhere = at("GEN", 1, 1)

private func clean(_ text: String, _ rules: [TextCleaner.Rule]) throws -> String {
    try TextCleaner(rules: rules, fixes: []).clean(text, at: somewhere)
}

/// Words hyphenated as spelled, and curly quotes: no rule may touch them (review focus 4).
private let untouchable = "что-нибудь у Ецион-Гавера “Кто там?”"

struct TextCleanerTests {
    @Test func spacedHyphenIsDash() throws {
        let rule: [TextCleaner.Rule] = [.spacedHyphenIsDash]
        #expect(try clean("свет - это день", rule) == "свет — это день")
        #expect(try clean("свет, - это день", rule) == "свет, — это день")
        #expect(try clean("а - б - в", rule) == "а — б — в")
        #expect(try clean(untouchable, rule) == untouchable)
        // Not spaced on both sides: not this rule's case.
        #expect(try clean("слово -", rule) == "слово -")
        #expect(try clean("своими- Афарсахеями", rule) == "своими- Афарсахеями")
    }

    /// The research note's form: a hyphen right after a punctuation mark and before a space
    /// (or the end) is a dash; the mark stays. `,-` is the common case; `?-`, `!-`, `”-` occur once each.
    @Test func hyphenAfterPunctuationIsDash() throws {
        let rule: [TextCleaner.Rule] = [.hyphenAfterPunctuationIsDash]
        #expect(try clean("сказал,- и ушел", rule) == "сказал, — и ушел")
        #expect(try clean("сказал;- и ушел", rule) == "сказал; — и ушел")
        #expect(try clean("кто?- и ушел", rule) == "кто? — и ушел")
        #expect(try clean("иди!- и ушел", rule) == "иди! — и ушел")
        #expect(try clean("“иди”- и ушел", rule) == "“иди” — и ушел")
        #expect(try clean("сказал,-", rule) == "сказал, —")
        #expect(try clean(untouchable, rule) == untouchable)
        // A hyphen after a letter, or one that a letter follows, is not this rule's case.
        #expect(try clean("своими- Афарсахеями", rule) == "своими- Афарсахеями")
        #expect(try clean("сказал,-и", rule) == "сказал,-и")
    }

    @Test func verseFinalHyphenIsDash() throws {
        let rule: [TextCleaner.Rule] = [.verseFinalHyphenIsDash]
        #expect(try clean("и сказал он, -", rule) == "и сказал он, —")
        #expect(try clean("и сказал он -", rule) == "и сказал он —")
        #expect(try clean("и сказал он -  ", rule) == "и сказал он —")
        #expect(try clean(untouchable, rule) == untouchable)
        // Only at the end of the verse.
        #expect(try clean("свет - это день", rule) == "свет - это день")
        #expect(try clean("что-", rule) == "что-")
    }

    @Test func collapseWhitespace() throws {
        let rule: [TextCleaner.Rule] = [.collapseWhitespace]
        #expect(try clean("  свет  и\tтьма \n день  ", rule) == "свет и тьма день")
        #expect(try clean(untouchable, rule) == untouchable)
    }

    @Test func noRulesChangeNothing() throws {
        #expect(try clean(" свет - день ", []) == " свет - день ")
    }

    @Test func synodalRulesTogether() throws {
        let raw = "  Он сказал,-  “иди”  -  и что-нибудь  возьми, -  "
        let cleaned = try TextCleaner.ebibleSynodal.clean(raw, at: somewhere)
        #expect(cleaned == "Он сказал, — “иди” — и что-нибудь возьми, —")
    }

    @Test func fixAppliesOnlyAtItsVerse() throws {
        let fix = TextCleaner.Fix(at: at("PRO", 10, 31), from: "ë", to: "ё")
        let cleaner = TextCleaner(rules: [], fixes: [fix])
        #expect(try cleaner.clean("отсечëтся", at: at("PRO", 10, 31)) == "отсечётся")
        #expect(try cleaner.clean("отсечëтся", at: at("PRO", 10, 30)) == "отсечëтся")
        #expect(try cleaner.clean("отсечëтся", at: at("PRO", 11, 31)) == "отсечëтся")
    }

    /// A fix whose text is missing from its verse, or is there more than once, is an error:
    /// the file changed, and the fix must be looked at again.
    @Test func fixThatDoesNotMatchExactlyOnceThrows() {
        let fix = TextCleaner.Fix(at: at("PRO", 10, 31), from: "ë", to: "ё")
        let cleaner = TextCleaner(rules: [], fixes: [fix])
        #expect(throws: TextCleaner.FixError(fix: fix, occurrences: 0)) {
            try cleaner.clean("отсечётся", at: at("PRO", 10, 31))
        }
        #expect(throws: TextCleaner.FixError(fix: fix, occurrences: 2)) {
            try cleaner.clean("ëë", at: at("PRO", 10, 31))
        }
    }

    /// Fixes see the text the rules produced, so a spaced hyphen elsewhere in the verse is a dash
    /// by then and doesn't count as a second match of `- `.
    @Test func fixesApplyAfterTheRules() throws {
        let fix = TextCleaner.Fix(at: somewhere, from: "- ", to: " — ")
        let cleaner = TextCleaner(rules: [.spacedHyphenIsDash], fixes: [fix])
        #expect(try cleaner.clean("свет - день своими- Афарсахеями", at: somewhere)
            == "свет — день своими — Афарсахеями")
    }

    @Test func ebibleSynodalHasTheFiveFixes() throws {
        let synodal = TextCleaner.ebibleSynodal
        #expect(synodal.rules == [
            .spacedHyphenIsDash, .hyphenAfterPunctuationIsDash, .verseFinalHyphenIsDash, .collapseWhitespace,
        ])
        #expect(synodal.fixes == [
            .init(at: at("NUM", 7, 2), from: "- ", to: ""),
            .init(at: at("JOS", 5, 6), from: "ë", to: "ё"),
            .init(at: at("EZR", 5, 6), from: "- ", to: " — "),
            .init(at: at("PRO", 10, 31), from: "ë", to: "ё"),
            .init(at: at("1TH", 4, 6), from: "- ", to: " — "),
        ])
        // Each on a few words of its verse in eBible's file.
        #expect(try synodal.clean("главы се- мейств их,", at: at("NUM", 7, 2)) == "главы семейств их,")
        #expect(try synodal.clean("доколе не перемëр весь", at: at("JOS", 5, 6)) == "доколе не перемёр весь")
        #expect(try synodal.clean("с товарищами своими- Афарсахеями,", at: at("EZR", 5, 6))
            == "с товарищами своими — Афарсахеями,")
        #expect(try synodal.clean("а язык зловредный отсечëтся.", at: at("PRO", 10, 31))
            == "а язык зловредный отсечётся.")
        #expect(try synodal.clean("что Господь- мститель за все это,", at: at("1TH", 4, 6))
            == "что Господь — мститель за все это,")
    }
}
