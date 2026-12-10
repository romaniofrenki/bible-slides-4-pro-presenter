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
    /// An online service's text: only whitespace is collapsed; no dash, quote or letter changes (SRC-8).
    @Test func onlineCollapsesWhitespaceOnly() throws {
        let online = TextCleaner.online
        #expect(try online.clean("  слово\n\tслово  ", at: somewhere) == "слово слово")
        #expect(try online.clean("a\u{A0} b", at: somewhere) == "a b")
        #expect(try online.clean("свет - день,- и ^^x^^ `y' --", at: somewhere) == "свет - день,- и ^^x^^ `y' --")
        #expect(try online.clean(untouchable, at: somewhere) == untouchable)
        #expect(online.fixes.isEmpty)
    }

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

    /// The KJV's paragraph mark, at a verse's start and in its middle: gone with the space after
    /// it, leaving no leading or double space (review focus 5).
    @Test func removeParagraphMark() throws {
        let rule: [TextCleaner.Rule] = [.removeParagraphMark]
        #expect(try clean("¶ And God said, Let there be light", rule) == "And God said, Let there be light")
        #expect(try clean("unto them, ¶ Ye are the salt", rule) == "unto them, Ye are the salt")
        #expect(try clean("unto them, ¶Ye are", rule) == "unto them, Ye are")
        #expect(try clean("no mark here, “quoted”", rule) == "no mark here, “quoted”")
    }

    @Test func noRulesChangeNothing() throws {
        #expect(try clean(" свет - день ", []) == " свет - день ")
    }

    @Test func synodalRulesTogether() throws {
        let raw = "  Он сказал,-  “иди”  -  и что-нибудь  возьми, -  "
        let cleaned = try TextCleaner.ebibleSynodal.clean(raw, at: somewhere)
        #expect(cleaned == "Он сказал, — “иди” — и что-нибудь возьми, —")
    }

    @Test func ebibleKJVRemovesOnlyTheParagraphMarkAndSpaces() throws {
        let kjv = TextCleaner.ebibleKJV
        #expect(kjv.rules == [.removeParagraphMark, .collapseWhitespace])
        #expect(kjv.fixes == [])
        // A made-up sample in the form the reader gives: the paragraph mark, a double space like the
        // source's after an opening `\wj` or `\add`, and line-end spaces. A hyphen and a dash stay.
        #expect(try kjv.clean(" ¶ Ye are the salt  of the earth: Ru-hamah - sin—;  ", at: somewhere)
            == "Ye are the salt of the earth: Ru-hamah - sin—;")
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

    @Test func ebibleSynodalHasItsFixes() throws {
        let synodal = TextCleaner.ebibleSynodal
        #expect(synodal.rules == [
            .spacedHyphenIsDash, .hyphenAfterPunctuationIsDash, .verseFinalHyphenIsDash, .collapseWhitespace,
        ])
        // Every fix is at its own verse, in canon order.
        #expect(synodal.fixes.map(\.at) == synodal.fixes.map(\.at).sorted())
        #expect(Set(synodal.fixes.map(\.at)).count == synodal.fixes.count)
        // The five slips other than Latin look-alikes.
        #expect(synodal.fixes.filter { !$0.from.allSatisfy(\.isASCII) || !$0.from.allSatisfy(\.isLetter) } == [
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

    /// A Latin letter typed for the Cyrillic one that looks the same (`лицoм` with a Latin o), and
    /// once a Latin `E` for `Э`. Latin letters are written as escapes so nobody "corrects" them by eye.
    @Test func ebibleSynodalFixesTheLatinLookAlikes() throws {
        let synodal = TextCleaner.ebibleSynodal
        let lookAlikes = synodal.fixes.filter { $0.from.allSatisfy { $0.isASCII && $0.isLetter } }
        #expect(lookAlikes.map(\.at) == [
            at("JDG", 6, 22), at("JDG", 11, 11), at("JDG", 13, 20), at("PRO", 17, 24),
            at("LAM", 2, 19), at("LAM", 3, 35), at("EZK", 1, 12), at("EZK", 2, 4), at("EZK", 3, 9),
            at("ZEP", 1, 7), at("MAL", 3, 14), at("MAL", 3, 16),
            at("ACT", 7, 33), at("ACT", 8, 2),
            at("1CO", 4, 21), at("1CO", 6, 19), at("1CO", 11, 29), at("2CO", 3, 10), at("2CO", 9, 9),
            at("COL", 2, 16), at("COL", 2, 17), at("COL", 3, 13),
            at("1JN", 2, 16), at("1JN", 2, 18), at("1JN", 3, 19),
        ])
        for fix in lookAlikes {
            #expect(fix.from.count == 1, "\(fix.at)")
            #expect(fix.to.count == 1 && fix.to.unicodeScalars.allSatisfy { (0x410...0x44F).contains($0.value) }, "\(fix.at)")
        }
        // A few on words of their verses in eBible's file.
        #expect(try synodal.clean("пред лиц\u{6F}м Господа", at: at("LAM", 2, 19)) == "пред лицом Господа")
        #expect(try synodal.clean("Чего вы хотите? \u{63} жезлом", at: at("1CO", 4, 21)) == "Чего вы хотите? с жезлом")
        #expect(try synodal.clean("пьет \u{42} осуждение", at: at("1CO", 11, 29)) == "пьет В осуждение")
        #expect(try synodal.clean("\u{45}то есть тень будущего,", at: at("COL", 2, 17)) == "Это есть тень будущего,")
        #expect(try synodal.clean("\u{43}тефана же погребли", at: at("ACT", 8, 2)) == "Стефана же погребли")
        #expect(try synodal.clean("Святаго Духа, \u{6B}оторого", at: at("1CO", 6, 19)) == "Святаго Духа, которого")
        #expect(try synodal.clean("преимуществ\u{65}нной славы", at: at("2CO", 3, 10)) == "преимущественной славы")
    }
}
