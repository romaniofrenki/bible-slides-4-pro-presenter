import Foundation
import Testing
@testable import SlidesCore

private func book(_ code: String) -> Book { Book(code: code)! }

/// `BookNames.suggestions(for:)` (IN-5): up to three books for a name the table doesn't know.
struct BookNameSuggestionsTests {
    let names = BookNames.standard

    private func codes(_ name: String) -> [String] { names.suggestions(for: name).map(\.code) }

    // MARK: - The order, pinned (review focus 1)

    @Test func theOrderForTheTicketsNames() {
        #expect(codes("Иоа") == ["JHN"])
        // A prefix first (`Иоан`), then one edit (`Иона`); John is listed once.
        #expect(codes("Иоана") == ["JHN", "JON"])
        #expect(codes("Матфеи") == ["MAT"])
        #expect(codes("By") == ["JHN"])
        #expect(codes("4 Кор") == [])
        // Both readings: `Иоа` and `1 Иоа`; the same length difference, so canon order.
        #expect(codes("1. Иоа") == ["JHN", "1JN"])
        #expect(codes("Мл") == [])
        #expect(codes("Зюзя") == [])
    }

    /// The table lists `Jonh` for John (openbibleinfo's misspellings): a known name gets none.
    @Test func aNameTheTableKnowsGetsNone() {
        #expect(names.match("Jonh") == .book(book("JHN")))
        #expect(codes("Jonh") == [])
        #expect(codes("Jo") == [])
        #expect(codes("1. Ин") == [])
        #expect(codes("1. Кор") == [])
    }

    @Test func emptyAndDigitsOnlyGetNone() {
        #expect(codes("") == [])
        #expect(codes("12") == [])
        #expect(codes(" ") == [])
    }

    /// Made-up names: a prefix, then edits by the smaller length difference, then the other layout.
    @Test func sourcesInOrderThenLengthDifferenceThenCanon() {
        let table = BookNames(books: [
            book("GEN"): ["Аальфы"], book("EXO"): ["Альфа"], book("LEV"): ["Fkmas"], book("NUM"): ["Альф"],
        ], preferred: [:])
        // `Альф` begins `Альфы`: a prefix. `Альфа` (one letter wrong) before `Аальфы` (one extra):
        // the smaller length difference. `Fkmas` is `Альфы` on the other layout.
        #expect(table.suggestions(for: "Альфы").map(\.code) == ["NUM", "EXO", "GEN"])
        let noPrefix = BookNames(books: [book("GEN"): ["Аальфы"], book("EXO"): ["Альфа"], book("LEV"): ["Fkmas"]],
                                 preferred: [:])
        #expect(noPrefix.suggestions(for: "Альфы").map(\.code) == ["EXO", "GEN", "LEV"])
    }

    @Test func atMostThree() {
        let table = BookNames(books: [
            book("GEN"): ["Альфа"], book("EXO"): ["Альфу"], book("LEV"): ["Альфе"], book("NUM"): ["Альфо"],
        ], preferred: [:])
        #expect(table.suggestions(for: "Альфы").map(\.code) == ["GEN", "EXO", "LEV"])
    }

    // MARK: - Edits (review focus 2)

    @Test func editsNeverTouchALeadingNumber() {
        #expect(codes("4 Петра") == [])
        #expect(codes("1 Кориф") == ["1CO"])
        // Three letters after the number: no edits, and no name begins with it.
        #expect(codes("1 Кро") == [])
    }

    @Test func aTranspositionIsOneEdit() {
        #expect(codes("Аглатам") == ["GAL"])
    }

    @Test func twoEditsOnlyFromEightLetters() {
        #expect(codes("Гылатым") == [])
        #expect(codes("Гылатаме") == ["GAL"])
    }

    @Test func noEditsUnderFourLetters() {
        let table = BookNames(books: [book("GEN"): ["Аба"], book("EXO"): ["Вгдеж"]], preferred: [:])
        #expect(table.suggestions(for: "Абе").isEmpty)
        #expect(table.suggestions(for: "Вгдез").map(\.code) == ["EXO"])
    }

    // MARK: - The other layout

    @Test func theOtherKeyboardLayoutBothWays() {
        #expect(codes("By") == ["JHN"])
        #expect(codes("Кгер") == ["RUT"])
    }

    // MARK: - Time (review focus 5)

    @Test func oneSearchIsQuick() {
        _ = names.suggestions(for: "Иоа")  // the table is loaded
        let clock = ContinuousClock()
        var slowest = Duration.zero
        for name in ["Иоана", "Матфеи", "Гылатаме", "Филипийцем", "1. Иоа", "Зюзя", "Revelatoin", "By"] {
            // The best of five, so that other tests running at the same time don't count.
            let time = (1...5).map { _ in clock.measure { _ = names.suggestions(for: name) } }.min()!
            slowest = max(slowest, time)
        }
        print("BookNameSuggestionsTests: the slowest search took \(slowest)")
        // About 0.3 ms for the slowest in a debug build; the bound leaves room for a busy machine.
        #expect(slowest < .milliseconds(5))
    }
}
