@testable import BibleSlidesUI
import Foundation
import SlidesCore
import Testing

private func book(_ code: String) -> Book { Book(code: code)! }
private let john = book("JHN")
private let proverbs = book("PRO")

/// The made-up translation `one`: John 1–4 (20 verses each) and Proverbs 1–9 (18 verses each).
private let one = testTranslations["one"]!

private func builder(_ text: String, in source: any VerseSource = one, memory: Builder.Memory? = nil) -> Builder {
    Builder(text: text, source: source, memory: memory)
}

/// The reference builder's state without any view (IN-10): what it shows for a text, and the text
/// each click writes. References and book names only; the made-up translation and the bundled
/// ones' names and counts.
struct BuilderTests {
    // MARK: - What it shows: the design's cases

    @Test func anEmptyTextShowsEveryBookAndAsksForOne() {
        let shown = builder("")
        #expect(shown.books.map(\.book) == Book.all)
        #expect(shown.column == .books)
        #expect(shown.line == Builder.Line(reference: nil, prompt: "Choose a book"))
        // The first book the translation has is the keys' item.
        #expect(shown.highlight == .book(proverbs))
    }

    /// The 66 in the translation's names; a book it lacks is dimmed, by its code, and can't be chosen.
    @Test func theBooksAreTheTranslationsAndALackingOneIsDimmed() {
        let rows = builder("").books
        #expect(rows.first { $0.book == john }?.name == "Иоанна")
        #expect(rows.first { $0.book == john }?.isAvailable == true)
        let genesis = rows[0]
        #expect(genesis.book == book("GEN"))
        #expect(genesis.name == "GEN")
        #expect(!genesis.isAvailable)
        #expect(builder("").choosing(.book(book("GEN"))) == nil)
    }

    /// A book the translation lacks, typed in full: the line names the translation, not its ID.
    @Test func aBookTheTranslationLacksIsSaidByTheTranslationsName() {
        let line = builder("Быт").line
        #expect(line.prompt == "\"one\" has no GEN")
    }

    @Test func aNameBeingTypedShowsTheBooksBeginningWithIt() {
        let typed = builder("от иоа")
        #expect(typed.books.map(\.book) == [john])
        #expect(typed.column == .books)
        #expect(typed.highlight == .book(john))
        #expect(typed.books[0].isHighlighted)
        #expect(!typed.books[0].isChosen)
        #expect(typed.line == Builder.Line(reference: nil, prompt: "Choose a book"))
        #expect(typed.chapters.isEmpty)
    }

    /// `ин` and `john` are names of John already: it is chosen and its chapters show.
    @Test func aNameThatIsOneBookShowsItsChapters() {
        for text in ["ин", "john", "Иоанна"] {
            let typed = builder(text)
            #expect(typed.books.first?.book == john, "\(text)")
            #expect(typed.books.first?.isChosen == true, "\(text)")
            #expect(typed.column == .chapters, "\(text)")
            #expect(typed.chapters.map(\.number) == [1, 2, 3, 4], "\(text)")
            #expect(typed.highlight == .chapter(1), "\(text)")
            #expect(typed.verses.isEmpty, "\(text)")
            #expect(typed.line == Builder.Line(reference: "Иоанна", prompt: "Choose a chapter"), "\(text)")
        }
    }

    /// Review focus 2: `1. Ин` is John or 1 John, as the parser says; both are marked.
    @Test func aNameThatCouldBeTwoBooksMarksBoth() {
        let typed = builder("1. Ин 3:16")
        let candidates = typed.books.filter(\.isCandidate).map(\.book)
        #expect(candidates == [john, book("1JN")])
        #expect(typed.books.prefix(2).map(\.book) == [john, book("1JN")])
        #expect(typed.column == .books)
        #expect(typed.highlight == .book(john))
        #expect(typed.chapters.isEmpty)
        #expect(typed.line == Builder.Line(reference: nil, prompt: "\"1. Ин\" could be Иоанна or 1JN"))
    }

    /// Review focus 2: choosing one rewrites the name, so the entry reads without ambiguity.
    @Test func choosingOneOfTwoBooksRewritesTheName() {
        #expect(builder("1. Ин 3:16").choosing(.book(john)) == Builder.Edit(text: "Иоанна 3:16", notice: nil))
    }

    /// The way forward stays: every book is listed, none is picked for the keys, and the line says why.
    @Test func aNameNoBookBeginsWithKeepsEveryBookToChooseFrom() {
        let typed = builder("Нечто")
        #expect(typed.books.map(\.book) == Book.all)
        #expect(typed.books.allSatisfy { !$0.isHighlighted && !$0.isChosen && !$0.isCandidate })
        // The keys have nothing to move through or write: Tab and ↩ leave the typed text alone.
        #expect(typed.highlight == nil)
        #expect(typed.acceptingHighlight() == nil)
        #expect(typed.line == Builder.Line(reference: nil, prompt: "No book begins with \"Нечто\""))
        // A click on a book still rewrites the name.
        #expect(typed.choosing(.book(john))?.text.hasPrefix("Иоанна") == true)
    }

    /// A whole chapter is a reference: the whole grid is lit and the line is the passage's own text.
    @Test func aTypedChapterShowsItsVerses() {
        let typed = builder("Ин 3")
        #expect(typed.chapters.filter(\.isSelected).map(\.number) == [3])
        #expect(typed.column == .verses)
        #expect(typed.verses.map(\.number) == Array(1...20))
        #expect(typed.verses.allSatisfy { $0.isSelected })
        #expect(typed.highlight == .verse(1))
        #expect(typed.line == Builder.Line(reference: "Иоанна 3:1-20", prompt: nil))
        // Once numbers are typed every book shows, the chosen one marked: another can be clicked.
        #expect(typed.books.map(\.book) == Book.all)
        #expect(typed.books.filter(\.isChosen).map(\.book) == [john])
    }

    @Test func aVerseOrARangeLightsUpAndTheLineIsTheReferenceAsRead() {
        let range = builder("Ин 3:16-18")
        #expect(range.verses.filter(\.isSelected).map(\.number) == [16, 17, 18])
        #expect(range.line == Builder.Line(reference: "Иоанна 3:16-18", prompt: nil))
        #expect(range.highlight == .verse(18))
        let verse = builder("Ин 3:16")
        #expect(verse.verses.filter(\.isSelected).map(\.number) == [16])
        #expect(verse.line == Builder.Line(reference: "Иоанна 3:16", prompt: nil))
    }

    @Test func aRangeWaitingForItsEndAsksForIt() {
        let typed = builder("Ин 3:16-")
        #expect(typed.verses.filter(\.isSelected).map(\.number) == [16])
        #expect(typed.line == Builder.Line(reference: "Иоанна 3:16", prompt: "Choose the range's last verse"))
    }

    /// A list is read now: every verse of it in the chapter shown is lit, the last one the keys' item.
    @Test func aListLightsEachOfItsVerses() {
        let typed = builder("Ин 3:16,18")
        #expect(typed.chapters.filter(\.isSelected).map(\.number) == [3])
        #expect(typed.verses.filter(\.isSelected).map(\.number) == [16, 18])
        #expect(typed.highlight == .verse(18))
        #expect(typed.line == Builder.Line(reference: "Иоанна 3:16,18", prompt: nil))
    }

    // MARK: - The other forms (IN-3)

    @Test func aRunOfChaptersShowsItsLastChapterLit() {
        let typed = builder("Ин 2-3")
        #expect(typed.chapters.filter(\.isSelected).map(\.number) == [2, 3])
        #expect(typed.column == .verses)
        #expect(typed.verses.count == 20)
        #expect(typed.verses.allSatisfy { $0.isSelected })
        #expect(typed.line == Builder.Line(reference: "Иоанна 2:1-3:20", prompt: nil))
    }

    /// The grid is the chapter the range runs into, lit up to the range's end.
    @Test func aRangeIntoTheNextChapterShowsThatChaptersGrid() {
        let typed = builder("Ин 3:16-4:2")
        #expect(typed.chapters.filter(\.isSelected).map(\.number) == [3, 4])
        #expect(typed.column == .verses)
        #expect(typed.verses.filter(\.isSelected).map(\.number) == [1, 2])
        #expect(typed.highlight == .verse(2))
        #expect(typed.line == Builder.Line(reference: "Иоанна 3:16-4:2", prompt: nil))
        // A list across chapters: the last item's chapter, with every verse of the list in it.
        let list = builder("Ин 3:16,4:1-3,7")
        #expect(list.chapters.filter(\.isSelected).map(\.number) == [3, 4])
        #expect(list.verses.filter(\.isSelected).map(\.number) == [1, 2, 3, 7])
        #expect(list.highlight == .verse(7))
    }

    @Test func aRangeWaitingForItsEndInTheNextChapterAsksForIt() {
        let typed = builder("Ин 3:16-4:")
        #expect(typed.chapters.filter(\.isSelected).map(\.number) == [3, 4])
        #expect(typed.column == .verses)
        #expect(typed.verses.filter(\.isSelected).isEmpty)
        #expect(typed.highlight == .verse(1))
        // The range runs into the next chapter: the line says so, as typed, not a narrower range.
        #expect(typed.line == Builder.Line(reference: "Иоанна 3:16-4:", prompt: "Choose the range's last verse"))
    }

    @Test func theNextItemOfAListWaitsInTheChapterBefore() {
        let typed = builder("Ин 3:16,")
        #expect(typed.column == .verses)
        #expect(typed.verses.filter(\.isSelected).map(\.number) == [16])
        #expect(typed.line == Builder.Line(reference: "Иоанна 3:16", prompt: "Choose a verse"))
        // After a whole chapter the next item is a chapter.
        let chapters = builder("Ин 2,")
        #expect(chapters.column == .chapters)
        #expect(chapters.verses.isEmpty)
        #expect(chapters.line == Builder.Line(reference: "Иоанна 2", prompt: "Choose a chapter"))
    }

    @Test func aRunOfChaptersWaitingForItsEndAsksForAChapter() {
        let typed = builder("Ин 2-")
        #expect(typed.column == .chapters)
        #expect(typed.highlight == .chapter(1))
        #expect(typed.verses.allSatisfy { $0.isSelected })
        #expect(typed.line == Builder.Line(reference: "Иоанна 2", prompt: "Choose the range's last chapter"))
    }

    @Test func aRangeAcrossPastTheBooksEndSaysSo() {
        #expect(builder("Ин 3:16-4:40").line
                == Builder.Line(reference: "Иоанна 3:16-4:40", prompt: "No verse 40 in Иоанна 4: the chapter ends at verse 20"))
        #expect(builder("Ин 3-6").line == Builder.Line(reference: "Иоанна 3-6", prompt: "No chapter 6 in Иоанна"))
    }

    @Test func aVersePastTheChaptersEndSaysWhereItEnds() {
        let typed = builder("Ин 3:40")
        #expect(typed.line == Builder.Line(reference: "Иоанна 3:40",
                                           prompt: "No verse 40 in Иоанна 3: the chapter ends at verse 20"))
    }

    @Test func aChapterTheBookLacksOffersNoVerses() {
        let typed = builder("Ин 30")
        #expect(typed.verses.isEmpty)
        #expect(typed.column == .chapters)
        #expect(typed.line == Builder.Line(reference: "Иоанна 30", prompt: "No chapter 30 in Иоанна"))
    }

    @Test func eachNumberCellNamesItselfForVoiceOver() {
        let typed = builder("Ин 3:16")
        #expect(typed.chapters[2].label == "Chapter 3")
        #expect(typed.verses[15].label == "Verse 16")
    }

    // MARK: - Review focus 1: numbered books, by the bundled Synodal's names

    @Test func aNumberedBooksNameEndsWhereTheParserSaysItEnds() throws {
        let synodal = try BundledTranslations.load("russyn")
        let corinthians = builder("1 Кор", in: synodal)
        #expect(corinthians.books.first { $0.isChosen }?.book == book("1CO"))
        #expect(corinthians.chapters.count == 16)
        #expect(corinthians.line.reference == "1 Коринфянам")

        let chapter = builder("1 кор 13", in: synodal)
        #expect(chapter.chapters.filter(\.isSelected).map(\.number) == [13])
        #expect(chapter.column == .verses)

        let verse = builder("1-е Коринфянам 13:4", in: synodal)
        #expect(verse.verses.filter(\.isSelected).map(\.number) == [4])
        #expect(verse.line == Builder.Line(reference: "1 Коринфянам 13:4", prompt: nil))

        let kings = builder("3 Царств 2:1", in: synodal)
        #expect(kings.books.first { $0.isChosen }?.book == book("1KI"))
        #expect(kings.line == Builder.Line(reference: "3 Царств 2:1", prompt: nil))

        #expect(builder("1 Ин", in: synodal).books.first { $0.isChosen }?.book == book("1JN"))
        let gospel = builder("Ин 1", in: synodal)
        #expect(gospel.books.first { $0.isChosen }?.book == john)
        #expect(gospel.chapters.filter(\.isSelected).map(\.number) == [1])
    }

    /// A Psalm's title is verse 0: never offered as a number.
    @Test func aPsalmsTitleIsNotOffered() throws {
        let kjv = try BundledTranslations.load("kjv")
        let psalm = builder("Psalm 3", in: kjv)
        #expect(kjv.text(at: VerseLocation(book: book("PSA"), chapter: 3, verse: 0)) != nil)
        #expect(psalm.verses.first?.number == 1)
        #expect(!psalm.verses.contains { $0.number == 0 })
    }

    // MARK: - Clicks write text

    @Test func aBookClickWritesTheTranslationsName() {
        #expect(builder("").choosing(.book(john)) == Builder.Edit(text: "Иоанна ", notice: nil))
        #expect(builder("от иоа").choosing(.book(john)) == Builder.Edit(text: "Иоанна ", notice: nil))
        #expect(builder("3:16").choosing(.book(john)) == Builder.Edit(text: "Иоанна 3:16", notice: nil))
    }

    /// Review focus 3: the numbers stay when the new book has them; otherwise what exists stays,
    /// and the notice says what went.
    @Test func aBookClickKeepsTheNumbersOnlyWhereTheBookHasThem() {
        #expect(builder("Ин 3:16").choosing(.book(proverbs)) == Builder.Edit(text: "Притчи 3:16", notice: nil))
        #expect(builder("Ин 3:16-20").choosing(.book(proverbs))
                == Builder.Edit(text: "Притчи 3", notice: "No verse 20 in Притчи 3, so only the chapter is kept"))
        #expect(builder("Притчи 9:1").choosing(.book(john))
                == Builder.Edit(text: "Иоанна ", notice: "No chapter 9 in Иоанна, so the numbers are left out"))
    }

    @Test func theNoticeShowsInTheLineWhileTheTextIsTheOneItWasFor() {
        let edit = builder("Ин 3:20").choosing(.book(proverbs))!
        let memory = Builder.Memory(text: edit.text, notice: edit.notice)
        #expect(builder(edit.text, memory: memory).line
                == Builder.Line(reference: "Притчи 3:1-18", prompt: "No verse 20 in Притчи 3, so only the chapter is kept"))
        #expect(builder(edit.text + ":1", memory: memory).line.prompt == nil)
    }

    @Test func whatFollowsTheNumbersStays() {
        #expect(builder("Ин 3:16; Ин 4:1").choosing(.book(proverbs))?.text == "Притчи 3:16; Ин 4:1")
    }

    @Test func aChapterClickSetsTheChapterAndKeepsVersesItHas() {
        #expect(builder("Ин ").choosing(.chapter(2))?.text == "Иоанна 2")
        #expect(builder("Ин 3:16").choosing(.chapter(4))?.text == "Иоанна 4:16")
        #expect(builder("Ин 3").choosing(.chapter(9)) == nil)
        #expect(builder("1. Ин").choosing(.chapter(1)) == nil)
    }

    // MARK: - Review focus 4: ranges

    @Test func aVerseClickSetsTheVerseAndASecondTheRange() {
        #expect(builder("Ин 3").choosing(.verse(16))?.text == "Иоанна 3:16")
        #expect(builder("Ин 3:16").choosing(.verse(18))?.text == "Иоанна 3:16-18")
    }

    @Test func aSecondClickBeforeTheFirstVerseMakesTheRangeTheOtherWayRound() {
        #expect(builder("Ин 3:16").choosing(.verse(12))?.text == "Иоанна 3:12-16")
    }

    @Test func aClickOnTheSameVerseOrAfterARangeMakesASingleVerse() {
        #expect(builder("Ин 3:16").choosing(.verse(16))?.text == "Иоанна 3:16")
        #expect(builder("Ин 3:16-18").choosing(.verse(16))?.text == "Иоанна 3:16")
        #expect(builder("Ин 3:16-18").choosing(.verse(5))?.text == "Иоанна 3:5")
    }

    @Test func aRangeWaitingForItsEndTakesTheClick() {
        #expect(builder("Ин 3:16-").choosing(.verse(18))?.text == "Иоанна 3:16-18")
    }

    // MARK: - Clicks on the other forms: the last item only, never dropping one

    /// A click on a verse acts on the list's last item; the items before it stay as typed.
    @Test func aVerseClickActsOnTheListsLastItem() {
        #expect(builder("Ин 3:16,18").choosing(.verse(20))?.text == "Иоанна 3:16,18-20")
        #expect(builder("Ин 3:16,18").choosing(.verse(12))?.text == "Иоанна 3:16,12-18")
        #expect(builder("Ин 3:16,18-20").choosing(.verse(5))?.text == "Иоанна 3:16,5")
        #expect(builder("Ин 3 :16, 18").choosing(.verse(20))?.text == "Иоанна 3 :16, 18-20")
        #expect(builder("Ин 3:16,").choosing(.verse(18))?.text == "Иоанна 3:16,18")
        #expect(builder("Ин 2,3").choosing(.verse(5))?.text == "Иоанна 2,3:5")
        #expect(builder("Ин 3:16,18 (утро)").choosing(.verse(20))?.text == "Иоанна 3:16,18-20 (утро)")
    }

    /// The design's case: a first verse set, a range waiting, a click on another chapter, then on
    /// a verse there makes the range across. Never backwards.
    @Test func aChapterClickOnARangeWaitingForItsEndRunsItIntoThatChapter() {
        let open = builder("Ин 3:16-").choosing(.chapter(4))
        #expect(open?.text == "Иоанна 3:16-4:")
        #expect(builder(open!.text).choosing(.verse(2))?.text == "Иоанна 3:16-4:2")
        #expect(builder("Ин 3:16-").choosing(.chapter(3))?.text == "Иоанна 3:16-")
        #expect(builder("Ин 3:16-").choosing(.chapter(2)) == nil)
        #expect(builder("Ин 3:16-4:").choosing(.chapter(3))?.text == "Иоанна 3:16-")
        #expect(builder("Ин 3:16-3:").choosing(.verse(12))?.text == "Иоанна 3:12-16")
        // A run of chapters waiting for its end.
        #expect(builder("Притчи 2-").choosing(.chapter(5))?.text == "Притчи 2-5")
        #expect(builder("Притчи 2-").choosing(.chapter(1)) == nil)
        #expect(builder("Притчи 2-").choosing(.verse(3)) == nil)
    }

    /// A range across or a run of chapters: a chapter click moves its end, keeping the end's verse.
    @Test func aChapterClickOnARangeAcrossMovesItsEnd() {
        #expect(builder("Притчи 3:16-4:2").choosing(.chapter(5))?.text == "Притчи 3:16-5:2")
        #expect(builder("Притчи 3:16-4:2").choosing(.chapter(3)) == nil)
        #expect(builder("Притчи 2-3").choosing(.chapter(5))?.text == "Притчи 2-5")
        #expect(builder("Притчи 2-3").choosing(.chapter(2)) == nil)
        // A verse click on a range is one verse again, in the chapter shown.
        #expect(builder("Ин 3:16-4:2").choosing(.verse(5))?.text == "Иоанна 4:5")
    }

    /// A chapter click moves the last item to that chapter with its verses; one it can't keep there
    /// in a list is no click.
    @Test func aChapterClickMovesTheListsLastItem() throws {
        #expect(builder("Ин 3:16,18").choosing(.chapter(4))?.text == "Иоанна 3:16,4:18")
        #expect(builder("Ин 3:16,4:1-3").choosing(.chapter(3))?.text == "Иоанна 3:16,1-3")
        #expect(builder("Ин 2,3").choosing(.chapter(4))?.text == "Иоанна 2,4")
        #expect(builder("Ин 3:16,").choosing(.chapter(4))?.text == "Иоанна 3:16,4:")
        #expect(builder("Ин 2,").choosing(.chapter(4))?.text == "Иоанна 2,4")
        #expect(builder("Ин 3:").choosing(.chapter(4))?.text == "Иоанна 4:")
        let synodal = try BundledTranslations.load("russyn")
        // John 4 has 54 verses, John 3 36.
        #expect(builder("Ин 4:1,54", in: synodal).choosing(.chapter(3)) == nil)
    }

    /// A one-chapter book's bare number is a verse: its chapter is written with its `:`.
    @Test func aOneChapterBooksChapterWaitsForAVerse() throws {
        let synodal = try BundledTranslations.load("russyn")
        let jude = try #require(builder("Иуд", in: synodal).choosing(.chapter(1)))
        #expect(jude.text.hasSuffix(" 1:"))
        let typed = builder(jude.text, in: synodal)
        #expect(typed.column == .verses)
        #expect(typed.choosing(.verse(3))?.text == jude.text + "3")
        #expect(builder("Иуд 3", in: synodal).verses.filter(\.isSelected).map(\.number) == [3])
    }

    /// A book click keeps every item when the book has them; when it can't keep a list, it does
    /// nothing rather than drop one.
    @Test func aBookClickKeepsEveryItemOrDoesNothing() {
        #expect(builder("Ин 3:16,18").choosing(.book(proverbs))?.text == "Притчи 3:16,18")
        #expect(builder("Ин 3:16-4:2").choosing(.book(proverbs))?.text == "Притчи 3:16-4:2")
        #expect(builder("Ин 3:16-").choosing(.book(proverbs))?.text == "Притчи 3:16-")
        #expect(builder("Ин 3:16,20").choosing(.book(proverbs)) == nil)
        #expect(builder("Ин 3:16-4:20").choosing(.book(proverbs)) == nil)
        #expect(builder("Притчи 2-9").choosing(.book(john)) == nil)
    }

    @Test func aDragActsOnTheLastItem() {
        #expect(builder("Ин 3:16,18").choosingVerses(from: 3, to: 1)?.text == "Иоанна 3:16,1-3")
        #expect(builder("Ин 3:16-4:2").choosingVerses(from: 3, to: 5)?.text == "Иоанна 4:3-5")
    }

    /// Tab writes nothing for what the text says: a verse of a list, the end of a range across.
    /// A whole chapter names no verse: Tab narrows it to the highlighted one.
    @Test func tabOnTheOtherFormsWritesOnlyWhatTheTextDoesntSay() {
        #expect(builder("Ин 3:16,18").acceptingHighlight() == nil)
        #expect(builder("Ин 3:16-4:2").acceptingHighlight() == nil)
        #expect(builder("Ин 3:16,18", memory: Builder.Memory(text: "Ин 3:16,18", highlight: .verse(16))).acceptingHighlight() == nil)
        #expect(builder("Ин 3", memory: Builder.Memory(text: "Ин 3", highlight: .verse(1))).acceptingHighlight()?.text == "Иоанна 3:1")
        #expect(builder("Ин 3:16-").acceptingHighlight() == nil)
    }

    /// Tab narrows a whole chapter only when the keys moved the highlight onto a verse; a chapter
    /// typed to be added (`Пс 22`), or a run of chapters, stays as typed.
    @Test func tabKeepsAWholeChapterAndARunOfChapters() throws {
        let synodal = try BundledTranslations.load("russyn")
        #expect(builder("Ин 3").acceptingHighlight() == nil)
        #expect(builder("Пс 22", in: synodal).acceptingHighlight() == nil)
        #expect(builder("Пс 22-23", in: synodal).acceptingHighlight() == nil)
        let moved = Builder.Memory(text: "Пс 22-23", highlight: .verse(1))
        #expect(builder("Пс 22-23", in: synodal, memory: moved).acceptingHighlight() == nil)
    }

    /// A range waiting for its end, in a chapter before the start, is no click on a verse.
    @Test func aVerseClickNeverWritesARangeBackwards() {
        #expect(builder("Ин 3:16-2:").choosing(.verse(5)) == nil)
        #expect(builder("Ин 3:16-4:").choosing(.verse(5))?.text == "Иоанна 3:16-4:5")
    }

    /// `3` is a verse of a one-chapter book and a whole chapter of the others: a book click between
    /// the two kinds writes the chapter, so the numbers keep what they meant.
    @Test func aBookClickKeepsTheMeaningBetweenOneChapterAndManyChapterBooks() throws {
        let synodal = try BundledTranslations.load("russyn")
        #expect(builder("Иуд 3", in: synodal).choosing(.book(john))?.text == "Иоанна 1:3")
        #expect(builder("Иуд 3,5", in: synodal).choosing(.book(john))?.text == "Иоанна 1:3,5")
        #expect(builder("Ин 1:5", in: synodal).choosing(.book(book("JUD")))?.text == "Иуды 1:5")
        #expect(builder("Ин 1", in: synodal).choosing(.book(book("JUD"))) == nil)
        #expect(builder("Ин 1:30", in: synodal).choosing(.book(book("JUD")))
                == Builder.Edit(text: "Иуды ", notice: "No verse 30 in Иуды 1, so only the chapter is kept"))
    }

    @Test func aDragMakesTheRangeFromItsEnds() {
        #expect(builder("Ин 3:1").choosingVerses(from: 18, to: 14)?.text == "Иоанна 3:14-18")
        #expect(builder("Ин 3").choosingVerses(from: 7, to: 7)?.text == "Иоанна 3:7")
        #expect(builder("Ин 3").choosingVerses(from: 7, to: 21) == nil)
    }

    @Test func aNumberNotOfferedIsNoClick() {
        #expect(builder("Ин 3").choosing(.verse(21)) == nil)
        #expect(builder("Ин").choosing(.verse(1)) == nil)
    }

    /// Review 5: text that is only a number is the start of a numbered book's name, not a chapter.
    @Test func aNumberAloneStartsANumberedBooksName() throws {
        let synodal = try BundledTranslations.load("russyn")
        for text in ["1", "1 ", " 1"] {
            let typed = builder(text, in: synodal)
            let books = typed.books.map(\.book)
            #expect(books.contains(book("1CO")), "\(text)")
            #expect(books.contains(book("1SA")), "\(text): 1 Царств")
            #expect(!books.contains(book("GEN")), "\(text)")
            #expect(!books.contains(book("2CO")), "\(text)")
            #expect(typed.column == .books, "\(text)")
            #expect(typed.chapters.isEmpty, "\(text)")
            #expect(typed.line == Builder.Line(reference: nil, prompt: "Choose a book"), "\(text)")
            // What stands before the name stays, as for any name.
            #expect(typed.choosing(.book(book("1CO")))?.text == (text.hasPrefix(" ") ? " " : "") + "1 Коринфянам ", "\(text)")
        }
        #expect(builder("3", in: synodal).books.map(\.book).contains(book("1KI")))
        // A number with a separator is numbers: a book clicked keeps them.
        #expect(builder("3:16", in: synodal).choosing(.book(john))?.text == "Иоанна 3:16")
    }

    /// Review 2: Tab writes nothing for an item the text already says.
    @Test func acceptingWhatTheTextAlreadySaysIsNothing() {
        #expect(builder("Ин 3:16-18").acceptingHighlight() == nil)
        #expect(builder("Ин 3:16").acceptingHighlight() == nil)
        #expect(builder("Ин 3:16", memory: Builder.Memory(text: "Ин 3:16", highlight: .verse(18))).acceptingHighlight()?.text
                == "Иоанна 3:16-18")
        #expect(builder("от иоа").acceptingHighlight()?.text == "Иоанна ")
        #expect(builder("Ин").acceptingHighlight()?.text == "Иоанна 1")
    }

    // MARK: - The keys' highlight

    @Test func theHighlightMovesWithinTheColumnTheTextHasReached() {
        let typed = builder("Ин 3")
        #expect(typed.movingHighlight(by: 1) == .verse(2))
        #expect(typed.movingHighlight(by: -1) == .verse(1))
        let moved = builder("Ин 3", memory: Builder.Memory(text: "Ин 3", highlight: .verse(20)))
        #expect(moved.highlight == .verse(20))
        #expect(moved.verses.filter(\.isHighlighted).map(\.number) == [20])
        #expect(moved.movingHighlight(by: 1) == .verse(20))
        // A highlight kept for another text doesn't count.
        #expect(builder("Ин 4", memory: Builder.Memory(text: "Ин 3", highlight: .verse(20))).highlight == .verse(1))
    }

    @Test func theBooksHighlightSkipsBooksTheTranslationLacks() {
        let all = builder("")
        #expect(all.highlight == .book(proverbs))
        #expect(all.movingHighlight(by: 1) == .book(john))
        #expect(all.movingHighlight(by: -1) == .book(proverbs))
    }

    // MARK: - It can't produce a reference the translation lacks

    /// For every book of the bundled translations, a sample of chapters and the verses offered:
    /// the text the clicks write is read by the parser as that reference, and builds a passage.
    @Test(arguments: ["russyn", "kjv"])
    func everyTextTheClicksWriteBuildsAPassage(id: String) throws {
        let source = try BundledTranslations.load(id)
        let parser = ReferenceParser()
        for book in Book.all {
            guard let named = builder("", in: source).choosing(.book(book)) else {
                Issue.record("\(id) \(book.code) can't be chosen")
                continue
            }
            let chapters = builder(named.text, in: source).chapters.map(\.number)
            for chapter in Set([chapters.first!, chapters[chapters.count / 2], chapters.last!]) {
                let withChapter = try #require(builder(named.text, in: source).choosing(.chapter(chapter)))
                let verses = builder(withChapter.text, in: source).verses.map(\.number)
                let first = try #require(builder(withChapter.text, in: source).choosing(.verse(verses.first!)))
                let range = try #require(builder(first.text, in: source).choosing(.verse(verses.last!)))
                for text in [first.text, range.text] {
                    let entries = parser.parse(text)
                    guard entries.count == 1, case .reference(let reference) = entries[0].outcome else {
                        Issue.record("\(id): \"\(text)\" isn't read as one reference")
                        continue
                    }
                    #expect(reference.book == book, "\(id): \(text)")
                    #expect(throws: Never.self, "\(id): \(text)") {
                        try PassageBuilder.passage(for: reference, typedIn: source, from: [source])
                    }
                    #expect(builder(text, in: source).reading.stage == .complete, "\(id): \(text)")
                }
            }
        }
    }
}

/// The other forms through clicks: a whole chapter, and a range into the next chapter by a typed
/// `-`, a chapter click and a verse click, for every book of the bundled translations.
struct BuilderOtherFormsTests {
    @Test(arguments: ["russyn", "kjv"])
    func everyChapterAndRangeAcrossTheClicksWriteBuildsAPassage(id: String) throws {
        let source = try BundledTranslations.load(id)
        let parser = ReferenceParser()
        for book in Book.all {
            let named = try #require(builder("", in: source).choosing(.book(book)))
            let chapters = builder(named.text, in: source).chapters.map(\.number)
            var texts: [String] = []
            for (index, chapter) in chapters.enumerated() where Set([0, chapters.count / 2, chapters.count - 2]).contains(index) {
                let withChapter = try #require(builder(named.text, in: source).choosing(.chapter(chapter)))
                if !book.hasOneChapter { texts.append(withChapter.text) }
                let firstVerse = try #require(builder(withChapter.text, in: source).verses.first?.number)
                let first = try #require(builder(withChapter.text, in: source).choosing(.verse(firstVerse)))
                guard index + 1 < chapters.count else { continue }
                let open = try #require(builder(first.text + "-", in: source).choosing(.chapter(chapters[index + 1])))
                let last = try #require(builder(open.text, in: source).verses.last?.number)
                texts.append(try #require(builder(open.text, in: source).choosing(.verse(last))).text)
            }
            for text in texts {
                let entries = parser.parse(text)
                guard entries.count == 1, case .reference(let reference) = entries[0].outcome else {
                    Issue.record("\(id): \"\(text)\" isn't read as one reference")
                    continue
                }
                #expect(reference.book == book, "\(id): \(text)")
                #expect(throws: Never.self, "\(id): \(text)") {
                    try PassageBuilder.passage(for: reference, typedIn: source, from: [source])
                }
                #expect(builder(text, in: source).line.prompt == nil, "\(id): \(text)")
            }
        }
    }
}

/// The builder in the model: when it is open, clicks and keys writing into the field being worked
/// on, adding and fixing through it.
@MainActor
struct BuilderInTheModelTests {
    let harness: Harness

    init() throws {
        harness = try Harness()
    }

    private func model(_ list: String) async -> AppModel {
        let model = await harness.model()
        await model.read(list)
        return model
    }

    // MARK: - Open and closed

    @Test func itIsOpenWhileAnEntryIsEditedOrTheAddFieldHasTheFocusOrText() async {
        let model = await model("Ин 3:16")
        model.reviewFocus = .list
        #expect(model.builder == nil)

        model.beginEditing(model.entries[0].id)
        #expect(model.builder?.text == "Ин 3:16")
        model.cancelEditing()
        #expect(model.builder == nil)

        model.focusAddField()
        #expect(model.builder?.text == "")
        model.addText = "Ин 4"
        #expect(model.builder?.text == "Ин 4")
        // The add field's text keeps it open after the field loses the focus.
        model.reviewFocusChanged(.addField, isFocused: false)
        #expect(model.builder?.text == "Ин 4")
    }

    @Test func itIsClosedBehindTheExportSheet() async {
        let model = await model("Ин 3:16")
        model.focusAddField()
        model.openExport()
        #expect(model.builder == nil)
        model.closeExport()
    }

    /// Behind the theme sheet too: nothing in it reaches the field.
    @Test func itIsClosedAndInertBehindTheThemeSheet() async {
        let model = await model("Ин 3:16")
        model.focusAddField()
        model.addText = "Ин 3"
        model.openThemeSheet()
        #expect(model.themeSheet != nil)
        #expect(model.builder == nil)
        model.builderChoose(.verse(2))
        model.builderDragVerses(from: 2, to: 4)
        #expect(!model.handleEntryKey(.tab))
        #expect(!model.handleEntryKey(.down))
        #expect(model.addText == "Ин 3")
        model.closeThemeSheet()
        #expect(model.builder?.text == "Ин 3")
    }

    /// The other forms behind a sheet: nothing reaches the field either.
    @Test func theOtherFormsWriteNothingBehindASheet() async {
        let model = await model("Ин 3:16")
        model.focusAddField()
        model.addText = "Ин 3:16-"
        model.openThemeSheet()
        model.builderChoose(.chapter(4))
        model.addText = "Ин 3:16,18"
        model.builderChoose(.verse(20))
        model.builderDragVerses(from: 1, to: 2)
        #expect(!model.handleEntryKey(.tab))
        #expect(model.addText == "Ин 3:16,18")
        model.closeThemeSheet()
        model.openExport()
        model.builderChoose(.book(proverbs))
        #expect(model.addText == "Ин 3:16,18")
        model.closeExport()
    }

    // MARK: - Clicks

    @Test func aClickWritesIntoTheAddField() async {
        let model = await model("Ин 3:16")
        model.focusAddField()
        model.builderChoose(.book(proverbs))
        #expect(model.addText == "Притчи ")
        model.builderChoose(.chapter(9))
        model.builderChoose(.verse(1))
        model.builderChoose(.verse(6))
        #expect(model.addText == "Притчи 9:1-6")
        model.builderDragVerses(from: 3, to: 2)
        #expect(model.addText == "Притчи 9:2-3")
        // Nothing is added until ↩.
        #expect(model.entries.count == 1)
    }

    @Test func aClickOnABookTheTranslationLacksWritesNothing() async {
        let model = await model("Ин 3:16")
        model.focusAddField()
        model.addText = "Ин 3"
        model.builderChoose(.book(book("GEN")))
        #expect(model.addText == "Ин 3")
    }

    @Test func aClickWritesIntoTheEditedEntrysField() async {
        let model = await model("Ин 3:16")
        model.beginEditing(model.entries[0].id)
        model.builderChoose(.verse(18))
        #expect(model.editText == "Иоанна 3:16-18")
        #expect(model.entries[0].text == "Ин 3:16")
    }

    @Test func aBookClickThatDropsNumbersSaysSoInTheLine() async {
        let model = await model("Ин 3:20")
        model.beginEditing(model.entries[0].id)
        model.builderChoose(.book(proverbs))
        #expect(model.editText == "Притчи 3")
        #expect(model.builder?.line.prompt == "No verse 20 in Притчи 3, so only the chapter is kept")
    }

    // MARK: - Keys

    @Test func theKeysFollowTheTextColumnByColumn() async {
        let model = await model("Ин 3:16")
        model.focusAddField()
        model.addText = "от иоа"
        #expect(model.handleEntryKey(.tab))
        #expect(model.addText == "Иоанна ")
        #expect(model.handleEntryKey(.down))
        #expect(model.builder?.highlight == .chapter(2))
        #expect(model.handleEntryKey(.tab))
        #expect(model.addText == "Иоанна 2")
        #expect(model.handleEntryKey(.down))
        #expect(model.handleEntryKey(.tab))
        #expect(model.addText == "Иоанна 2:2")
        #expect(model.handleEntryKey(.down))
        #expect(model.handleEntryKey(.tab))
        #expect(model.addText == "Иоанна 2:2-3")
        #expect(model.handleEntryKey(.up))
        #expect(model.builder?.highlight == .verse(2))
    }

    @Test func typingDropsAMovedHighlight() async {
        let model = await model("Ин 3:16")
        model.focusAddField()
        model.addText = "Ин 3"
        _ = model.handleEntryKey(.down)
        #expect(model.builder?.highlight == .verse(2))
        model.addText = "Ин 3:"
        #expect(model.builder?.highlight == .verse(1))
    }

    /// Review 2: Tab on what the text already says writes nothing: a typed range stays.
    @Test func tabOnWhatTheTextAlreadySaysKeepsIt() async {
        let model = await model("Ин 3:16")
        model.focusAddField()
        model.addText = "Ин 3:16-18"
        #expect(model.builder?.highlight == .verse(18))
        #expect(!model.handleEntryKey(.tab))
        #expect(model.addText == "Ин 3:16-18")
    }

    /// The new forms too: Tab on a range across leaves it, a click on another chapter's verse makes one.
    @Test func theOtherFormsThroughClicksAndTab() async {
        let model = await model("Ин 3:16")
        model.focusAddField()
        model.addText = "Ин 3:16-"
        model.builderChoose(.chapter(4))
        model.builderChoose(.verse(2))
        #expect(model.addText == "Иоанна 3:16-4:2")
        #expect(model.builder?.highlight == .verse(2))
        #expect(!model.handleEntryKey(.tab))
        #expect(model.addText == "Иоанна 3:16-4:2")
        model.addText = "Ин 3:16,18"
        #expect(!model.handleEntryKey(.tab))
        #expect(model.addText == "Ин 3:16,18")
    }

    @Test func tabWithNothingToWriteIsLeftToTheWindow() async {
        let model = await model("Ин 3:16")
        model.focusAddField()
        model.addText = "Нечто"
        #expect(!model.handleEntryKey(.tab))
        #expect(!model.handleEntryKey(.down))
        model.reviewFocus = .list
        model.addText = ""
        #expect(!model.handleEntryKey(.up))
    }

    // MARK: - Adding (review focus 5)

    @Test func returnAddsTheEntryAndKeepsTheBuilderOnTheSameBook() async {
        let model = await model("Ин 3:16\nИн 4:1")
        model.selection = model.entries[0].id
        model.focusAddField()
        model.addText = "Притчи 9:1-6"
        #expect(model.handleEntryKey(.return))
        #expect(model.entries.map(\.text) == ["Ин 3:16", "Притчи 9:1-6", "Ин 4:1"])
        #expect(model.addText == "Притчи ")
        #expect(model.builder?.column == .chapters)
        #expect(model.reviewFocus == .addField)
    }

    @Test func returnOnAnIncompleteTextAddsItMarkedAsNeedingAttention() async {
        let model = await model("Ин 3:16")
        model.focusAddField()
        model.addText = "Притчи 9:"
        #expect(model.handleEntryKey(.return))
        await model.settled()
        #expect(model.entries.map(\.text) == ["Ин 3:16", "Притчи 9:"])
        #expect(model.reviewRows[1].status == .needsAttention)
        #expect(model.addText == "Притчи ")
    }

    @Test func returnOnANameThatIsNoBookEmptiesTheField() async {
        let model = await model("Ин 3:16")
        model.focusAddField()
        model.addText = "Нечто 1:1"
        _ = model.handleEntryKey(.return)
        #expect(model.entries.count == 2)
        #expect(model.addText == "")
    }

    @Test func escapeClearsTheAddFieldAndClosesTheBuilder() async {
        let model = await model("Ин 3:16")
        model.focusAddField()
        model.addText = "Ин 3"
        model.builderChoose(.verse(2))
        #expect(model.handleEntryKey(.escape))
        #expect(model.addText == "")
        #expect(model.builder == nil)
        #expect(model.entries.count == 1)
        // Typing opens it again.
        model.addText = "П"
        #expect(model.builder != nil)
    }

    // MARK: - Fixing (review focus 5)

    @Test func escapeRestoresTheOldTextAfterSeveralClicks() async {
        let model = await model("Ин 3:16")
        model.beginEditing(model.entries[0].id)
        model.builderChoose(.book(proverbs))
        model.builderChoose(.chapter(9))
        model.builderChoose(.verse(2))
        #expect(model.handleEntryKey(.escape))
        #expect(model.entries[0].text == "Ин 3:16")
        #expect(model.editingEntry == nil)
        #expect(model.builder == nil)
        #expect(!model.canUndo)
    }

    @Test func returnFixesTheEntryKeepingItsIDAndColor() async {
        let model = await model("Ин 3:16\nИн 4:1")
        let entry = model.entries[0].id
        model.setColor(red, for: entry)
        model.beginEditing(entry)
        model.builderChoose(.verse(18))
        #expect(model.handleEntryKey(.return))
        await model.settled()
        #expect(model.entries[0].id == entry)
        #expect(model.entries[0].text == "Иоанна 3:16-18")
        #expect(model.entries[0].color == red)
        #expect(model.editingEntry == nil)
        #expect(model.builder == nil)
        model.undo()
        #expect(model.entries[0].text == "Ин 3:16")
    }

    @Test func returnOnAnIncompleteFixKeepsTheEntryMarked() async {
        let model = await model("Ин 3:16")
        model.beginEditing(model.entries[0].id)
        model.editText = "Ин 3:"
        _ = model.handleEntryKey(.return)
        await model.settled()
        #expect(model.entries[0].text == "Ин 3:")
        #expect(model.reviewRows[0].status == .needsAttention)
    }
}
