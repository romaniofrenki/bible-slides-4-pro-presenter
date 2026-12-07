@testable import BibleSlidesUI
import CoreGraphics
import ProPresenterFixtures
import ProPresenterFormat
import SlidesCore

// Made-up words only, never Bible text.

/// Decks planned with real fonts (`TextKitMeasurer`) over the fixture theme, from made-up
/// translations whose John 1 has a short verse 1, a verse 2 long enough to be cut into parts, a
/// short verse 3 and a verse 4 that language 2 lacks.
enum PreviewFixtures {
    static let theme: Theme = {
        // The fixture is built in code and always reads.
        try! ProThemeFile(data: BasicThemeFixture.data()).theme
    }()

    static let measurer = TextKitMeasurer()
    /// Draws with real fonts, also for a model that plans with the fake measurer.
    static let renderer = SlideRenderer(measurer: measurer)

    private static let words = "lorem ipsum dolor sit amet consectetur adipiscing elit sed do eiusmod tempor"

    private static func translation(_ id: String, john: String, verse4: Bool) -> TranslationData {
        let long = Array(repeating: words, count: 9).joined(separator: " ")
        let chapter: [String?] = [nil, "lorem ipsum dolor", long, "sit amet consectetur", verse4 ? "elit sed do" : nil]
        return TranslationData(
            info: TranslationInfo(id: id, name: id, shortName: id, language: "ru",
                                  numbering: Numbering(scheme: "rsc", corrections: [])),
            books: [.init(code: "JHN", name: john, chapters: [chapter])])
    }

    static let one = translation("one", john: "Иоанна", verse4: true)
    static let two = translation("two", john: "John", verse4: false)

    static func resources(languages: Int) -> Job.Resources {
        Job.Resources(sources: Array([one, two].prefix(languages)), theme: theme, measurer: measurer)
    }

    /// The deck of `list`, one verse per slide by default, in one or two languages.
    static func deck(_ list: String = "Ин 1:1-4", languages: Int = 1, mode: SplitMode = .onePerVerse) throws -> Deck {
        var job = Job(name: "Preview", list: list)
        job.mode = mode
        return try job.build(with: resources(languages: languages)).deck
    }

    static func layout(of group: DeckGroup) -> Layout {
        theme.layout(id: group.layoutID)!
    }

    /// Every slide of the deck with its layout.
    static func slides(of deck: Deck) -> [(slide: DeckSlide, layout: Layout)] {
        deck.groups.flatMap { group in group.slides.map { ($0, layout(of: group)) } }
    }

    /// A slide of the regular layout whose verse box holds `text`, measured, with an overflow
    /// issue when it doesn't fit.
    static func regularSlide(_ text: BoxText) throws -> (slide: DeckSlide, layout: Layout) {
        let layout = theme.layout(id: BasicThemeFixture.regularLayoutID)!
        let box = layout.box(id: BasicThemeFixture.regularVerseID)!
        let fit = try measurer.measure(text, in: box)
        let issues = fit.fits ? [] : [SlideIssue(kind: .overflow, boxID: box.id)]
        return (DeckSlide(label: "Label", boxes: [box.id: DeckBox(text: text, fit: fit)], issues: issues), layout)
    }

    static func lorem(_ count: Int) -> BoxText {
        BoxText(plain: Array(repeating: words, count: count).joined(separator: " "))
    }
}
