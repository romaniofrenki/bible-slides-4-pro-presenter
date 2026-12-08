import BibleSlidesUI
import Foundation
import SlidesCore
import Testing

/// The screens say every outcome and error in its own sentence (the one the command-line tool
/// prints), starting with a capital: never Swift's description of a value.
@MainActor
struct SentenceTests {
    let harness: Harness

    init() throws {
        harness = try Harness()
    }

    @Test func aRowSaysWhyItsEntryGivesNoSlides() async {
        let model = await harness.model()
        await model.read("Нечто 1:1\nИн 9:1\nИн 3:16")
        #expect(model.reviewRows.map(\.result) == ["No book called \"Нечто\"", "No chapter 9 in Иоанна", "1 slide"])
    }

    /// The candidates by the names of the translation the list is typed in (by code where it
    /// lacks the book: the made-up translations have only John and Proverbs).
    @Test func anAmbiguousBookNamesItsCandidatesByTheTypedInTranslation() async {
        let model = await harness.model()
        model.setTranslations(["one", "two"], typedIn: "two")
        await model.read("Jo 3:16")
        #expect(model.reviewRows.first?.result == "\"Jo\" could be JOS, JOB, JOL, JON or John")

        model.setTranslations(["one", "two"], typedIn: nil)
        await model.settled()
        #expect(model.reviewRows.first?.result == "\"Jo\" could be JOS, JOB, JOL, JON or Иоанна")
    }

    @Test func aMissingThemeFileIsSaidInItsSentence() async {
        let model = await harness.model(themeFile: harness.folder.appendingPathComponent("Nowhere/Theme"))
        #expect(model.themeProblem?.sentence == "Can't find the theme file \"Theme\"")
        #expect(model.problem == "Can't find the theme file \"Theme\"")
    }

    @Test func aThemeWithoutTheBibleLayoutsIsSaidInItsSentence() async throws {
        let file = try harness.writeTheme(as: "Other/Theme") { document in
            for index in document.slides.indices { document.slides[index].name = "Something else \(index)" }
        }
        let model = await harness.model(themeFile: file)
        #expect(model.problem == "The theme file \"Theme\" can't be used: it has no layout named \"BibleVerses Regular\"")
    }

    /// The catalog's readers explain every error: a file that can't be read is said in its reader's
    /// sentence, under the bar's line that names the translation.
    @Test func aTranslationThatCantBeLoadedIsSaidInItsReadersSentence() async {
        let model = await harness.model()
        model.setTranslations(["broken"], typedIn: nil)
        await model.settled()
        #expect(model.problemNotice?.detail?.hasPrefix("\"broken.json\"") == true)
    }
}
