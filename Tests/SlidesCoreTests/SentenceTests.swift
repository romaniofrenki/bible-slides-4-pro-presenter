import CoreGraphics
import Foundation
@testable import SlidesCore
import Testing

/// Every outcome and error of the core says itself in one plain sentence, where it is defined:
/// the command-line tool prints these words and the app shows them. One representative sentence
/// per type is pinned here; the tool's tests pin the rest, through its report.
@Suite("Sentences")
struct SentenceTests {
    /// Made-up book names only; no verse text.
    private let source = TranslationData(
        info: TranslationInfo(id: "x", name: "x", shortName: "x", language: "ru",
                              numbering: Numbering(scheme: "rsc", corrections: [])),
        books: [.init(code: "JHN", name: "Иоанна", chapters: []), .init(code: "1JN", name: "1 Иоанна", chapters: [])])

    private func book(_ code: String) -> Book { Book(code: code)! }

    @Test func anOutcomeNamesItsCandidatesByTheGivenTranslationsBookNames() {
        let ambiguous = ParsedEntry.Outcome.bookAmbiguous(name: "Ин", candidates: [book("JHN"), book("1JN"), book("2JN")])
        // A book the translation lacks is named by its code.
        #expect(ambiguous.sentence(bookNamesFrom: source) == "\"Ин\" could be Иоанна, 1 Иоанна or 2JN")
        #expect(ParsedEntry.Outcome.bookNotFound(name: "Нечто").sentence(bookNamesFrom: source) == "no book called \"Нечто\"")
        #expect(ParsedEntry.Outcome.notAReference(.trailingText, at: 3).sentence(bookNamesFrom: source)
            == "there is text after the reference")
    }

    /// The one join of names every sentence uses, the command-line tool's suggestions too.
    @Test func namesAreJoinedWithCommasAndALastOr() {
        #expect(Explanation.alternatives([]) == "")
        #expect(Explanation.alternatives(["A"]) == "A")
        #expect(Explanation.alternatives(["A", "B"]) == "A or B")
        #expect(Explanation.alternatives(["A", "B", "C"]) == "A, B or C")
    }

    @Test func aPassageErrorSaysWhichVerseIsMissing() {
        #expect(PassageError.noSuchVerse(book: "Иоанна", chapter: 3, verse: 99).sentence == "no verse 99 in Иоанна 3")
        #expect(PassageError.bookMissing(book: "Иоанна", translation: "Made-up Notes").sentence == "\"Made-up Notes\" has no Иоанна")
    }

    /// Past the chapter's end, the sentence says where the chapter ends, by the data of the
    /// translation the reference is typed in (the one whose name the error's book is in). A gap
    /// inside a chapter, or a book or chapter it lacks, keeps the plain sentence.
    @Test func aVersePastTheChaptersEndNamesTheChaptersLastVerse() {
        let typedIn = TranslationData(
            info: TranslationInfo(id: "x", name: "x", shortName: "x", language: "ru",
                                  numbering: Numbering(scheme: "rsc", corrections: [])),
            books: [.init(code: "JHN", name: "Иоанна", chapters: [[nil, "a", "b"], [nil, "a", nil, "c"]])])
        #expect(PassageError.noSuchVerse(book: "Иоанна", chapter: 2, verse: 9).sentence(chapterEndsFrom: typedIn)
            == "no verse 9 in Иоанна 2: the chapter ends at verse 3")
        #expect(PassageError.noSuchVerse(book: "Иоанна", chapter: 2, verse: 2).sentence(chapterEndsFrom: typedIn)
            == "no verse 2 in Иоанна 2")
        #expect(PassageError.noSuchVerse(book: "Нечто", chapter: 1, verse: 9).sentence(chapterEndsFrom: typedIn)
            == "no verse 9 in Нечто 1")
        #expect(PassageError.noSuchVerse(book: "Иоанна", chapter: 5, verse: 9).sentence(chapterEndsFrom: typedIn)
            == "no verse 9 in Иоанна 5")
        #expect(PassageError.backwardsSpan.sentence(chapterEndsFrom: typedIn) == PassageError.backwardsSpan.sentence)
    }

    @Test func aBuildErrorSaysItself() {
        #expect(Job.BuildError.noTranslation.sentence(themeFile: "Theme") == "no translation to read the list in")
    }

    @Test func aPresetErrorNamesTheThemeFile() {
        #expect(SlotPresetError.layoutNotFound(name: "L").sentence(themeFile: "Theme")
            == "the theme file \"Theme\" can't be used: it has no layout named \"L\"")
    }

    @Test func aMissingFontIsNamedWithTheThemeFileOrAlone() {
        #expect(StylerError.fontNotFound("F").sentence(themeFile: "Theme")
            == "the font \"F\" of the theme file \"Theme\" is not installed on this Mac")
        #expect(StylerError.fontNotFound("F").sentence == "the font \"F\" is not installed on this Mac")
    }

    @Test func aPlannerErrorSaysWhichBoxIsMissing() {
        let slot = Slot(role: .reference, language: .second)
        #expect(SlidePlannerError.noBox(slot).sentence(themeFile: "Theme")
            == "the theme file \"Theme\" can't be used: it has no box for the reference in language 2")
        #expect(SlidePlannerError.tooManyTranslations(3).sentence(themeFile: "Theme") == "a slide holds at most two languages, not 3")
    }

    @Test func aLoadErrorNamesTheTranslation() {
        #expect(BundledTranslations.LoadError.unknownID("nkjv").sentence(themeFile: "Theme")
            == "no bundled translation \"nkjv\"; the bundled ones: russyn, kjv")
    }

    @Test func aRefusalNamesTheFileAndTheFolderUnderTheHomeFolder() {
        let home = URL(fileURLWithPath: "/Users/someone")
        let refusal = OutputLocation.Refusal.insideProPresenter(folder: "/Users/someone/Documents/ProPresenter")
        #expect(refusal.sentence(file: URL(fileURLWithPath: "/elsewhere/Sunday.pro"), home: home)
            == #"refused: "Sunday.pro" would be inside ~/Documents/ProPresenter, and nothing is ever written into ProPresenter's folders"#)
        let outside = OutputLocation.Refusal.insideProPresenter(folder: "/Library/Application Support/RenewedVision")
        #expect(outside.sentence(file: URL(fileURLWithPath: "/x/S.pro"), home: home).contains(" inside /Library/Application Support/RenewedVision, "))
    }

    @Test func anIssueNamesItsBoxByTheLayoutAndItsLanguageWhenThereAreTwo() {
        let style = BoxStyle(fontName: "Fake", fontSize: 10)
        let layout = Layout(id: "L", name: "Layout", size: CGSize(width: 100, height: 100), boxes: [
            Box(id: "b1", name: "bibleVerse_main", frame: .zero, style: style),
            Box(id: "b2", name: "bibleVerse_de", frame: .zero, style: style),
        ])
        let issue = SlideIssue(kind: .noCounterpart, boxID: "b2")
        #expect(issue.sentence(in: layout, languages: ["b1": .first, "b2": .second]) == "bibleVerse_de (language 2) no counterpart")
        #expect(issue.sentence(in: layout) == "bibleVerse_de no counterpart")
        // A box the layout doesn't have is named by its ID.
        #expect(SlideIssue(kind: .overflow, boxID: "b9").sentence(in: layout) == "b9 overflow")
        let kinds: [(SlideIssue.Kind, String)] = [
            (.overflow, "overflow"), (.tight, "tight"), (.noCounterpart, "no counterpart"), (.split, "split"),
        ]
        for (kind, words) in kinds {
            #expect(kind.sentence == words)
        }
    }

    @Test func anErrorThatDoesntExplainItselfSaysSomethingUnexpectedHappened() {
        let error = CocoaError(.fileReadCorruptFile)
        #expect(Explanation.sentence(of: error, themeFile: "Theme")
            == "something unexpected went wrong: " + error.localizedDescription)
        #expect(Explanation.sentence(of: StylerError.fontNotFound("F"), themeFile: "Theme")
            == StylerError.fontNotFound("F").sentence(themeFile: "Theme"))
    }
}
