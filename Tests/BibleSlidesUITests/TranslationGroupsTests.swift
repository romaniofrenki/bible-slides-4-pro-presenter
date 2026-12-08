@testable import BibleSlidesUI
import BibleSources
import Foundation
import SlidesCore
import Testing
import TestSupport

/// The pickers' groups over the catalog (SRC-4, SRC-5): the bundled group from the start, the
/// others when the listing ends, and a remembered choice from those shown by its ID until then.
@MainActor
struct TranslationGroupsTests {
    let harness: Harness

    init() throws {
        harness = try Harness()
    }

    private func choices(_ pairs: [(String, String)]) -> [TranslationChoice] {
        pairs.map { TranslationChoice(id: $0.0, name: $0.1) }
    }

    private var bundled: TranslationGroup {
        TranslationGroup(title: "Bundled", choices: choices([("kjv", "King James Version"), ("russyn", "Синодальный перевод")]))
    }

    /// Before the listing ends only the bundled group is known, and the remembered `one` is
    /// offered by its ID; afterwards the imported group holds the available sources by name.
    @Test func theBundledGroupIsThereFromTheStartAndTheOthersWhenTheListingEnds() async {
        let model = AppModel(harness.dependencies())
        #expect(model.isListingTranslations)
        #expect(model.translationGroups == [bundled, TranslationGroup(title: "Imported", choices: choices([("one", "one")]))])
        #expect(model.language1ID == "one")

        await model.settled()
        #expect(!model.isListingTranslations)
        #expect(model.translationGroups == [
            bundled,
            TranslationGroup(title: "Imported", choices: choices([("one", "one"), ("other", "other"), ("two", "two")])),
        ], "`broken` can't be read, so it isn't offered")
        #expect(model.language1ID == "one")
    }

    @Test func aRememberedChoiceShowsItsIDUntilTheListingEndsThenItsName() async throws {
        var named = testTranslations["two"]!
        named.info.id = "named"
        named.info.name = "A Made-up Translation"
        try harness.importTranslation(named)
        harness.preferences.set(["named"], forKey: "translationIDs")
        let model = AppModel(harness.dependencies())
        #expect(model.translationGroups.last?.choices.contains(TranslationChoice(id: "named", name: "named")) == true)

        await model.settled()
        #expect(model.language1ID == "named")
        #expect(model.translationGroups.last?.choices.first == TranslationChoice(id: "named", name: "A Made-up Translation"))
        #expect(model.translations.map(\.id) == ["named"])
        #expect(model.problem == nil)
    }

    /// The listing finding a remembered choice changes nothing, so nothing is planned again: two
    /// plans, the one `init` starts and the one when the theme arrives.
    @Test func aRememberedChoiceFoundByTheListingIsNotPlannedAgain() async {
        let model = await harness.model()
        #expect(model.planCount == 2)
        #expect(model.language1ID == "one")
    }

    @Test func aRememberedChoiceTheListingDoesntFindFallsBackToTheDefault() async {
        harness.preferences.set(["propresenter:gone", "two"], forKey: "translationIDs")
        harness.preferences.set("two", forKey: "typedInTranslationID")
        let model = AppModel(harness.dependencies())
        #expect(model.language1ID == "propresenter:gone")
        #expect(model.translationGroups.map(\.title) == ["Bundled", "ProPresenter", "Imported"])
        #expect(model.translationGroups[1].choices == choices([("propresenter:gone", "propresenter:gone")]))

        await model.settled()
        #expect(model.workspace.translationIDs == ["russyn"])
        #expect(model.workspace.typedInID == nil)
        #expect(model.translations.map(\.id) == ["russyn"])
        #expect(harness.preferences.object(forKey: "translationIDs") as? [String] == ["russyn"], "remembered")
        #expect(model.translationGroups.map(\.title) == ["Bundled", "Imported"])
        #expect(!model.canUndo, "the fallback is no step")
    }

    /// The fallback names what wasn't found, in the problem bar, as a sentence of the Words rules:
    /// it names the thing, has no full stop and uses straight quotes. It goes with the next change.
    @Test func theFallbackTellsWhichTranslationWasntFound() async {
        harness.preferences.set(["propresenter:gone", "two"], forKey: "translationIDs")
        let model = AppModel(harness.dependencies())
        #expect(model.problemNotice == nil, "nothing is said before the listing ends")
        await model.settled()
        let notice = "Can't find the translation \"propresenter:gone\": using \"Синодальный перевод\" instead"
        #expect(model.fallbackNotice == notice)
        #expect(model.problem == nil)
        #expect(model.problemNotice == ProblemNotice(sentence: notice, detail: nil, offersThemeChoice: false))

        model.setMode(.onePerVerse)
        #expect(model.fallbackNotice == nil)
        #expect(model.problemNotice == nil)
    }

    @Test func severalMissingTranslationsAreNamedTogether() async {
        harness.preferences.set(["propresenter:gone", "kept-away"], forKey: "translationIDs")
        let model = await harness.model()
        #expect(model.fallbackNotice
            == "Can't find the translations \"propresenter:gone\" and \"kept-away\": using \"Синодальный перевод\" instead")
    }

    @Test func aChoiceThePlanFindsGivesNoNotice() async {
        let model = await harness.model()
        #expect(model.fallbackNotice == nil)
    }

    @Test func anInstalledBibleIsOfferedInTheProPresenterGroupAndCanBeChosen() async throws {
        var bible = RVBibleFixture(books: [
            .init(43, "Иоанна", [.init(3, texts: (1...20).map { "П 3:\($0)" })]),
        ])
        bible.metadata = ("Made-up Installed", "MUI")
        try harness.install(bible, as: "made-up.rvbible")
        let model = await harness.model()
        #expect(model.translationGroups.map(\.title) == ["Bundled", "ProPresenter", "Imported"])
        #expect(model.translationGroups[1].choices == choices([("propresenter:made-up", "Made-up Installed")]))

        model.language2ID = "propresenter:made-up"
        await model.settled()
        #expect(model.problem == nil)
        #expect(model.translations.map(\.id) == ["one", "propresenter:made-up"])
    }

    /// A chosen source that can't be used stays chosen and offered in its group, by its name once
    /// listed; the problem bar says why.
    @Test func aChosenSourceThatCantBeUsedStaysOfferedInItsGroup() async {
        harness.preferences.set(["one", "broken"], forKey: "translationIDs")
        let model = await harness.model()
        #expect(model.language2ID == "broken")
        #expect(model.translationGroups.last?.choices.map(\.id) == ["broken", "one", "other", "two"])
        #expect(model.problemNotice != nil)
    }

    /// No remembered choice: language 1 is the first bundled translation.
    @Test func withNothingRememberedLanguage1IsTheFirstBundled() async {
        harness.preferences.set(nil, forKey: "translationIDs")
        let model = AppModel(harness.dependencies())
        #expect(model.workspace.translationIDs == [BundledTranslations.ids[0]])
        await model.settled()
        #expect(model.workspace.translationIDs == ["russyn"])
    }
}
