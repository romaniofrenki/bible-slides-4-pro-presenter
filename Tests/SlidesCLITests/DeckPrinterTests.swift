import Foundation
import ProPresenterFormat
@testable import SlidesCLI
import SlidesCore
import Testing

/// Loaded once for the suite: the file is a few megabytes.
private let synodal = Result { try BundledTranslations.load("russyn") }

/// The words the report gives for an entry that gives no slides: built from the typed outcome
/// or error, with book names in the translation's own names.
@Suite("Reasons")
struct DeckPrinterTests {
    private func book(_ code: String) -> Book { Book(code: code)! }

    @Test func notReadReasons() throws {
        let source = try synodal.get()
        let cases: [(ParsedEntry.Outcome, String)] = [
            (.bookNotFound(name: "Нечто"), "not read: no book called \"Нечто\""),
            (.bookAmbiguous(name: "Ин", candidates: [book("JHN"), book("1JN")]), "not read: \"Ин\" could be Иоанна or 1 Иоанна"),
            (.bookAmbiguous(name: "Ин", candidates: [book("JHN"), book("1JN"), book("2JN")]),
             "not read: \"Ин\" could be Иоанна, 1 Иоанна or 2 Иоанна"),
            (.notAReference(.noNumbers, at: 2), "not read: no chapter or verse after the book's name"),
            (.notAReference(.unsupportedForm, at: 0), "not read: this form of reference can't be read yet"),
            (.notAReference(.malformedNumbers, at: 0), "not read: the numbers are no chapter and verse"),
            (.notAReference(.trailingText, at: 0), "not read: there is text after the reference"),
            (.notAReference(.noBook, at: 0), "not read: no book's name"),
        ]
        for (outcome, words) in cases {
            #expect(DeckPrinter.reason(.notRead(outcome), source: source) == words)
        }
    }

    @Test func failedReasons() throws {
        let source = try synodal.get()
        let cases: [(PassageError, String)] = [
            (.noSuchChapter(book: "Притчи", chapter: 32), "failed: no chapter 32 in Притчи"),
            (.noSuchVerse(book: "Иоанна", chapter: 3, verse: 99), "failed: no verse 99 in Иоанна 3"),
            (.bookMissing(book("JHN"), translation: "x"), "failed: the translation x has no book JHN"),
            (.backwardsSpan, "failed: the verses run backwards"),
            (.noNumberingTable(translation: "x", scheme: "xyz"),
             "failed: no verse numbering table for the scheme xyz, needed to map to the translation x"),
            (.badNumbering(translation: "x", entry: "PSA 1"),
             "failed: the translation x has a numbering entry that can't be read: PSA 1"),
            (.noTranslation, "failed: no translation to read it in"),
        ]
        for (error, words) in cases {
            #expect(DeckPrinter.reason(.failed(error), source: source) == words)
        }
    }
}

/// A slide's issues in the report and the printed deck, in plain words.
@Suite("Issue words")
struct IssueWordsTests {
    @Test func everyIssueKindInPlainWords() {
        let cases: [(SlideIssue.Kind, String)] = [
            (.overflow, "overflow"), (.tight, "tight"), (.noCounterpart, "no counterpart"), (.split, "split"),
        ]
        for (kind, words) in cases {
            #expect(DeckPrinter.words(kind) == words)
        }
    }
}

/// Every typed error the core and the format module can throw at the tool, in plain words; also
/// the ones one bundled translation can't reach today.
@Suite("Problems")
struct ProblemWordsTests {
    @Test func everyTypedErrorInPlainWords() {
        let reference2 = Slot(role: .reference, language: .second)
        let cases: [(any Error, String)] = [
            (SlotPresetError.layoutNotFound(name: "L"), "the theme file \"Theme\" can't be used: it has no layout named \"L\""),
            (SlotPresetError.ambiguousLayout(name: "L"), "the theme file \"Theme\" can't be used: it has more than one layout named \"L\""),
            (SlotPresetError.boxNotFound(slot: reference2, name: "B", layout: "L"),
             "the theme file \"Theme\" can't be used: its layout \"L\" has no box named \"B\""),
            (SlotPresetError.ambiguousBox(slot: reference2, name: "B", layout: "L"),
             "the theme file \"Theme\" can't be used: its layout \"L\" has more than one box named \"B\""),
            (StylerError.fontNotFound("F"), "the font \"F\" of the theme file \"Theme\" is not installed on this Mac"),
            (SlidePlannerError.noBox(reference2), "the theme file \"Theme\" can't be used: it has no box for the reference in language 2"),
            (SlidePlannerError.tooManyTranslations(3), "a slide holds at most two languages, not 3"),
            (Job.BuildError.noTranslation, "no translation to read the list in"),
            (ProThemeFileError.notATheme("it has no theme slides"), "the theme file \"Theme\" can't be used: it has no theme slides"),
            (ProPresentationFileError.unknownLayout("U1"), "the theme file \"Theme\" has no layout U1, which the deck uses"),
            (ProPresentationFileError.unknownBox("B1", layout: "U1"), "the theme file \"Theme\" has no box B1 in its layout U1, which the deck uses"),
            (ProPresentationFileError.fontNotFound("F"), "the font \"F\" of the theme file \"Theme\" is not installed on this Mac"),
            (ProPresentationFileError.invalid([ProPresentationIssue(kind: .slideMatchesNoLayout, group: "G", slide: 2)]),
             "the presentation failed the format check:\n  group \"G\", slide 2: the slide is a copy of no layout of the theme"),
            (BundledTranslations.LoadError.unknownID("nkjv"), "no bundled translation \"nkjv\"; the bundled ones: russyn, kjv"),
            (BundledTranslations.LoadError.missingFile("russyn"), "the bundled translation \"russyn\" is missing from the tool's resources"),
            (BundledTranslations.LoadError.noResourceBundle(name: "X.bundle", lookedIn: ["/a", "/b"]),
             "the tool's resources are missing: no X.bundle in /a or /b; keep the .bundle folders next to slides-cli"),
            (CocoaError(.fileReadCorruptFile), "something unexpected went wrong: " + CocoaError(.fileReadCorruptFile).localizedDescription),
        ]
        for (error, words) in cases {
            #expect(DeckPrinter.problem(error, themeName: "Theme") == words)
        }
    }
}
