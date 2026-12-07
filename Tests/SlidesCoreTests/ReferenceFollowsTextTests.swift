import CoreGraphics
import SlidesCore
import TestSupport
import Testing

// Made-up words only. The fake measurer's height is its line count, so a line is 1 unit high:
// the boxes' frames are in lines. A segment counts its letters and its number's digit, so a
// word of 10n − 1 letters with verse number 1 is n lines of 10. The y axis grows downwards, as
// on ProPresenter's canvas: "up" is a smaller y.

private typealias Segment = BoxText.Segment

private let numbering = Numbering(scheme: "rsc", corrections: [])

/// A made-up translation of Proverbs 9 (book `name`): `verses[v - 1]` at verse v, nil for none.
private func translation(_ id: String, name: String, _ verses: [String?]) -> TranslationData {
    TranslationData(
        info: TranslationInfo(id: id, name: id, shortName: id, language: "ru", numbering: numbering),
        books: [.init(code: "PRO", name: name, chapters: Array(repeating: [nil], count: 8) + [[nil] + verses])])
}

/// Proverbs 9:1-n in language 1 and, with `second`, language 2, same numbering; typed in
/// language 2 when language 1 has no verse.
private func passage(_ first: [String?], second: [String?]? = nil) throws -> Passage {
    let sources = [translation("one", name: "Пр", first)] + (second.map { [translation("two", name: "Pr", $0)] } ?? [])
    let typedIn = first.contains { $0 != nil } ? sources[0] : sources[sources.count - 1]
    return try PassageBuilder.passage(for: .verses(Book(code: "PRO")!, 9, 1, first.count), typedIn: typedIn, from: sources)
}

/// Verse 1 of `lines` lines: one word of 10 × lines − 1 letters, with its number's digit.
private func words(lines: Int) -> String {
    String(repeating: "a", count: 10 * lines - 1)
}

private func box(_ name: String, _ frame: CGRect, vertical: BoxStyle.VerticalAlignment = .top,
                 margins: BoxStyle.Margins = .zero, shrinks: Bool = false) -> Box {
    Box(id: name, name: name, frame: frame,
        style: BoxStyle(fontName: "Fake", fontSize: 10, verticalAlignment: vertical, margins: margins,
                        shrinksTextToFit: shrinks))
}

/// A verse box 6 lines high at y 1, and its reference box right below it, at y 7.
private let verse1 = box("v1", CGRect(x: 5, y: 1, width: 100, height: 6))
private let reference1 = box("r1", CGRect(x: 5, y: 7, width: 100, height: 1))
/// Language 2's boxes, further down: verse at y 10, reference at y 16.
private let verse2 = box("v2", CGRect(x: 5, y: 10, width: 100, height: 6))
private let reference2 = box("r2", CGRect(x: 5, y: 16, width: 100, height: 1))

private func boxes(verse1: Box = verse1, reference1: Box = reference1,
                   verse2: Box = verse2, reference2: Box = reference2) -> [Slot: Box] {
    [Slot(role: .verse, language: .first): verse1, Slot(role: .reference, language: .first): reference1,
     Slot(role: .verse, language: .second): verse2, Slot(role: .reference, language: .second): reference2]
}

/// Verse boxes fit 6 lines of 10; reference boxes hold anything.
private let measurer = FakeMeasurer(charactersPerLine: 10, linesPerBox: 6, perBoxName: ["r1": (100, 1), "r2": (100, 1)])

private func plan(_ passage: Passage, boxes: [Slot: Box] = boxes(), _ input: SlidePlanInput = SlidePlanInput(),
                  measurer: FakeMeasurer = measurer) throws -> [DeckSlide] {
    try SlidePlanner.plan(passage, input: input, boxes: boxes, measurer: measurer)
}

/// The frame each slide gives box `id`: nil when it keeps the layout's.
private func frames(_ slides: [DeckSlide], _ id: String = "r1") -> [CGRect?] {
    slides.map { $0.boxes[id]?.frame }
}

/// `reference1` moved up by `rise` lines.
private func raised(_ rise: Double, _ box: Box = reference1) -> CGRect {
    box.frame.offsetBy(dx: 0, dy: -rise)
}

/// The verse box settings that keep the reference box in place.
enum Keeper: CaseIterable, CustomTestStringConvertible {
    case emptyVerse, middleAligned, bottomAligned, shrinks

    var testDescription: String { "\(self)" }

    /// The verse box with this setting; the text of `.emptyVerse` decides instead.
    func verseBox(_ verse: Box) -> Box {
        var verse = verse
        switch self {
        case .emptyVerse: break
        case .middleAligned: verse.style.verticalAlignment = .middle
        case .bottomAligned: verse.style.verticalAlignment = .bottom
        case .shrinks: verse.style.shrinksTextToFit = true
        }
        return verse
    }

    /// A one-line verse, or none for `.emptyVerse`.
    var text: String? { self == .emptyVerse ? nil : words(lines: 1) }
}

struct ReferenceFollowsTextTests {
    @Test func settingIsOnByDefault() {
        #expect(SlidePlanInput().referenceFollowsText)
    }

    @Test func threeLinesInASixLineBoxMoveTheReferenceUpByThree() throws {
        let slides = try plan(passage([words(lines: 3)]))
        #expect(frames(slides) == [CGRect(x: 5, y: 4, width: 100, height: 1)])
    }

    @Test func eachLineCountMovesByTheLinesLeftEmpty() throws {
        for lines in 1...5 {
            let slides = try plan(passage([words(lines: lines)]))
            #expect(frames(slides) == [raised(Double(6 - lines))], "\(lines) lines")
        }
    }

    @Test func fullBoxMovesNothing() throws {
        let slides = try plan(passage([words(lines: 6)]))
        #expect(frames(slides) == [nil])
    }

    @Test func overflowingTextMovesNothing() throws {
        // One word of 7 lines: it can't be cut, so it stays, overflowing.
        let slides = try plan(passage([words(lines: 7)]))
        #expect(slides[0].issues.contains(SlideIssue(kind: .overflow, boxID: "v1")))
        #expect(frames(slides) == [nil])
    }

    @Test func linesABoxHoldsAreRoundedDown() throws {
        // 5.9 lines high holds 5: three lines leave two empty.
        let verse = box("v1", CGRect(x: 5, y: 1, width: 100, height: 5.9))
        let slides = try plan(passage([words(lines: 3)]), boxes: boxes(verse1: verse))
        #expect(frames(slides) == [raised(2)])
    }

    @Test func marginsTakeTheirRoomFromTheBox() throws {
        // 8 high, less 1.5 above and 0.5 below: 6 lines.
        let verse = box("v1", CGRect(x: 5, y: 1, width: 100, height: 8),
                        margins: BoxStyle.Margins(top: 1.5, left: 0, bottom: 0.5, right: 0))
        let slides = try plan(passage([words(lines: 2)]), boxes: boxes(verse1: verse))
        #expect(frames(slides) == [raised(4)])
    }

    @Test func lineHeightIsTheFitsHeightOverItsLines() throws {
        // A measurer whose lines are 2 units high: the box (12 high) holds 6, so one line rises 10.
        struct DoubleHeight: Measurer {
            func measure(_ text: BoxText, in box: Box) throws(StylerError) -> Fit {
                let fit = try measurer.measure(text, in: box)
                return Fit(height: fit.height * 2, lines: fit.lines, fits: fit.fits, tight: fit.tight)
            }
        }
        let verse = box("v1", CGRect(x: 5, y: 1, width: 100, height: 12))
        let reference = box("r1", CGRect(x: 5, y: 13, width: 100, height: 2))
        let slides = try SlidePlanner.plan(passage([words(lines: 1)]), input: SlidePlanInput(),
                                           boxes: boxes(verse1: verse, reference1: reference), measurer: DoubleHeight())
        #expect(frames(slides) == [CGRect(x: 5, y: 3, width: 100, height: 2)])
    }

    @Test func referenceNeverRisesAboveTheVerseBoxsTop() throws {
        // The reference sits in the verse box's lower half (1–7, middle 4), at y 5: five empty
        // lines would take it to 0.
        let reference = box("r1", CGRect(x: 5, y: 5, width: 100, height: 1))
        let slides = try plan(passage([words(lines: 1)]), boxes: boxes(reference1: reference))
        #expect(frames(slides) == [CGRect(x: 5, y: 1, width: 100, height: 1)])
    }

    @Test func referenceBesideItsVerseBoxStays() throws {
        // To the verse box's right, a line below its top.
        let reference = box("r1", CGRect(x: 110, y: 2, width: 50, height: 1))
        let slides = try plan(passage([words(lines: 1)]), boxes: boxes(reference1: reference))
        #expect(frames(slides) == [nil])
    }

    @Test func referenceInItsVerseBoxsUpperHalfStays() throws {
        // The verse box runs from 1 to 7: its middle is 4.
        let reference = box("r1", CGRect(x: 5, y: 3.9, width: 100, height: 1))
        let slides = try plan(passage([words(lines: 1)]), boxes: boxes(reference1: reference))
        #expect(frames(slides) == [nil])
    }

    @Test func referenceAtItsVerseBoxsMiddleMoves() throws {
        // At y 4, the middle: one line of six leaves five empty, clamped at the verse box's top.
        let reference = box("r1", CGRect(x: 5, y: 4, width: 100, height: 1))
        let slides = try plan(passage([words(lines: 1)]), boxes: boxes(reference1: reference))
        #expect(frames(slides) == [CGRect(x: 5, y: 1, width: 100, height: 1)])
    }

    @Test func referenceAboveItsVerseBoxNeverMovesDown() throws {
        // Like a reference-on-top layout: the reference above the verse box stays where it is.
        let reference = box("r1", CGRect(x: 5, y: 0, width: 100, height: 1))
        let verse = box("v1", CGRect(x: 5, y: 2, width: 100, height: 6))
        let slides = try plan(passage([words(lines: 1)]), boxes: boxes(verse1: verse, reference1: reference))
        #expect(frames(slides) == [nil])
    }

    @Test func settingOffKeepsTheLayoutsFrame() throws {
        let slides = try plan(passage([words(lines: 1)]), SlidePlanInput(referenceFollowsText: false))
        #expect(frames(slides) == [nil])
    }

    @Test func onlyTheReferenceFrameDiffersWithTheSettingOn() throws {
        let passage = try passage([words(lines: 1), "bb", words(lines: 6)])
        var on = try plan(passage)
        let off = try plan(passage, SlidePlanInput(referenceFollowsText: false))
        #expect(frames(on) == [raised(4), nil])
        #expect(on.allSatisfy { $0.boxes["v1"]?.frame == nil })
        for index in on.indices { on[index].boxes["r1"]?.frame = nil }
        // The reference box is measured in its own size, as before: same texts, fits and issues.
        #expect(on == off)
    }

    /// An empty verse box needs a second language: see the next test.
    @Test(arguments: Keeper.allCases.filter { $0 != .emptyVerse })
    func verseBoxSettingKeepsItsReferenceInPlace(_ keeper: Keeper) throws {
        let boxes = boxes(verse1: keeper.verseBox(verse1))
        let alone = try plan(passage([keeper.text]), boxes: boxes)
        #expect(frames(alone) == [nil])
    }

    @Test(arguments: Keeper.allCases)
    func verseBoxSettingKeepsOnlyItsOwnReferenceInPlace(_ keeper: Keeper) throws {
        // Language 2 has the setting (or no verse); language 1 still moves.
        let slides = try plan(passage([words(lines: 2)], second: [keeper.text]),
                              boxes: boxes(verse2: keeper.verseBox(verse2)))
        #expect(frames(slides, "r1") == [raised(4)])
        #expect(frames(slides, "r2") == [nil])

        // And the other way round.
        let other = try plan(passage([keeper.text], second: [words(lines: 2)]),
                             boxes: boxes(verse1: keeper.verseBox(verse1)))
        #expect(frames(other, "r1") == [nil])
        #expect(frames(other, "r2") == [raised(4, reference2)])
    }

    @Test func twoLanguagesEachMoveByTheirOwnCount() throws {
        let slides = try plan(passage([words(lines: 2)], second: [words(lines: 5)]))
        #expect(frames(slides, "r1") == [raised(4)])
        #expect(frames(slides, "r2") == [raised(1, reference2)])
        #expect(slides.allSatisfy { $0.boxes["v1"]?.frame == nil && $0.boxes["v2"]?.frame == nil })
    }

    @Test func eachPartOfASplitVerseMovesItsReferenceByItsOwnLines() throws {
        // A verse box of 2 lines: `1aaaaaaaaa bbbbbbbbb` (2 lines) and `ccccccccc` (1 line).
        let verse = box("v1", CGRect(x: 5, y: 1, width: 100, height: 2))
        let reference = box("r1", CGRect(x: 5, y: 3, width: 100, height: 1))
        let measurer = FakeMeasurer(charactersPerLine: 10, linesPerBox: 2, perBoxName: ["r1": (100, 1)])
        let slides = try plan(passage(["aaaaaaaaa bbbbbbbbb ccccccccc"]), boxes: boxes(verse1: verse, reference1: reference),
                              measurer: measurer)
        #expect(slides.map { $0.boxes["v1"]?.fit?.lines } == [2, 1])
        #expect(frames(slides) == [nil, CGRect(x: 5, y: 2, width: 100, height: 1)])
    }
}
