@testable import BibleSlidesUI
import CoreGraphics
import Foundation
import ProPresenterFixtures
import SlidesCore
import Testing

/// A long deck (review focus 5): the preview's state is built without drawing, in time linear in
/// the slides, and one slide is laid out and drawn within a budget. Made-up words only.
@MainActor
@Suite("Preview of a long deck")
struct PreviewScaleTests {
    /// `count` slides in groups of 10, every tenth one overflowing (so its box is laid out to
    /// count its hidden lines), over the regular layout.
    private static func deck(slides count: Int) -> Deck {
        let verse = BasicThemeFixture.regularVerseID
        let groups = stride(from: 0, to: count, by: 10).map { start in
            DeckGroup(name: "Lorem \(start)", layoutID: BasicThemeFixture.regularLayoutID, slides: (start..<start + 10).map { index in
                let overflows = index % 10 == 0
                return DeckSlide(label: "Lorem \(index)",
                                 boxes: [verse: DeckBox(text: overflows ? PreviewFixtures.lorem(5) : PreviewFixtures.lorem(1))],
                                 issues: overflows ? [SlideIssue(kind: .overflow, boxID: verse)] : [])
            }, entryID: UUID())
        }
        return Deck(name: "Long", groups: groups)
    }

    private static func seconds(_ work: () -> Void) -> Double {
        let start = DispatchTime.now().uptimeNanoseconds
        work()
        return Double(DispatchTime.now().uptimeNanoseconds - start) / 1e9
    }

    private static func onePicture(_ slide: DeckSlide, width: Double) -> Double {
        let layout = PreviewFixtures.theme.layout(id: BasicThemeFixture.regularLayoutID)!
        // A renderer of its own: nothing cached.
        let renderer = SlideRenderer(measurer: PreviewFixtures.measurer)
        return seconds { _ = renderer.picture(of: slide, layout: layout, size: CGSize(width: width, height: width * 9 / 16), scale: 2) }
    }

    @Test func theStateOf300SlidesIsBuiltWithoutDrawingThem() {
        let deck = Self.deck(slides: 300)
        // The fastest of five runs of each side, taken in turn so one busy moment slows both: load
        // slows a run, never speeds one up, so a minimum is the work itself. Each run builds with
        // a model and a renderer of its own, so no picture cached by an earlier run (or test) can
        // stand in for drawing: a build that drew would pay for it every time.
        var building = Double.infinity, drawing = Double.infinity
        var model = PreviewModel(preferences: Preferences(store: MemorySettings()), renderer: PreviewFixtures.renderer)
        for _ in 0..<5 {
            model = PreviewModel(preferences: Preferences(store: MemorySettings()),
                                 renderer: SlideRenderer(measurer: PreviewFixtures.measurer))
            building = min(building, Self.seconds { model.show(deck, theme: PreviewFixtures.theme, slots: [:]) })
            drawing = min(drawing, Self.seconds {
                for slide in model.groups.flatMap(\.slides) { _ = Self.onePicture(slide.slide, width: 200) }
            })
        }
        #expect(model.groups.flatMap(\.slides).count == 300)
        // Building takes far less than drawing every thumbnail would: measured at about a fifth;
        // a build that drew them all would take as long as drawing them (a ratio of 1 or more).
        #expect(building < drawing / 2, "building took \(building) s, drawing all \(drawing) s")
    }

    @Test func buildingTheStateGrowsLinearlyWithTheSlides() {
        let model = PreviewModel(preferences: Preferences(store: MemorySettings()), renderer: PreviewFixtures.renderer)
        let small = Self.deck(slides: 300), large = Self.deck(slides: 3000)
        // The fastest of five runs each: a busy machine slows a run, never speeds one up. The
        // first run of each also pays for the first layout of a font.
        let once = (0..<5).map { _ in Self.seconds { model.show(small, theme: PreviewFixtures.theme, slots: [:]) } }.min()!
        let tenTimes = (0..<5).map { _ in Self.seconds { model.show(large, theme: PreviewFixtures.theme, slots: [:]) } }.min()!
        // Ten times the slides: about ten times the time; quadratic work would take a hundred.
        #expect(tenTimes < 40 * once, "300 slides took \(once) s, 3000 took \(tenTimes) s")
    }

    @Test func oneSlideIsLaidOutAndDrawnWithinTheBudget() throws {
        let deck = try PreviewFixtures.deck(languages: 2, mode: .joinIfFits)
        let (slide, layout) = try #require(PreviewFixtures.slides(of: deck).first)
        for width in [200.0, 1600.0] {
            let renderer = SlideRenderer(measurer: PreviewFixtures.measurer)
            let time = Self.seconds {
                _ = renderer.picture(of: slide, layout: layout, size: CGSize(width: width, height: width * 9 / 16), scale: 2)
            }
            // A generous bound for a debug build: measured about 1 ms (thumbnail) and 4 ms (large).
            #expect(time < 0.05, "\(width) pt: \(time) s")
        }
    }
}
