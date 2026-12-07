import Foundation
import Testing
import SlidesCore

struct BookTests {
    @Test func has66BooksInOrder() {
        #expect(Book.all.count == 66)
        #expect(Book.all.map(\.number) == Array(1...66))
        #expect(Book(code: "GEN")?.number == 1)
        #expect(Book(code: "MAL")?.number == 39)
        #expect(Book(code: "MAT")?.number == 40)
        #expect(Book(code: "REV")?.number == 66)
        #expect(Book.all == Book.all.sorted())
    }

    @Test func codeRoundTrips() {
        for book in Book.all {
            #expect(Book(code: book.code) == book)
            #expect(Book(number: book.number) == book)
        }
        #expect(Set(Book.all.map(\.code)).count == 66)
    }

    @Test func rejectsOutOfRange() {
        #expect(Book(number: 0) == nil)
        #expect(Book(number: 67) == nil)
        #expect(Book(code: "XXX") == nil)
        #expect(Book(code: "gen") == nil)
    }

    @Test func oneChapterBooks() {
        let codes = Book.all.filter(\.hasOneChapter).map(\.code)
        #expect(codes == ["OBA", "PHM", "2JN", "3JN", "JUD"])
    }

    @Test func codable() throws {
        let book = try #require(Book(code: "JHN"))
        let data = try JSONEncoder().encode(book)
        #expect(String(decoding: data, as: UTF8.self) == "\"JHN\"")
        #expect(try JSONDecoder().decode(Book.self, from: data) == book)
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(Book.self, from: Data("\"XXX\"".utf8))
        }
    }

    @Test func verseLocationOrdersByBookChapterVerse() throws {
        let gen = try #require(Book(code: "GEN"))
        let exo = try #require(Book(code: "EXO"))
        let locations = [
            VerseLocation(book: exo, chapter: 1, verse: 1),
            VerseLocation(book: gen, chapter: 2, verse: 0),
            VerseLocation(book: gen, chapter: 1, verse: 31),
            VerseLocation(book: gen, chapter: 2, verse: 1),
        ]
        #expect(locations.sorted() == [
            VerseLocation(book: gen, chapter: 1, verse: 31),
            VerseLocation(book: gen, chapter: 2, verse: 0),
            VerseLocation(book: gen, chapter: 2, verse: 1),
            VerseLocation(book: exo, chapter: 1, verse: 1),
        ])
        let data = try JSONEncoder().encode(locations[0])
        #expect(try JSONDecoder().decode(VerseLocation.self, from: data) == locations[0])
    }
}
