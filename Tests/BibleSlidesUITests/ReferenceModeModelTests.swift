import BibleSlidesUI
import Foundation
import ProPresenterFixtures
import SlidesCore
import Testing

/// Reference modes `last` and `none` (OUT-9) through the model: each replans, is one undo step in
/// the workspace, and is remembered by the next model.
@MainActor
struct ReferenceModeModelTests {
    let harness: Harness

    init() throws {
        harness = try Harness()
    }

    /// Each slide's reference box text in the first group.
    private func references(_ model: AppModel) -> [BoxText?] {
        model.groups.first?.slides.map { $0.boxes[BasicThemeFixture.regularReferenceID]?.text } ?? []
    }

    /// The reference boxes of `Ин 3:16-17`, one verse a slide, in each mode.
    private static let expected: [ReferenceMode: [BoxText]] = [
        .last: [.empty, BoxText(plain: "Иоанна 3:16-17")],
        ReferenceMode.none: [.empty, .empty],
    ]

    @Test(arguments: [ReferenceMode.last, ReferenceMode.none])
    func replansAndUndoesAndRedoes(_ mode: ReferenceMode) async {
        let expected = Self.expected[mode]
        let model = await harness.model()
        model.setMode(.onePerVerse)
        await model.read("Ин 3:16-17")
        let bySlide = [BoxText(plain: "Иоанна 3:16"), BoxText(plain: "Иоанна 3:17")]
        #expect(references(model) == bySlide)

        model.setReferenceMode(mode)
        await model.settled()
        #expect(model.workspace.job.referenceMode == mode)
        #expect(references(model) == expected)
        #expect(model.groups.map(\.name) == ["Иоанна 3:16-17"])

        model.undo()
        await model.settled()
        #expect(model.workspace.job.referenceMode == .slide)
        #expect(references(model) == bySlide)

        model.redo()
        await model.settled()
        #expect(model.workspace.job.referenceMode == mode)
        #expect(references(model) == expected)
    }

    @Test(arguments: [ReferenceMode.last, ReferenceMode.none])
    func isRememberedByTheNextModel(_ mode: ReferenceMode) async {
        let model = await harness.model()
        model.setReferenceMode(mode)
        await model.settled()

        let next = await harness.model()
        #expect(next.workspace.job.referenceMode == mode)
    }
}
