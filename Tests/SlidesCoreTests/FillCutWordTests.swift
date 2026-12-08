import CoreGraphics
@testable import SlidesCore
import TestSupport
import Testing

// Made-up words only, with a few short function words from the per-language lists. The fill
// mode (SPL-8): a part that ends a slide never ends on a word that binds to the next one (a
// preposition, a conjunction, a particle); the cut moves back a word at a time, keeping the
// 3-word floor. Verse boxes hold 2 lines of 10 characters (the fake measurer), 20 in all.

private typealias Part = BoxText.Segment.Part

private let numbering = Numbering(scheme: "rsc", corrections: [])

private func translation(_ id: String, name: String, language: String, _ verses: [String?]) -> TranslationData {
    TranslationData(
        info: TranslationInfo(id: id, name: id, shortName: id, language: language, numbering: numbering),
        books: [.init(code: "PRO", name: name, chapters: Array(repeating: [nil], count: 8) + [[nil] + verses])])
}

/// Proverbs 9:1-n in language 1 (code `language`) and, with `second`, language 2 (code `language2`).
private func passage(_ first: [String?], language: String = "ru", second: [String?]? = nil,
                     language2: String = "en") throws -> Passage {
    let one = translation("one", name: "Пр", language: language, first)
    let sources = [one] + (second.map { [translation("two", name: "Pr", language: language2, $0)] } ?? [])
    return try PassageBuilder.passage(for: .verses(Book(code: "PRO")!, 9, 1, first.count), typedIn: one, from: sources)
}

private func box(_ name: String) -> Box {
    Box(id: name, name: name, frame: CGRect(x: 0, y: 0, width: 100, height: 100),
        style: BoxStyle(fontName: "Fake", fontSize: 10))
}

private let boxes: [Slot: Box] = [
    Slot(role: .verse, language: .first): box("v1"), Slot(role: .reference, language: .first): box("r1"),
    Slot(role: .verse, language: .second): box("v2"), Slot(role: .reference, language: .second): box("r2"),
]

private let measurer = FakeMeasurer(charactersPerLine: 10, linesPerBox: 2, perBoxName: ["r1": (100, 1), "r2": (100, 1)])

private func plan(_ passage: Passage, mode: SplitMode = .fillSlides) throws -> [DeckSlide] {
    let slides = try SlidePlanner.plan(passage, input: SlidePlanInput(mode: mode), boxes: boxes, measurer: measurer)
    #expect(unitsInOrder(slides) == passage.units.map(\.id), "units lost, repeated or out of order")
    #expect(!slides.contains { $0.issues.contains { $0.kind == .overflow } }, "a box overflows")
    return slides
}

/// Each slide's verse box, as text per segment.
private func texts(_ slides: [DeckSlide], box: String = "v1") -> [[String]] {
    slides.map { $0.boxes[box]?.text.segments.map(\.text) ?? [] }
}

struct FillCutWordTests {
    // MARK: - The word lists

    @Test func aListedWordBindsIgnoringCaseAndLeadingPunctuation() {
        #expect(VerseSplitter.binds("во", language: "ru"))
        #expect(VerseSplitter.binds("И", language: "ru"))
        #expect(VerseSplitter.binds("«и", language: "ru"))
        #expect(VerseSplitter.binds("The", language: "en"))
        #expect(VerseSplitter.binds("(of", language: "en"))
    }

    @Test func aWordWithPunctuationAfterItDoesNotBind() {
        #expect(!VerseSplitter.binds("и,", language: "ru"))
        #expect(!VerseSplitter.binds("что?", language: "ru"))
        #expect(!VerseSplitter.binds("of;", language: "en"))
        #expect(!VerseSplitter.binds("и»", language: "ru"))
    }

    @Test func aWordNotInTheListOrALanguageWithoutAListDoesNotBind() {
        #expect(!VerseSplitter.binds("свет", language: "ru"))
        #expect(!VerseSplitter.binds("light", language: "en"))
        #expect(!VerseSplitter.binds("of", language: "ru"))
        #expect(!VerseSplitter.binds("и", language: "en"))
        #expect(!VerseSplitter.binds("и", language: "uk"))
        #expect(!VerseSplitter.binds("of", language: ""))
    }

    @Test func everyListHoldsTheAgreedWords() {
        let russian = "в во без до из к ко на по о об обо от перед при про с со у через над под за и а но да или либо ни не же ли бы что чтобы как"
        let english = "a an the of to in on at by for from with and or but nor as that"
        for word in russian.split(separator: " ") { #expect(VerseSplitter.binds(String(word), language: "ru"), "\(word)") }
        for word in english.split(separator: " ") { #expect(VerseSplitter.binds(String(word), language: "en"), "\(word)") }
    }

    // MARK: - The head, one language

    // `¹a b c d e` 10; verse 2's greedy head `f g h и` (19) ends on `и`: the head is `f g h`, the
    // rest `и j k l m n` (11), and verse 3 joins it (18).
    @Test func aHeadEndingOnABindingWordGivesItUp() throws {
        let slides = try plan(passage(["a b c d e", "f g h и j k l m n", "o p q"]))
        #expect(texts(slides) == [["a b c d e", "f g h"], ["и j k l m n", "o p q"]])
    }

    // `¹a b c` 6; verse 2's greedy head `f g h i в и` (19) ends on two binding words: both go.
    @Test func theCutMovesBackUntilTheLastWordDoesNotBind() throws {
        let slides = try plan(passage(["a b c", "f g h i в и k l m"]))
        #expect(texts(slides) == [["a b c", "f g h i"], ["в и k l m"]])
    }

    // `f g в и` (greedy) would have to give up two words, leaving 2: under the floor, so verse 2
    // starts the next slide whole (18), and verse 3 (under 6 words) can't be cut onto it.
    @Test func noCutWhenNoAllowedHeadKeepsThreeWords() throws {
        let slides = try plan(passage(["a b c d e", "f g в и j k l m n", "o p q"]))
        #expect(texts(slides) == [["a b c d e"], ["f g в и j k l m n"], ["o p q"]])
    }

    @Test func aBindingWordWithACommaAfterItEndsAHead() throws {
        let slides = try plan(passage(["a b c d e", "f g h и, j k l m n"]))
        #expect(texts(slides) == [["a b c d e", "f g h и,"], ["j k l m n"]])
    }

    @Test func aCapitalisedBindingWordAfterAQuoteStillBinds() throws {
        let slides = try plan(passage(["a b c d e", "f g h «И j k l m n"]))
        #expect(texts(slides) == [["a b c d e", "f g h"], ["«И j k l m n"]])
    }

    @Test func aLanguageWithoutAListKeepsTheGreedyHead() throws {
        let slides = try plan(passage(["a b c d e", "f g h и j k l m n"], language: "uk"))
        #expect(texts(slides) == [["a b c d e", "f g h и"], ["j k l m n"]])
    }

    // MARK: - The rest, cut further

    // Head `f g h i` (19). The rest `jjjj kkkk llll в mmmm nnnn oooo` doesn't fit an empty box;
    // its first part greedily `jjjj kkkk llll в` (16) ends on `в`, so it gives it up.
    @Test func aRestsPartEndingOnABindingWordGivesItUp() throws {
        let slides = try plan(passage(["a b c d e", "f g h i jjjj kkkk llll в mmmm nnnn oooo"]))
        #expect(texts(slides) == [["a b c d e", "f g h i"], ["jjjj kkkk llll"], ["в mmmm nnnn oooo"]])
        #expect(slides.last?.boxes["v1"]?.text.segments.last?.part == Part(index: 3, count: 3))
    }

    // The rest's first part `jjjjjjjjj в` (11) would keep 1 word without `в`: under the floor, so
    // the greedy cut stays (the rest has to be cut somewhere).
    @Test func aRestsPartKeepsItsGreedyCutWhenGivingUpWordsWouldLeaveUnderThree() throws {
        let slides = try plan(passage(["a b c d e", "f g h i jjjjjjjjj в kkkkkkkkk llll"]))
        #expect(texts(slides) == [["a b c d e", "f g h i"], ["jjjjjjjjj в"], ["kkkkkkkkk llll"]])
    }

    // MARK: - Two languages

    // Both greedy heads are 4 words (`f g h i`, `f g h of`); English's ends on `of`, so the
    // deciding language gives up a word and English follows by the same share.
    @Test func inTwoLanguagesTheOtherLanguagesBindingWordMovesTheCutInBoth() throws {
        let slides = try plan(passage(["a b c d e", "f g h i j k l m n"], second: ["a b c d e", "f g h of j k l m n"]))
        #expect(texts(slides) == [["a b c d e", "f g h"], ["i j k l m n"]])
        #expect(texts(slides, box: "v2") == [["a b c d e", "f g h"], ["of j k l m n"]])
    }

    // MARK: - The other modes

    // SPL-5 on an empty slide, in any mode, has no such rule: its first part ends on `и`.
    @Test func aVerseTooLongForAnEmptyBoxIsCutAsBefore() throws {
        let verse = ["aaaa bbbb cccc и dddd eeee ffff"]
        for mode in [SplitMode.onePerVerse, .joinIfFits, .fillSlides] {
            let slides = try plan(passage(verse), mode: mode)
            #expect(texts(slides) == [["aaaa bbbb cccc и"], ["dddd eeee ffff"]], "\(mode)")
        }
    }
}
