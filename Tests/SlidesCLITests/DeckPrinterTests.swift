import Foundation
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

    @Test func notReadReasons() async throws {
        let source = try synodal.get()
        let cases: [(ParsedEntry.Outcome, String)] = [
            (.bookNotFound(name: "Нечто"), "not read: no book called \"Нечто\""),
            (.bookAmbiguous(name: "Ин", candidates: [book("JHN"), book("1JN")]), "not read: \"Ин\" could be Иоанна or 1 Иоанна"),
            (.bookAmbiguous(name: "Ин", candidates: [book("JHN"), book("1JN"), book("2JN")]),
             "not read: \"Ин\" could be Иоанна, 1 Иоанна or 2 Иоанна"),
            (.notAReference(.noNumbers, at: 2), "not read: no chapter or verse after the book's name"),
            (.notAReference(.malformedNumbers, at: 0), "not read: the numbers are no chapter and verse"),
            (.notAReference(.trailingText, at: 0), "not read: there is text after the reference"),
            (.notAReference(.noBook, at: 0), "not read: no book's name"),
        ]
        for (outcome, words) in cases {
            #expect(DeckPrinter.reason(.notRead(outcome), source: source) == words)
        }
    }

    /// IN-5: a book the table doesn't know adds the suggestions, in the typed-in translation's own
    /// names (by code where it lacks the book); a name with none adds nothing.
    @Test func anUnknownBookSaysWhatWasProbablyMeant() async throws {
        let source = try synodal.get()
        #expect(DeckPrinter.reason(.notRead(.bookNotFound(name: "Иоана")), source: source)
            == "not read: no book called \"Иоана\"; did you mean Иоанна or Иона?")
        #expect(DeckPrinter.reason(.notRead(.bookNotFound(name: "Матфеи")), source: source)
            == "not read: no book called \"Матфеи\"; did you mean Матфея?")
        #expect(DeckPrinter.reason(.notRead(.bookNotFound(name: "Мл")), source: source)
            == "not read: no book called \"Мл\"")
    }

    @Test func failedReasons() async throws {
        let source = try synodal.get()
        let cases: [(PassageError, String)] = [
            (.noSuchChapter(book: "Притчи", chapter: 32), "failed: no chapter 32 in Притчи"),
            (.noSuchVerse(book: "Иоанна", chapter: 3, verse: 99), "failed: no verse 99 in Иоанна 3: the chapter ends at verse 36"),
            (.bookMissing(book: "Иоанна", translation: "X Bible"), "failed: \"X Bible\" has no Иоанна"),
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
