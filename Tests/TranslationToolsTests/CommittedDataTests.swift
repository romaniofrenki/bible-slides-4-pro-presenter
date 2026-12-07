import Foundation
import TestSupport
import Testing
import TranslationTools

/// The vetted eBible `russyn` USFM files (gitignored, never committed). E03-T03: this test runs
/// only where that folder exists, and is skipped elsewhere.
private let synodalFolder = LocalFiles.url(env: "EBIBLE_RUSSYN_USFM", default: "local/quarantine/ebible-russyn/usfm")

/// Sources/SlidesCore/Resources/translations/russyn.json in this checkout.
private let committedFile = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("Sources/SlidesCore/Resources/translations/russyn.json")

@Suite(.enabled(if: synodalFolder != nil, "E03-T03: the eBible russyn USFM folder is not on this machine"))
struct CommittedDataTests {
    @Test func rebuildGivesTheCommittedBytes() throws {
        let recipe = try TranslationRecipe(decoding: Data(contentsOf: synodalRecipeFile))

        let rebuilt = try TranslationBuilder.build(recipe: recipe, usfmFolder: synodalFolder!).encoded()

        let committed = try Data(contentsOf: committedFile)
        #expect(rebuilt == committed, "rebuild with: swift run build-translation Translations/russyn.recipe.json <usfm-folder> \(committedFile.lastPathComponent)")
    }
}

/// Sources/SlidesCore/Resources/translations/kjv.json in this checkout.
private let committedKJVFile = committedFile.deletingLastPathComponent().appendingPathComponent("kjv.json")

@Suite(.enabled(if: kjvFolder != nil, "E05-T01: the eBible eng-kjv2006 USFM folder is not on this machine"))
struct CommittedKJVDataTests {
    @Test func rebuildGivesTheCommittedBytes() throws {
        let recipe = try TranslationRecipe(decoding: Data(contentsOf: kjvRecipeFile))

        let rebuilt = try TranslationBuilder.build(recipe: recipe, usfmFolder: kjvFolder!).encoded()

        let committed = try Data(contentsOf: committedKJVFile)
        #expect(rebuilt == committed, "rebuild with: swift run build-translation Translations/kjv.recipe.json <usfm-folder> \(committedKJVFile.lastPathComponent)")
    }
}
