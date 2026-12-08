import Foundation
import Testing
@testable import SlidesCore

private func book(_ code: String) -> Book { Book(code: code)! }

struct BookNamesPrefixTests {
    let names = BookNames.standard

    private func codes(_ prefix: String) -> [String] { names.books(withNamePrefix: prefix).map(\.code) }

    @Test func aNameBeingTypedFindsItsBook() {
        #expect(codes("ин").first == "JHN")
        #expect(codes("john").first == "JHN")
        #expect(codes("от иоа") == ["JHN"])
        #expect(codes("Joh").contains("JHN"))
    }

    @Test func theBookTheParserWouldReadComesFirst() {
        // `1 Цар` is 1 Samuel and 1 Kings in the data; the fixed table reads it as 1 Samuel.
        #expect(codes("1 Цар").prefix(2) == ["1SA", "1KI"])
        #expect(codes("Ис").first == "ISA")
    }

    @Test func tiesAreInCanonOrderAfterShorterNames() {
        // `Jo` is a name of five books; each is an exact name, so they come first, in canon order.
        #expect(codes("Jo").prefix(5) == ["JOS", "JOB", "JOL", "JON", "JHN"])
    }

    /// Made-up names: `Ал` is two books' name and the fixed table reads it as Leviticus.
    @Test func orderIsTheParsersBookThenShortestNameThenCanon() {
        let books: [Book: [String]] = [
            book("GEN"): ["Альфа", "Ал"], book("EXO"): ["Алмаз"], book("LEV"): ["Ал"],
            book("NUM"): ["Алмас", "Алфавит"], book("DEU"): ["Бета"],
        ]
        let decided = BookNames(books: books, preferred: ["Ал": book("LEV")])
        #expect(decided.books(withNamePrefix: "ал").map(\.code) == ["LEV", "GEN", "EXO", "NUM"])
        #expect(decided.books(withNamePrefix: "алм").map(\.code) == ["EXO", "NUM"])
        #expect(decided.books(withNamePrefix: "алф").map(\.code) == ["NUM"])
        #expect(decided.books(withNamePrefix: "аль").map(\.code) == ["GEN"])
        let undecided = BookNames(books: books, preferred: [:])
        #expect(undecided.books(withNamePrefix: "АЛ").map(\.code) == ["GEN", "LEV", "EXO", "NUM"])
    }

    @Test func neverABookTwice() {
        for prefix in ["и", "1", "1 к", "j", "От", "п"] {
            let books = names.books(withNamePrefix: prefix)
            #expect(Set(books).count == books.count, "\(prefix)")
        }
    }

    @Test func numberedBooksAsTheNamesSay() {
        #expect(codes("1 k").first == "1KI")  // `1 K` is a name of 1 Kings
        let first = codes("1 к")
        for code in ["1CO", "1KI", "1SA"] { #expect(first.contains(code), "\(code)") }
        #expect(!first.contains("2CO"))
        #expect(!first.contains("JHN"))
        #expect(codes("1-е Кор") == codes("1 кор"))
        // Normalized as names are: `1-е` alone is a number and a hyphen glued to a letter, so `1е`,
        // which begins Ezra's `1 Езд`; the ordinal is read only once the name after it has begun.
        #expect(codes("1-е") == codes("1е"))
        #expect(codes("1-е") == ["EZR"])
        #expect(codes("І Кор").first == "1CO")  // a Cyrillic Roman numeral
        #expect(codes("1st Jo").contains("1JN"))
    }

    @Test func normalizedLikeEveryName() {
        #expect(codes("Иоа́н") == codes("иоан"))
        #expect(codes("ОТ  ИОА") == ["JHN"])
        #expect(codes("Ёзд") == codes("Езд"))
        #expect(!codes("Езд").isEmpty)
        #expect(codes("1 Кор.") == codes("1 кор"))
    }

    @Test func bothAlphabets() {
        #expect(codes("Быт").first == "GEN")
        #expect(codes("Gen").first == "GEN")
        #expect(codes("Псал").contains("PSA"))
        #expect(codes("Psal").contains("PSA"))
    }

    @Test func emptyDigitsOnlyAndUnknownGiveNone() {
        for prefix in ["", " ", "12", "Нечто", "qqq"] {
            #expect(codes(prefix).isEmpty, "\(prefix)")
        }
    }

    /// A number alone is the start of a numbered book's name (`1`, the start of `1 Кор`): the
    /// books with a name of that number and a letter after it, by the same order.
    @Test func aNumberAloneGivesTheNumberedBooks() {
        for prefix in ["1", "1 ", "1."] {
            let first = codes(prefix)
            for code in ["1SA", "1KI", "1CO", "1JN", "1PE"] { #expect(first.contains(code), "\(prefix): \(code)") }
            for code in ["GEN", "2CO", "JHN"] { #expect(!first.contains(code), "\(prefix): \(code)") }
            #expect(Set(first).count == first.count, "\(prefix)")
        }
        // `3 Царств` is 1 Kings; `3 Ин` is 3 John.
        #expect(codes("3").contains("1KI"))
        #expect(codes("3").contains("3JN"))
        #expect(!codes("3").contains("1JN"))
    }

    @Test func addedNamesAreFound() {
        let added = names.adding([book("JHN"): "Йохан"])
        #expect(added.books(withNamePrefix: "Йох") == [book("JHN")])
        #expect(names.books(withNamePrefix: "Йох").isEmpty)
    }

    /// Fast enough for every keystroke: every prefix of 132 names, typed one letter at a time.
    @Test func fastEnoughForEveryKeystroke() {
        let typed = BookNamesTests.everyBook.flatMap { [$0.russian, $0.english] }
        let prefixes = typed.flatMap { name in (1...name.count).map { String(name.prefix($0)) } }
        let clock = ContinuousClock()
        let elapsed = clock.measure {
            for prefix in prefixes { _ = names.books(withNamePrefix: prefix) }
        }
        let perCall = elapsed / prefixes.count
        #expect(perCall < .milliseconds(5), "\(perCall) per call over \(prefixes.count) prefixes")
    }
}
