import CoreGraphics
import Foundation
import ProPresenterFixtures
import ProPresenterFormat
import ProPresenterSchema
import SlidesCore
import Testing

/// Loaded once for the whole suite: the files are a few megabytes.
private let bundled = Result { try ["russyn", "kjv"].map { try BundledTranslations.load($0) } }

/// The fixture theme's canvas height, in points.
private let canvasHeight = 1080.0

/// The reference box follows the text (OUT-18) with the real measurer, the fixture theme's
/// boxes and verses of the bundled translations, chosen by measuring. Asserts and prints line
/// counts, frames and locations, never verse text.
@Suite("Reference follows the text, real boxes")
struct ReferenceFollowsTextFileTests {
    private let measurer = TextKitMeasurer()

    /// One layout of the fixture theme: its canvas and the box of each slot.
    private struct Resolved {
        var layout: Layout
        var boxes: [Slot: Box]

        init(_ preset: SlotPreset, in theme: Theme) throws {
            let mapping = try preset.resolve(in: theme)
            let layout = try #require(theme.layout(id: mapping.layoutID))
            self.layout = layout
            boxes = mapping.boxIDs.mapValues { layout.box(id: $0)! }
        }

        func box(_ role: Slot.Role, _ language: Slot.Language) -> Box {
            boxes[Slot(role: role, language: language)]!
        }
    }

    private static func themeFile() throws -> ProThemeFile {
        try ProThemeFile(data: BasicThemeFixture.data())
    }

    /// The first verse of `data`, in book order, that takes `lines` lines in `box` as verse 1
    /// with its number (as the passages below place it): its location and text.
    private func verse(of data: TranslationData, lines: Int, in box: Box) throws -> (location: String, text: String) {
        for book in data.books {
            for (chapter, verses) in zip(1..., book.chapters) {
                for (number, text) in verses.enumerated() where number > 0 {
                    guard let text else { continue }
                    let fit = try measurer.measure(BoxText([BoxText.Segment(text: text, verseNumber: 1)]), in: box)
                    if fit.lines == lines { return ("\(data.info.id) \(book.code) \(chapter):\(number)", text) }
                }
            }
        }
        throw Failure.noVerse(lines: lines)
    }

    private enum Failure: Error { case noVerse(lines: Int) }

    /// A passage of one unit (placeholder book, verse 1:1) with `texts[i]` in language i + 1, all
    /// in one numbering.
    private static func passage(_ texts: [String]) throws -> Passage {
        let sources = texts.enumerated().map { index, text in
            TranslationData(
                info: TranslationInfo(id: "t\(index)", name: "t", shortName: "t", language: "ru",
                                      numbering: Numbering(scheme: "rsc", corrections: [])),
                books: [.init(code: "ECC", name: "Book", chapters: [[nil, text]])])
        }
        return try PassageBuilder.passage(for: .verses(Book(code: "ECC")!, 1, 1, 1), typedIn: sources[0], from: sources)
    }

    private func planned(_ texts: [String], _ resolved: Resolved, followsText: Bool = true) throws -> DeckSlide {
        let slides = try SlidePlanner.plan(Self.passage(texts), input: SlidePlanInput(referenceFollowsText: followsText),
                                           boxes: resolved.boxes, measurer: measurer)
        try #require(slides.count == 1)
        return slides[0]
    }

    /// The verse box's fit on `slide`, its line height and the lines the box holds.
    private func lines(on slide: DeckSlide, _ verse: Box) throws -> (fit: Fit, lineHeight: Double, held: Int) {
        let fit = try #require(slide.boxes[verse.id]?.fit)
        try #require(fit.lines > 0)
        let lineHeight = fit.height / Double(fit.lines)
        let room = verse.frame.height - verse.style.margins.top - verse.style.margins.bottom
        return (fit, lineHeight, Int((room / lineHeight).rounded(.down)))
    }

    /// How far the reference box rose on `slide`: 0 when it keeps the layout's frame. Checks that
    /// it kept its x and size, stays on the canvas and clear of its verse text's lines by at
    /// least the layout's own gap (that of a full box).
    private func rise(on slide: DeckSlide, verse: Box, reference: Box) throws -> Double {
        guard let moved = slide.boxes[reference.id]?.frame else { return 0 }
        let (fit, lineHeight, held) = try lines(on: slide, verse)
        #expect(moved.origin.x == reference.frame.origin.x && moved.size == reference.frame.size)
        #expect(moved.minY >= 0 && moved.maxY <= canvasHeight, "\(reference.name) leaves the canvas: \(moved)")
        let textBottom = verse.frame.minY + verse.style.margins.top
        let layoutGap = reference.frame.minY - (textBottom + Double(held) * lineHeight)
        let gap = moved.minY - (textBottom + fit.height)
        #expect(gap >= layoutGap - 0.5, "\(reference.name): gap \(gap), layout's \(layoutGap)")
        return reference.frame.minY - moved.minY
    }

    @Test func yAxisGrowsDownwardsOnTheFixtureCanvas() throws {
        // Each reference box sits below its verse box's top: a larger y is lower on the slide.
        let theme = try Self.themeFile().theme
        for preset in [SlotPreset.basicThemeSingle, .basicThemeDouble] {
            let resolved = try Resolved(preset, in: theme)
            for language in Set(resolved.boxes.keys.map(\.language)) {
                #expect(resolved.box(.reference, language).frame.minY > resolved.box(.verse, language).frame.minY)
            }
        }
    }

    @Test func regularLayoutMovesThreeLinesUpByThreeLineHeights() throws {
        let (synodal, _) = try (bundled.get()[0], bundled.get()[1])
        let resolved = try Resolved(.basicThemeSingle, in: Self.themeFile().theme)
        let verse = resolved.box(.verse, .first), reference = resolved.box(.reference, .first)

        let three = try self.verse(of: synodal, lines: 3, in: verse)
        let slide = try planned([three.text], resolved)
        let (fit, lineHeight, held) = try lines(on: slide, verse)
        print("Regular: \(three.location), \(fit.lines) lines, line height \(lineHeight), the box holds \(held)")
        try #require(fit.lines == 3, "the font changed: \(three.location) is \(fit.lines) lines")
        #expect(held == 6)
        let rise = try rise(on: slide, verse: verse, reference: reference)
        #expect(abs(rise - 3 * lineHeight) <= 0.5, "rose \(rise)")
        #expect(abs(lineHeight - 107.5) <= 0.5)
        // Up is a smaller y.
        #expect(try #require(slide.boxes[reference.id]?.frame).minY < reference.frame.minY)

        let six = try self.verse(of: synodal, lines: 6, in: verse)
        let full = try planned([six.text], resolved)
        print("Regular: \(six.location), \(try lines(on: full, verse).fit.lines) lines")
        #expect(try lines(on: full, verse).fit.lines == 6)
        #expect(full.boxes[reference.id]?.frame == nil)
    }

    @Test func doubleLayoutMovesEachReferenceByItsOwnLines() throws {
        let (synodal, kjv) = try (bundled.get()[0], bundled.get()[1])
        let resolved = try Resolved(.basicThemeDouble, in: Self.themeFile().theme)
        let main = resolved.box(.verse, .first), second = resolved.box(.verse, .second)

        let two = try self.verse(of: synodal, lines: 2, in: main)
        let four = try self.verse(of: kjv, lines: 4, in: second)
        let slide = try planned([two.text, four.text], resolved)
        for (box, location, lines) in [(main, two.location, 2), (second, four.location, 4)] {
            let measured = try self.lines(on: slide, box)
            print("Double Lang \(box.name): \(location), \(measured.fit.lines) lines, line height \(measured.lineHeight), the box holds \(measured.held)")
            try #require(measured.fit.lines == lines, "the font changed: \(location) is \(measured.fit.lines) lines")
            #expect(measured.held == 5)
            #expect(abs(measured.lineHeight - 89.1) <= 0.5)
        }
        let lineHeight = try lines(on: slide, main).lineHeight
        let riseMain = try rise(on: slide, verse: main, reference: resolved.box(.reference, .first))
        let riseSecond = try rise(on: slide, verse: second, reference: resolved.box(.reference, .second))
        #expect(abs(riseMain - 3 * lineHeight) <= 0.5, "main rose \(riseMain)")
        #expect(abs(riseSecond - 1 * lineHeight) <= 0.5, "second rose \(riseSecond)")
    }

    // MARK: - The written file

    /// Written slides' elements by name, each slide's in its layout's order, with their bounds.
    private static func bounds(in data: Data) throws -> [[String: CGRect]] {
        try RVData_Presentation(serializedBytes: data).cues.map { cue in
            Dictionary(uniqueKeysWithValues: cue.actions[0].slide.presentation.baseSlide.elements.map { element in
                let bounds = element.element.bounds
                return (element.element.name, CGRect(x: bounds.origin.x, y: bounds.origin.y,
                                                     width: bounds.size.width, height: bounds.size.height))
            })
        }
    }

    /// A deck of the moving and the full slide in `BibleVerses Regular` and the two-language
    /// slide in `BibleVerses Double Lang`, planned with the setting on or off.
    private func deck(followsText: Bool, theme: Theme) throws -> (deck: Deck, layouts: [Layout]) {
        let (synodal, kjv) = try (bundled.get()[0], bundled.get()[1])
        let regular = try Resolved(.basicThemeSingle, in: theme), double = try Resolved(.basicThemeDouble, in: theme)
        let regularVerse = regular.box(.verse, .first)
        let regularSlides = try [3, 6].map { lines in
            try planned([verse(of: synodal, lines: lines, in: regularVerse).text], regular, followsText: followsText)
        }
        let doubleSlide = try planned([verse(of: synodal, lines: 2, in: double.box(.verse, .first)).text,
                                     verse(of: kjv, lines: 4, in: double.box(.verse, .second)).text],
                                    double, followsText: followsText)
        let deck = Deck(name: "Follows", groups: [
            DeckGroup(name: "Regular", layoutID: regular.layout.id, slides: regularSlides),
            DeckGroup(name: "Double", layoutID: double.layout.id, slides: [doubleSlide]),
        ])
        return (deck, [regular.layout, regular.layout, double.layout])
    }

    @Test func writtenFileCarriesTheMovedFrames() throws {
        let themeFile = try Self.themeFile()
        let (deck, layouts) = try deck(followsText: true, theme: themeFile.theme)
        let slides = deck.groups.flatMap(\.slides)
        // The 3-line slide and the two-language slide move a reference; the full slide doesn't.
        #expect(slides.map { $0.boxes.values.contains { $0.frame != nil } } == [true, false, true])

        let data = try ProPresentationFile.data(for: deck, themeFile: themeFile)
        #expect(ProPresentationFile.issues(in: data, themeFile: themeFile).isEmpty)
        let written = try Self.bounds(in: data)
        try #require(written.count == slides.count)
        for (index, (slide, layout)) in zip(slides, layouts).enumerated() {
            for box in layout.boxes {
                let expected = slide.boxes[box.id]?.frame ?? box.frame
                #expect(written[index][box.name] == expected, "slide \(index + 1), \(box.name)")
            }
        }
    }

    @Test func settingOffWritesEveryLayoutFrame() throws {
        let themeFile = try Self.themeFile()
        let (deck, layouts) = try deck(followsText: false, theme: themeFile.theme)
        #expect(deck.groups.flatMap(\.slides).allSatisfy { $0.boxes.values.allSatisfy { $0.frame == nil } })

        let data = try ProPresentationFile.data(for: deck, themeFile: themeFile)
        #expect(ProPresentationFile.issues(in: data, themeFile: themeFile).isEmpty)
        for (index, (written, layout)) in zip(try Self.bounds(in: data), layouts).enumerated() {
            for box in layout.boxes {
                #expect(written[box.name] == box.frame, "slide \(index + 1), \(box.name)")
            }
        }
    }
}
