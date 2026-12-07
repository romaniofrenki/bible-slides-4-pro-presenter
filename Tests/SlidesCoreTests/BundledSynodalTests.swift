import Foundation
import Testing
import SlidesCore

private func book(_ code: String) -> Book { Book(code: code)! }
private func at(_ code: String, _ chapter: Int, _ verse: Int) -> VerseLocation {
    VerseLocation(book: book(code), chapter: chapter, verse: verse)
}

/// Loaded once for the whole suite: the file is a few megabytes.
private let synodal = Result { try BundledTranslations.load("russyn") }

/// The bundled eBible Synodal (public domain). The expected verse texts below were copied from
/// eBible's USFM files and cleaned by hand (a spaced hyphen becomes a dash, the line's spaces
/// trimmed), never taken from the built file.
struct BundledSynodalTests {
    @Test func loads() throws {
        let clock = ContinuousClock()
        let elapsed = try clock.measure { _ = try BundledTranslations.load("russyn") }
        print("E03-T03: BundledTranslations.load(\"russyn\") took \(elapsed)")

        let source = try synodal.get()
        #expect(source.translation.id == "russyn")
        #expect(source.translation.language == "ru")
        #expect(source.translation.numbering.scheme == "rsc")
        #expect(source.translation.numbering.corrections.count == 4)
        #expect(source.books.count == 66)
    }

    @Test func bookNames() throws {
        let source = try synodal.get()
        #expect(source.bookName(book("JHN")) == "Иоанна")
        #expect(source.bookName(book("PSA")) == "Псалом")
        #expect(source.bookName(book("PRO")) == "Притчи")
        #expect(source.bookName(book("1SA")) == "1 Царств")
    }

    @Test func verseCounts() throws {
        let source = try synodal.get()
        let genesis = source.verseCounts(in: book("GEN"))
        #expect(genesis.count == 50)
        #expect(genesis.first == 31)
        let psalms = source.verseCounts(in: book("PSA"))
        #expect(psalms.count == 150)
        #expect(psalms[22 - 1] == 6)
        #expect(source.verseCounts(in: book("ROM"))[14 - 1] == 26)
        #expect(source.verseCounts(in: book("PRO"))[13 - 1] == 26)
        #expect(source.verseCounts(in: book("JOS"))[24 - 1] == 36)
    }

    @Test(arguments: [
        (at("JHN", 3, 16), "Ибо так возлюбил Бог мир, что отдал Сына Своего Единородного, дабы всякий, верующий в Него, не погиб, но имел жизнь вечную."),
        (at("JHN", 3, 17), "Ибо не послал Бог Сына Своего в мир, чтобы судить мир, но чтобы мир спасен был чрез Него."),

        (at("PRO", 9, 1), "Премудрость построила себе дом, вытесала семь столбов его,"),
        (at("PRO", 9, 2), "заколола жертву, растворила вино свое и приготовила у себя трапезу;"),
        (at("PRO", 9, 3), "послала слуг своих провозгласить с возвышенностей городских:"),
        (at("PRO", 9, 4), "“Кто неразумен, обратись сюда!” И скудоумному она сказала:"),
        (at("PRO", 9, 5), "“Идите, ешьте хлеб мой и пейте вино, мною растворенное;"),
        (at("PRO", 9, 6), "оставьте неразумие, и живите, и ходите путем разума”."),

        (at("PSA", 22, 1), "Господь — Пастырь мой; я ни в чем не буду нуждаться:"),
        (at("PSA", 22, 2), "Он покоит меня на злачных пажитях и водит меня к водам тихим,"),
        (at("PSA", 22, 3), "подкрепляет душу мою, направляет меня на стези правды ради имени Своего."),
        (at("PSA", 22, 4), "Если я пойду и долиною смертной тени, не убоюсь зла, потому что Ты со мной; Твой жезл и Твой посох — они успокаивают меня."),
        (at("PSA", 22, 5), "Ты приготовил предо мною трапезу в виду врагов моих; умастил елеем голову мою; чаша моя преисполнена."),
        (at("PSA", 22, 6), "Так, благость и милость Твоя да сопровождают меня во все дни жизни моей, и я пребуду в доме Господнем многие дни."),

        (at("PSA", 50, 1), "Начальнику хора. Псалом Давида,"),
        (at("PSA", 50, 2), "когда приходил к нему пророк Нафан, после того, как Давид вошел к Вирсавии."),
        (at("PSA", 50, 3), "Помилуй меня, Боже, по великой милости Твоей, и по множеству щедрот Твоих изгладь беззакония мои."),
        (at("PSA", 50, 4), "Многократно омой меня от беззакония моего, и от греха моего очисти меня,"),

        (at("ECC", 3, 1), "Всему свое время, и время всякой вещи под небом:"),
        (at("ECC", 3, 2), "время рождаться, и время умирать; время насаждать, и время вырывать посаженное;"),
        (at("ECC", 3, 3), "время убивать, и время врачевать; время разрушать, и время строить;"),
        (at("ECC", 3, 4), "время плакать, и время смеяться; время сетовать, и время плясать;"),
        (at("ECC", 3, 5), "время разбрасывать камни, и время собирать камни; время обнимать, и время уклоняться от объятий;"),
        (at("ECC", 3, 6), "время искать, и время терять; время сберегать, и время бросать;"),
        (at("ECC", 3, 7), "время раздирать, и время сшивать; время молчать, и время говорить;"),
        (at("ECC", 3, 8), "время любить, и время ненавидеть; время войне, и время миру."),

        (at("NUM", 7, 12), "В первый день принес приношение свое Наассон, сын Аминадавов, от колена Иудина;"),
        (at("NUM", 7, 13), "приношение его было: одно серебряное блюдо, весом в сто тридцать сиклей, одна серебряная чаша в семьдесят сиклей, по сиклю священному, наполненные пшеничною мукою, смешанною с елеем, в приношение хлебное,"),
        (at("NUM", 7, 14), "одна золотая кадильница в десять сиклей, наполненная курением,"),

        (at("ROM", 14, 24), "Могущему же утвердить вас, по благовествованию моему и проповеди Иисуса Христа, по откровению тайны, о которой от вечных времен было умолчано,"),
        (at("ROM", 14, 25), "но которая ныне явлена, и через писания пророческие, по повелению вечного Бога, возвещена всем народам для покорения их вере,"),
        (at("ROM", 14, 26), "Единому Премудрому Богу, через Иисуса Христа, слава во веки. Аминь."),
    ])
    func testVerses(location: VerseLocation, expected: String) throws {
        #expect(try synodal.get().text(at: location) == expected)
    }

    @Test func psalm22TitleIsVerseZero() throws {
        let source = try synodal.get()
        #expect(source.text(at: at("PSA", 22, 0)) == "Псалом Давида.")
        let first = try #require(source.text(at: at("PSA", 22, 1)))
        #expect(!first.hasPrefix("Псалом"))
    }

    /// The three chapters the spike got wrong: a title on a `\m` line, alone or after a `\d` line.
    @Test func psalms10_13_72KeepTheirTitles() throws {
        let source = try synodal.get()
        #expect(source.text(at: at("PSA", 10, 0)) == "Начальнику хора. Псалом Давида.")
        #expect(source.text(at: at("PSA", 13, 0)) == "Начальнику хора. Псалом Давида.")
        #expect(source.text(at: at("PSA", 72, 0)) == "Псалом Асафа.")
        #expect(source.text(at: at("PSA", 10, 1))?.hasPrefix("На Господа уповаю;") == true)
        #expect(source.text(at: at("PSA", 13, 1))?.hasPrefix("Сказал безумец") == true)
        #expect(source.text(at: at("PSA", 72, 1)) == "Как благ Бог к Израилю, к чистым сердцем!")
    }

    /// A Latin letter typed for a Cyrillic look-alike (`лицoм`) can't be seen on a slide but breaks
    /// search and spelling. The text is all Russian, so no verse or title holds a letter of another script.
    @Test func everyLetterIsCyrillic() throws {
        let source = try synodal.get()
        var foreign: [String] = []
        for book in source.books {
            for (chapter, verses) in book.chapters.enumerated() {
                for (verse, text) in verses.enumerated() {
                    guard let text else { continue }
                    let letters = text.unicodeScalars.filter {
                        $0.properties.isAlphabetic && !(0x400...0x4FF).contains($0.value)
                    }
                    if !letters.isEmpty { foreign.append("\(book.code) \(chapter + 1):\(verse) \(String(letters))") }
                }
            }
        }
        #expect(foreign == [])
    }

    @Test func missingPlacesGiveNilNotACrash() throws {
        let source = try synodal.get()
        #expect(source.text(at: at("JHN", 0, 1)) == nil)
        #expect(source.text(at: at("JHN", 3, 999)) == nil)
        #expect(source.text(at: at("JHN", 22, 1)) == nil)
        #expect(source.text(at: at("JHN", -1, -1)) == nil)
        #expect(source.text(at: at("JHN", 3, 0)) == nil, "John 3 has no title")
    }
}
