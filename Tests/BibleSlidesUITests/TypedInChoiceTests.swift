@testable import BibleSlidesUI
import Foundation
import SlidesCore
import Testing

/// The choice of the translation the list is typed in (IN-9), now made by the pop-up under the
/// add field (E09-T05) as well as on Paste: one model action in the workspace, one undo step, the
/// whole list read again. Made-up translations.
@MainActor
struct TypedInChoiceTests {
    let harness: Harness

    init() throws {
        harness = try Harness()
    }

    /// The pop-up is offered only while the two translations number verses differently; its
    /// choices are the two translations, in language order.
    @Test func theChoiceIsOfferedOnlyWhileTheNumberingsDiffer() async {
        let model = await harness.model()
        await model.read("Ин 3:16")
        #expect(!model.translationsNumberDifferently, "one language")
        model.language2ID = "two"
        await model.settled()
        #expect(!model.translationsNumberDifferently, "two translations numbered alike")
        model.language2ID = "other"
        await model.settled()
        #expect(model.translationsNumberDifferently)
        #expect(model.translations.map(\.id) == ["one", "other"])
    }

    @Test func choosingItInTheWorkspaceIsOneUndoStepAndReplansTheList() async {
        let model = await harness.model()
        model.setTranslations(["one", "other"], typedIn: nil)
        await model.read("Ин 3:16\nПритчи 9:1")
        let before = model.workspace
        #expect(!model.canUndo)

        model.typedInChoiceID = "other"
        await model.settled()
        #expect(model.workspace.typedInID == "other")
        #expect(model.typedInChoiceID == "other")
        #expect(model.entries.count == 2, "the entries stay; the whole list is read again")
        #expect(model.canUndo)

        model.undo()
        await model.settled()
        #expect(model.workspace == before, "one step takes it back")
        #expect(model.typedInChoiceID == "one")
        #expect(!model.canUndo)
    }
}
