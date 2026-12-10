import SlidesCore
import Testing

struct NumberingGuessTests {
    /// `rsc` for Russian and Ukrainian, `eng` for any other, with no corrections: the guess for an
    /// imported or online translation whose numbering isn't given.
    @Test func theNumberingIsGuessedFromTheLanguage() {
        #expect(Numbering.guessed(language: "ru") == Numbering(scheme: "rsc", corrections: []))
        #expect(Numbering.guessed(language: "uk") == Numbering(scheme: "rsc", corrections: []))
        #expect(Numbering.guessed(language: "en") == Numbering(scheme: "eng", corrections: []))
        #expect(Numbering.guessed(language: "") == Numbering(scheme: "eng", corrections: []))
    }
}
