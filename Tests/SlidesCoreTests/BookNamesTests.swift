import Testing
import SlidesCore

private func book(_ code: String) -> Book { Book(code: code)! }

struct BookNamesTests {
    let names = BookNames.standard

    /// One Russian (Synodal) and one English name per book, checked by eye against the canon.
    static let everyBook: [(code: String, russian: String, english: String)] = [
        ("GEN", "Бытие", "Genesis"),
        ("EXO", "Исход", "Exodus"),
        ("LEV", "Левит", "Leviticus"),
        ("NUM", "Числа", "Numbers"),
        ("DEU", "Второзаконие", "Deuteronomy"),
        ("JOS", "Иисуса Навина", "Joshua"),
        ("JDG", "Судей", "Judges"),
        ("RUT", "Руфь", "Ruth"),
        ("1SA", "1 Царств", "1 Samuel"),
        ("2SA", "2 Царств", "2 Samuel"),
        ("1KI", "3 Царств", "1 Kings"),
        ("2KI", "4 Царств", "2 Kings"),
        ("1CH", "1 Паралипоменон", "1 Chronicles"),
        ("2CH", "2 Паралипоменон", "2 Chronicles"),
        ("EZR", "Ездры", "Ezra"),
        ("NEH", "Неемии", "Nehemiah"),
        ("EST", "Есфирь", "Esther"),
        ("JOB", "Иова", "Job"),
        ("PSA", "Псалтирь", "Psalms"),
        ("PRO", "Притчи", "Proverbs"),
        ("ECC", "Екклесиаст", "Ecclesiastes"),
        ("SNG", "Песни Песней", "Song of Songs"),
        ("ISA", "Исаия", "Isaiah"),
        ("JER", "Иеремии", "Jeremiah"),
        ("LAM", "Плач Иеремии", "Lamentations"),
        ("EZK", "Иезекииля", "Ezekiel"),
        ("DAN", "Даниила", "Daniel"),
        ("HOS", "Осии", "Hosea"),
        ("JOL", "Иоиля", "Joel"),
        ("AMO", "Амоса", "Amos"),
        ("OBA", "Авдия", "Obadiah"),
        ("JON", "Ионы", "Jonah"),
        ("MIC", "Михея", "Micah"),
        ("NAM", "Наума", "Nahum"),
        ("HAB", "Аввакума", "Habakkuk"),
        ("ZEP", "Софонии", "Zephaniah"),
        ("HAG", "Аггея", "Haggai"),
        ("ZEC", "Захарии", "Zechariah"),
        ("MAL", "Малахии", "Malachi"),
        ("MAT", "От Матфея", "Matthew"),
        ("MRK", "От Марка", "Mark"),
        ("LUK", "От Луки", "Luke"),
        ("JHN", "От Иоанна", "John"),
        ("ACT", "Деяния", "Acts"),
        ("ROM", "Римлянам", "Romans"),
        ("1CO", "1 Коринфянам", "1 Corinthians"),
        ("2CO", "2 Коринфянам", "2 Corinthians"),
        ("GAL", "Галатам", "Galatians"),
        ("EPH", "Ефесянам", "Ephesians"),
        ("PHP", "Филиппийцам", "Philippians"),
        ("COL", "Колоссянам", "Colossians"),
        ("1TH", "1 Фессалоникийцам", "1 Thessalonians"),
        ("2TH", "2 Фессалоникийцам", "2 Thessalonians"),
        ("1TI", "1 Тимофею", "1 Timothy"),
        ("2TI", "2 Тимофею", "2 Timothy"),
        ("TIT", "Титу", "Titus"),
        ("PHM", "Филимону", "Philemon"),
        ("HEB", "Евреям", "Hebrews"),
        ("JAS", "Иакова", "James"),
        ("1PE", "1 Петра", "1 Peter"),
        ("2PE", "2 Петра", "2 Peter"),
        ("1JN", "1 Иоанна", "1 John"),
        ("2JN", "2 Иоанна", "2 John"),
        ("3JN", "3 Иоанна", "3 John"),
        ("JUD", "Иуды", "Jude"),
        ("REV", "Откровение", "Revelation"),
    ]

    @Test func findsEveryBookInRussianAndEnglish() {
        #expect(Self.everyBook.map(\.code) == Book.all.map(\.code))
        for row in Self.everyBook {
            #expect(names.match(row.russian) == .book(book(row.code)), "\(row.russian)")
            #expect(names.match(row.english) == .book(book(row.code)), "\(row.english)")
        }
    }

    @Test(arguments: [
        ("1 Кор", "1CO"), ("1Кор", "1CO"), ("1-е Коринфянам", "1CO"), ("1е Коринфянам", "1CO"),
        ("2-е Коринфянам", "2CO"), ("2 Тим.", "2TI"), ("1 Ин", "1JN"), ("3 Ин", "3JN"),
        // Russian naming: 1-2 Царств are 1-2 Samuel, 3-4 Царств are 1-2 Kings.
        ("1-я Царств", "1SA"), ("1я Царств", "1SA"), ("2 Царств", "2SA"),
        ("3-я Царств", "1KI"), ("4 Царств", "2KI"), ("IV Царств", "2KI"),
        ("1 Цар", "1SA"), ("2 Цар", "2SA"), ("3 Цар", "1KI"), ("4 Цар", "2KI"),
        ("I Samuel", "1SA"), ("II Samuel", "2SA"), ("1st John", "1JN"), ("2nd John", "2JN"),
        ("3rd John", "3JN"), ("First Corinthians", "1CO"), ("1Cor", "1CO"),
    ])
    func numberedBooksInEveryUsualForm(text: String, code: String) {
        #expect(names.match(text) == .book(book(code)))
    }

    @Test(arguments: [
        ("ПЕСНЬ ПЕСНЕЙ", "SNG"), ("Песнь песней", "SNG"), ("песни песней", "SNG"),
        ("Мф.", "MAT"), ("Мф", "MAT"), ("От  Иоанна", "JHN"), ("от иоанна", "JHN"), ("ОтИоанна", "JHN"),
        ("Псало\u{301}м", "PSA"), ("Иис. Нав.", "JOS"), ("  Быт  ", "GEN"),
        ("Об'явлення Івана Богослова", "REV"), ("Об’явлення Івана Богослова", "REV"),
    ])
    func normalizingNeverChangesTheResult(text: String, code: String) {
        #expect(names.match(text) == .book(book(code)))
    }

    @Test func yoAndYeAreTheSame() {
        let table = BookNames(books: [book("PRO"): ["Ёлка"], book("ECC"): ["Пе\u{301}сня"]], preferred: [:])
        #expect(table.match("елка") == .book(book("PRO")))
        #expect(table.match("ЁЛКА") == .book(book("PRO")))
        #expect(table.match("песня") == .book(book("ECC")))
    }

    @Test func shortAndDiaeresisLettersStayLetters() {
        // й and ї are letters, not a letter with a stress mark.
        #expect(names.match("Михей") == .book(book("MIC")))
        #expect(names.match("Михеи") == .notFound)
        #expect(names.match("Ісаї") == .book(book("ISA")))
        #expect(names.match("Ісаі") == .notFound)
    }

    @Test(arguments: [
        ("Ин", "JHN"), ("Иона", "JON"), ("Ион", "JON"), ("1 Ин", "1JN"), ("Ис", "ISA"),
        ("Иис Нав", "JOS"), ("Иак", "JAS"), ("Иуд", "JUD"), ("Флп", "PHP"), ("Флм", "PHM"),
    ])
    func fixedTableDecidesUsualShortForms(text: String, code: String) {
        #expect(names.match(text) == .book(book(code)))
    }

    @Test func preferredEntryDecidesATie() {
        let tied: [Book: [String]] = [book("JHN"): ["Ин"], book("JON"): ["Ин"]]
        #expect(BookNames(books: tied, preferred: [:]).match("Ин") == .ambiguous([book("JON"), book("JHN")]))
        #expect(BookNames(books: tied, preferred: ["Ин": book("JHN")]).match("ин") == .book(book("JHN")))
    }

    @Test func unclearShortFormIsAmbiguous() {
        #expect(names.match("Jud") == .ambiguous([book("JDG"), book("JUD")]))
        #expect(names.match("Ph") == .ambiguous([book("PHP"), book("PHM")]))
        #expect(names.match("Jo") == .ambiguous(["JOS", "JOB", "JOL", "JON", "JHN"].map(book)))
    }

    @Test(arguments: [
        ("Від Івана", "JHN"), ("Ів", "JHN"), ("Ін", "JHN"), ("Псалми", "PSA"),
        ("1 Самуїл", "1SA"), ("1 Царів", "1KI"), ("Буття", "GEN"),
    ])
    func ukrainianNames(text: String, code: String) {
        #expect(names.match(text) == .book(book(code)))
    }

    @Test(arguments: ["Иоан", "Притчиx", "Быти", "Бытиее", "Genesiss", "Кор", "5 Кор"])
    func exactMatchingOnly(text: String) {
        #expect(names.match(text) == .notFound)
    }

    @Test(arguments: ["", "   ", ".", "1", "12", "1 ", "1-е"])
    func emptyAndDigitsOnly(text: String) {
        #expect(names.match(text) == .notFound)
    }

    @Test func addedTranslationNamesMatch() {
        #expect(names.match("Притчи Соломона") == .notFound)
        let added = names.adding([book("PRO"): "Притчи Соломона"])
        #expect(added.match("Притчи Соломона") == .book(book("PRO")))
        #expect(added.match("ПРИТЧИ  соломона.") == .book(book("PRO")))
        // The original table is unchanged.
        #expect(names.match("Притчи Соломона") == .notFound)
    }

    @Test func addedNameNeverOverridesAnother() {
        #expect(names.adding([book("JHN"): "Быт"]).match("Быт") == .ambiguous([book("GEN"), book("JHN")]))
        // A fixed-table entry still decides: added names win no ties.
        #expect(names.adding([book("JOS"): "Ин"]).match("Ин") == .book(book("JHN")))
    }

    @Test func standardLoadsFromTheBundle() {
        #expect(BookNames.standard.match("Быт") == .book(book("GEN")))
        #expect(BookNames.standard.match("Rev") == .book(book("REV")))
    }
}
